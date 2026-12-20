#!/usr/bin/env python3
"""Post-deployment health checks for a dbt environment.

Checks (all must pass, otherwise exit code 1):
  1. connectivity        - the warehouse answers within --max-latency-ms
  2. gold tables exist   - every gold model of the dbt manifest is a table
  3. row counts          - every gold table has at least --min-rows rows
  4. reconciliation      - gold revenue equals silver revenue (no lost rows)
  5. last test run       - the latest `dbt test`/`build` in the audit table had no failures
  6. query performance   - a typical BI aggregate on gold runs under --max-query-ms

Usage:
  python scripts/health_check.py --target prod --json health.json --markdown health.md
"""

from __future__ import annotations

import argparse
import json
import sys
import time
from dataclasses import asdict, dataclass
from pathlib import Path

from dbconn import connect, schema_prefix

DEFAULT_MANIFEST = Path(__file__).resolve().parents[1] / "dbt" / "target" / "manifest.json"
FALLBACK_GOLD_MODELS = [
    "gld_customer_analytics",
    "gld_customer_metrics",
    "gld_product_analytics",
    "gld_product_performance",
    "gld_sale_summary_mart",
    "gld_sales_summary",
    "gld_territory_sales",
]


@dataclass
class Check:
    name: str
    passed: bool
    detail: str
    duration_ms: float = 0.0


def gold_models(manifest_path: Path) -> list[str]:
    """Gold model names from the dbt manifest (falls back to a static list)."""
    if not manifest_path.exists():
        return FALLBACK_GOLD_MODELS
    manifest = json.loads(manifest_path.read_text())
    names = [
        node["name"]
        for node in manifest["nodes"].values()
        if node["resource_type"] == "model" and "gold" in node.get("tags", []) and node["config"]["enabled"]
    ]
    return sorted(names) or FALLBACK_GOLD_MODELS


def timed(cursor, sql: str, *params):
    start = time.perf_counter()
    rows = cursor.execute(sql, *params).fetchall()
    return rows, (time.perf_counter() - start) * 1000


