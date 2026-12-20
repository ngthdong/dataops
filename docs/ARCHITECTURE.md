# Architecture

![Architecture diagram](images/architecture.png)

The diagram source is [images/architecture.svg](images/architecture.svg).

## Components

| Component | Technology | Runs as | Responsibility |
|---|---|---|---|
| Source and warehouse | SQL Server 2019, AdventureWorks2014 | `sqlserver` container | OLTP source tables and every dbt schema (one database, schema per layer and environment) |
| Transformation | dbt-core 1.8.7 + dbt-sqlserver 1.8.7, dbt_utils 1.1.1 | `dbt` container; also used by Airflow and CI | Models, tests, docs, audit logging, backup/restore macros |
| Orchestration | Apache Airflow 2.7.1, LocalExecutor | `airflow-webserver`, `airflow-scheduler` | Daily schedule, dependencies, retries, alerts |
| Airflow metadata | PostgreSQL 13 | `postgres` | DAG runs, task instances, users |
| Monitoring | Grafana OSS 10.4 | `grafana` | Dashboards over the `audit` and `monitoring` schemas |
| CI/CD | GitHub Actions | GitHub-hosted runners | Lint, test, deploy, rollback, docs, metrics |

## Data flow

1. **Sources.** The `Sales`, `Production` and `Person` schemas of AdventureWorks2014 are declared in `models/bronze/src_adventureworks.yml`. Each source has primary-key tests and freshness SLAs on `ModifiedDate`.
2. **Bronze** (views). One model per source table. Columns are renamed to snake_case and types are cast. There is no filtering and no business logic, so bronze always reflects the source.
3. **Silver.** Cleaned and conformed entities:
   - `slvr_sales_orders` is at order-line grain. It adds territory, status description, channel, discount amount and days to ship, and drops invalid lines (qty ≤ 0 or negative price).
   - `slvr_customers` joins person and territory and derives the customer type and full name.
   - `slvr_products` joins subcategory and category and adds margin and an active flag.
   - Three metric views aggregate customers, products and territories.
4. **Gold** (tables, clustered columnstore). BI marts read **only from silver**:
   - sales summary by day and channel
   - territory × month × category sales
   - customer analytics with segmentation (thresholds come from `vars`)
   - customer metrics
   - product analytics and performance
   - a sales summary mart
5. **Monitoring** (views). The `on-run-end` hook writes every dbt node result to `audit.dbt_run_results`, and `scripts/deploy.sh` writes deployment events to `audit.deployment_history`. The `mon_*` views aggregate both, and Grafana reads them.

Lineage is in [LINEAGE.md](LINEAGE.md) and the interactive graph in `dbt docs`.

## Orchestration: DAG `dbt_transform`

```
start
 └─ pre_checks:      check_dbt_connection → install_dbt_packages (only if missing)
 └─ source_quality:  check_source_freshness (gate) · test_raw_sources
 └─ bronze_layer:    run_bronze → test_bronze
 └─ silver_layer:    run_silver → test_silver
 └─ gold_layer:      run_gold   → test_gold
 └─ data_quality_checks (singular business-rule tests)
 └─ refresh_monitoring_models · generate_docs
end
```

- **Schedule.** `0 2 * * *` (02:00 UTC daily), with `catchup=False` and `max_active_runs=1`.
- **Parameters.** `target` (dev/prod) and `full_refresh`.
- **Error handling:**
  - Run tasks retry twice with exponential backoff. Test tasks do not retry, because a failed test is deterministic.
  - Each task has a 30-minute timeout. The DAG has a 1-hour SLA and a 2-hour timeout.
  - Failure, retry, SLA-miss and success callbacks are in `plugins/dataops_alerts.py`. They post to Slack when `SLACK_WEBHOOK_URL` is set and always write to the task log.
- **Freshness gate.** The gate parses `sources.json`. Stale sources always raise an alert, and they fail the DAG only when `FRESHNESS_ENFORCE=true`. The demo data is a static 2014 snapshot, so the default is `false`.
- **Tests per layer.** Each layer's tests use `--indirect-selection buildable`, so a relationship test runs only when both of its models have already been built.

## Environments

| dbt target | Used by | Schemas | Database |
|---|---|---|---|
| `dev` | local development, Airflow default, `develop` branch | `bronze`, `silver`, `gold`, `monitoring`, `audit` | `DBT_SQLSERVER_*` |
| `ci` | pull-request CI | `ci_bronze`, `ci_silver`, … | throw-away SQL Server per CI run |
| `prod` | `main` branch, Airflow `target=prod` | `prod_bronze`, `prod_silver`, `prod_gold`, `prod_monitoring`, `prod_audit`, `prod_<layer>_backup` | `DBT_PROD_SQLSERVER_*`, falling back to `DBT_SQLSERVER_*` |

The `generate_schema_name` macro adds the prefix. This lets dev and prod share one SQL Server locally while staying isolated. In a real deployment, `prod` points at its own server through `DBT_PROD_SQLSERVER_*` or the GitHub environment secrets.

## Key design decisions

| Decision | Why |
|---|---|
| Bronze as views, silver/gold as tables | Bronze costs nothing to store and is always current. Silver and gold are materialised because BI reads them often, and gold gets a clustered columnstore index, which makes it 28–159× faster ([PERFORMANCE.md](PERFORMANCE.md)). |
| Gold reads only from silver | One place for cleaning rules, and clear lineage. |
| Schema-per-environment in one database | Dev, CI and prod are isolated without extra infrastructure. Prod can still be moved to its own server through configuration only. |
| Backup and restore inside the database (`backup_layers` / `restore_layers` macros) | Rollback takes seconds and needs no DBA tooling. The deploy script restores automatically when the run, tests or health check fail. |
| Ephemeral SQL Server in CI | Every PR is tested against real AdventureWorks data. No shared CI database, and no stored credentials (random password per run). |
| Audit tables written by dbt hooks | Monitoring covers every dbt invocation (Airflow, CI, manual), not only Airflow runs. |
| T-SQL overrides of `dbt_utils.expression_is_true` / `equal_rowcount` | The upstream SQL is not valid on SQL Server (unnamed column, GROUP BY on an alias). Overrides are registered through `dispatch`. |
| Credentials only from environment variables | `profiles.yml`, `docker-compose.yml` and Grafana provisioning contain no secrets. `.env` is git-ignored, and CI/CD uses GitHub secrets. |
