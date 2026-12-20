#!/usr/bin/env python3
"""Deployment monitoring: success rate, duration and recovery time.

Reads the history of the "Deploy" GitHub Actions workflow (GitHub REST API)
and prints a Markdown report per environment branch:

  - deployments, successes, failures, success rate
  - average / p90 duration
  - mean time to recovery (failed deployment -> next successful one)
  - the 10 most recent deployments

Usage (in GitHub Actions, GITHUB_TOKEN and GITHUB_REPOSITORY are provided):
  python scripts/deployment_metrics.py --workflow deploy.yml --output report.md
Offline (e.g. tests or a saved API response):
  python scripts/deployment_metrics.py --input runs.json
"""

from __future__ import annotations

import argparse
import json
import os
import statistics
import sys
import urllib.request
from datetime import datetime
from pathlib import Path

BRANCH_TO_ENV = {"main": "production", "develop": "development"}


def fetch_runs(repository: str, workflow: str, token: str, limit: int) -> list[dict]:
    runs: list[dict] = []
    page = 1
    while len(runs) < limit:
        url = (
            f"https://api.github.com/repos/{repository}/actions/workflows/{workflow}/runs"
            f"?per_page=100&page={page}&status=completed"
        )
        request = urllib.request.Request(
            url, headers={"Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json"}
        )
        with urllib.request.urlopen(request, timeout=30) as response:
            batch = json.load(response).get("workflow_runs", [])
        if not batch:
            break
        runs.extend(batch)
        page += 1
    return runs[:limit]


def parse_time(value: str) -> datetime:
    return datetime.fromisoformat(value.replace("Z", "+00:00"))


def summarise(runs: list[dict]) -> dict:
    runs = sorted(runs, key=lambda r: r["created_at"])
    finished = [r for r in runs if r.get("conclusion") in ("success", "failure", "cancelled", "timed_out")]
    successes = [r for r in finished if r["conclusion"] == "success"]
    durations = [
        (parse_time(r["updated_at"]) - parse_time(r["run_started_at"] or r["created_at"])).total_seconds()
        for r in finished
    ]
    recoveries = []
    failed_since = None
    for run in finished:
        if run["conclusion"] != "success" and failed_since is None:
            failed_since = parse_time(run["created_at"])
        elif run["conclusion"] == "success" and failed_since is not None:
            recoveries.append((parse_time(run["updated_at"]) - failed_since).total_seconds())
            failed_since = None
    return {
        "deployments": len(finished),
        "successes": len(successes),
        "failures": len(finished) - len(successes),
        "success_rate_pct": round(100 * len(successes) / len(finished), 1) if finished else None,
        "avg_duration_s": round(statistics.mean(durations)) if durations else None,
        "p90_duration_s": round(sorted(durations)[int(0.9 * (len(durations) - 1))]) if durations else None,
        "mttr_minutes": round(statistics.mean(recoveries) / 60, 1) if recoveries else None,
        "currently_failing": failed_since is not None,
        "recent": [
            {
                "when": r["created_at"],
                "sha": r["head_sha"][:7],
                "conclusion": r["conclusion"],
                "url": r.get("html_url", ""),
            }
            for r in reversed(finished[-10:])
        ],
    }


def to_markdown(report: dict[str, dict]) -> str:
    lines = ["# Deployment metrics", ""]
    lines += [
        "| Environment | Deployments | Success rate | Failures | Avg duration | p90 duration | MTTR |",
        "|---|---|---|---|---|---|---|",
    ]
    for env, s in report.items():
        rate = f"{s['success_rate_pct']}%" if s["success_rate_pct"] is not None else "n/a"
        mttr = f"{s['mttr_minutes']} min" if s["mttr_minutes"] is not None else "n/a"
        lines.append(
            f"| {env}{' ⚠️ failing' if s['currently_failing'] else ''} | {s['deployments']} | {rate} | "
            f"{s['failures']} | {s['avg_duration_s']}s | {s['p90_duration_s']}s | {mttr} |"
        )
    for env, s in report.items():
        lines += ["", f"## Recent {env} deployments", "", "| When | Commit | Result |", "|---|---|---|"]
        for r in s["recent"]:
            icon = "✅" if r["conclusion"] == "success" else "❌"
            lines.append(f"| {r['when']} | [{r['sha']}]({r['url']}) | {icon} {r['conclusion']} |")
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--workflow", default="deploy.yml")
    parser.add_argument("--repository", default=os.getenv("GITHUB_REPOSITORY"))
    parser.add_argument("--limit", type=int, default=200)
    parser.add_argument("--input", help="read workflow runs from a JSON file instead of the API")
    parser.add_argument("--output", help="write the Markdown report to this file")
    parser.add_argument("--min-success-rate", type=float, default=0, help="exit 1 below this success rate")
    args = parser.parse_args()

    if args.input:
        data = json.loads(Path(args.input).read_text())
        runs = data["workflow_runs"] if isinstance(data, dict) else data
    else:
        token = os.getenv("GITHUB_TOKEN")
        if not (args.repository and token):
            parser.error("GITHUB_TOKEN and --repository/GITHUB_REPOSITORY are required (or use --input)")
        runs = fetch_runs(args.repository, args.workflow, token, args.limit)

    report = {}
    for branch, env in BRANCH_TO_ENV.items():
        branch_runs = [r for r in runs if r.get("head_branch") == branch and r.get("event") != "pull_request"]
        if branch_runs:
            report[env] = summarise(branch_runs)
    markdown = to_markdown(report) if report else "# Deployment metrics\n\nNo deployments recorded yet.\n"
    print(markdown)
    if args.output:
        Path(args.output).write_text(markdown)
    if os.getenv("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as summary:
            summary.write(markdown)

    worst = min(
        (s["success_rate_pct"] for s in report.values() if s["success_rate_pct"] is not None), default=100
    )
    return 1 if worst < args.min_success_rate else 0


if __name__ == "__main__":
    sys.exit(main())