def run_checks(args: argparse.Namespace) -> list[Check]:
    prefix = schema_prefix(args.target)
    gold, silver, audit = f"{prefix}gold", f"{prefix}silver", f"{prefix}audit"
    checks: list[Check] = []

    try:
        connection = connect(args.target)
    except Exception as exc:  # noqa: BLE001 - report any connection failure as a failed check
        return [Check("connectivity", False, f"cannot connect: {exc}")]
    cursor = connection.cursor()

    _, latency = timed(cursor, "SELECT 1")
    checks.append(
        Check("connectivity", latency <= args.max_latency_ms, f"SELECT 1 in {latency:.0f} ms", latency)
    )

    expected = gold_models(Path(args.manifest))
    rows, _ = timed(cursor, "SELECT t.name FROM sys.tables t WHERE t.schema_id = SCHEMA_ID(?)", gold)
    present = {row[0] for row in rows}
    missing = sorted(set(expected) - present)
    checks.append(
        Check(
            "gold_tables_exist",
            not missing,
            f"{len(expected) - len(missing)}/{len(expected)} gold tables in [{gold}]"
            + (f"; missing: {missing}" if missing else ""),
        )
    )

    empty = []
    counts = {}
    for table in sorted(set(expected) & present):
        ((count,),) = cursor.execute(f"SELECT COUNT_BIG(*) FROM [{gold}].[{table}]").fetchall()
        counts[table] = count
        if count < args.min_rows:
            empty.append(table)
    checks.append(
        Check(
            "gold_row_counts",
            not empty and bool(counts),
            ", ".join(f"{t}={c}" for t, c in counts.items()) + (f"; below minimum: {empty}" if empty else ""),
        )
    )

    try:
        rows, duration = timed(
            cursor,
            f"SELECT (SELECT SUM(daily_revenue) FROM [{gold}].[gld_sale_summary_mart]),"
            f" (SELECT SUM(line_total) FROM [{silver}].[slvr_sales_orders])",
        )
        gold_total, silver_total = (float(v or 0) for v in rows[0])
        difference = abs(gold_total - silver_total)
        checks.append(
            Check(
                "revenue_reconciliation",
                difference <= 0.01 and gold_total > 0,
                f"gold={gold_total:,.2f} silver={silver_total:,.2f} diff={difference:.4f}",
                duration,
            )
        )
    except Exception as exc:  # noqa: BLE001
        checks.append(Check("revenue_reconciliation", False, f"query failed: {exc}"))

    try:
        rows, _ = timed(
            cursor,
            f"""
            SELECT TOP 1 invocation_id, MAX(logged_at),
                   SUM(CASE WHEN status IN ('fail', 'error') THEN 1 ELSE 0 END),
                   SUM(CASE WHEN resource_type = 'test' THEN 1 ELSE 0 END)
            FROM [{audit}].[dbt_run_results]
            WHERE target_name = ? AND dbt_command IN ('test', 'build')
            GROUP BY invocation_id
            ORDER BY MAX(logged_at) DESC
            """,
            args.target,
        )
        if rows:
            invocation, logged_at, failures, tests = rows[0]
            checks.append(
                Check(
                    "latest_test_run",
                    failures == 0 and tests > 0,
                    f"invocation {invocation} at {logged_at}: {tests} tests, {failures} failures",
                )
            )
        else:
            checks.append(Check("latest_test_run", False, "no dbt test run recorded in the audit table"))
    except Exception as exc:  # noqa: BLE001
        checks.append(Check("latest_test_run", False, f"audit table unavailable: {exc}"))

    try:
        _, duration = timed(
            cursor,
            f"SELECT territory_group, category_name, SUM(total_revenue) "
            f"FROM [{gold}].[gld_territory_sales] GROUP BY territory_group, category_name",
        )
        checks.append(
            Check(
                "query_performance",
                duration <= args.max_query_ms,
                f"BI aggregate on gld_territory_sales in {duration:.0f} ms (limit {args.max_query_ms} ms)",
                duration,
            )
        )
    except Exception as exc:  # noqa: BLE001
        checks.append(Check("query_performance", False, f"query failed: {exc}"))

    connection.close()
    return checks


def to_markdown(target: str, checks: list[Check]) -> str:
    status = "✅ healthy" if all(c.passed for c in checks) else "❌ unhealthy"
    lines = [
        f"### Post-deployment health check - `{target}`: {status}",
        "",
        "| Check | Result | Detail |",
        "|---|---|---|",
    ]
    lines += [f"| {c.name} | {'✅' if c.passed else '❌'} | {c.detail} |" for c in checks]
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--target", default="dev", choices=["dev", "ci", "prod"])
    parser.add_argument("--manifest", default=str(DEFAULT_MANIFEST))
    parser.add_argument("--min-rows", type=int, default=1)
    parser.add_argument("--max-latency-ms", type=float, default=2000)
    parser.add_argument("--max-query-ms", type=float, default=5000)
    parser.add_argument("--json", help="write results as JSON to this file")
    parser.add_argument("--markdown", help="write a Markdown summary to this file")
    parser.add_argument("--skip", nargs="*", default=[], help="check names to report but not enforce")
    args = parser.parse_args()

    checks = run_checks(args)
    for check in checks:
        if check.name in args.skip and not check.passed:
            check.passed = True
            check.detail = f"(skipped) {check.detail}"
    for check in checks:
        print(f"[{'PASS' if check.passed else 'FAIL'}] {check.name}: {check.detail}")
    healthy = all(c.passed for c in checks)
    if args.json:
        Path(args.json).write_text(
            json.dumps(
                {"target": args.target, "healthy": healthy, "checks": [asdict(c) for c in checks]}, indent=2
            )
        )
    if args.markdown:
        Path(args.markdown).write_text(to_markdown(args.target, checks))
    print("HEALTHY" if healthy else "UNHEALTHY")
    return 0 if healthy else 1


if __name__ == "__main__":
    sys.exit(main())
