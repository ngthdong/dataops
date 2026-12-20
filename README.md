# AdventureWorks DataOps Pipeline

[![CI](https://github.com/ngthdong/dataops/actions/workflows/ci.yml/badge.svg)](https://github.com/ngthdong/dataops/actions/workflows/ci.yml)
[![Deploy](https://github.com/ngthdong/dataops/actions/workflows/deploy.yml/badge.svg?branch=main)](https://github.com/ngthdong/dataops/actions/workflows/deploy.yml)
[![PR validation](https://github.com/ngthdong/dataops/actions/workflows/pr-validation.yml/badge.svg)](https://github.com/ngthdong/dataops/actions/workflows/pr-validation.yml)
[![dbt docs](https://github.com/ngthdong/dataops/actions/workflows/docs.yml/badge.svg)](https://ngthdong.github.io/dataops/)

A production-style data pipeline. It takes the **AdventureWorks2014** OLTP database (SQL Server 2019) and transforms it with **dbt** into a **bronze → silver → gold** medallion model. **Apache Airflow** orchestrates it, **GitHub Actions** delivers it with CI/CD and automatic rollback, and **Grafana** monitors it.

![Architecture](docs/images/architecture.png)

## Contents

- [Features](#features)
- [Quick start](#quick-start)
- [Running the pipeline](#running-the-pipeline)
- [Project structure](#project-structure)
- [Data models](#data-models)
- [Testing](#testing)
- [CI/CD and deployment](#cicd-and-deployment)
- [Monitoring](#monitoring)
- [Documentation index](#documentation-index)
- [Team contributions](#team-contributions)

## Features

| Area | What you get |
|---|---|
| **dbt models** | 8 bronze views, 6 silver models (3 tables + 3 views), 7 gold tables (clustered columnstore), 3 monitoring views, 4 exposures. All models and columns are documented, with lineage in `dbt docs`. |
| **Testing** | 274 data tests: schema tests (unique, not_null, relationships, accepted_values, dbt_utils), **5 custom generic tests** (`positive_value`, `not_in_future`, `date_in_range`, `reconcile_sum`, `min_row_count`), 8 singular business-rule tests, and source freshness for every source. |
| **Airflow** | DAG `dbt_transform`: runs daily at 02:00 UTC, with pre-checks, a freshness gate, run + test per layer, data-quality checks, monitoring refresh and docs. Retries use exponential backoff, plus timeouts, an SLA and Slack/log alerts. |
| **CI** | black, flake8, sqlfluff, yamllint, `dbt parse`, and a full `dbt build` on an **ephemeral SQL Server with AdventureWorks**. Also a rollback smoke test, health check, docs, Airflow DAG tests and a PR summary comment. |
| **PR validation** | Conventional-commit title, branch rules, 1 MB file limit, forbidden files (secrets, build output), a real test-merge conflict check, leftover conflict markers, and a PR size warning. |
| **CD** | `develop` deploys to **development**, `main` deploys to **production**. Each deploy runs validate, then backup, `dbt run`, `dbt test`, a health check (6 checks) and docs. **If any step fails, data is restored from the backup automatically.** Deployment history is kept in an audit table, with Slack and commit-comment notifications. |
| **Operations** | Rollback workflow (redeploy an older ref, or restore data), a deployment metrics workflow (success rate, durations, MTTR), and a runbook. |
| **Monitoring (bonus)** | Grafana dashboard provisioned as code: pipeline success rate, failed nodes, durations, slowest models, test failures, and deployment history for dev and prod. |
| **Multi-environment (bonus)** | `dev`, `ci` and `prod` targets isolated by schema prefix (`prod_gold`, `ci_silver`, …). Credentials come only from `.env` or GitHub secrets. |
| **Performance (bonus)** | Gold marts answer BI queries **28–159× faster** than computing them live from bronze ([benchmark](docs/PERFORMANCE.md)). |
| **Lineage (bonus)** | Interactive `dbt docs` graph (also published to GitHub Pages) plus an auto-generated Mermaid lineage diagram ([docs/LINEAGE.md](docs/LINEAGE.md)). |

## Quick start

Requirements: Docker with Compose v2 and about 6 GB of free RAM. Works on Ubuntu/Linux and macOS (Docker Desktop). See [docs/SETUP_GUIDE.md](docs/SETUP_GUIDE.md) for the full guide.

```bash
cp .env.example .env            # then edit the passwords
# Linux only: make container-written files belong to you
sed -i "s/^AIRFLOW_UID=.*/AIRFLOW_UID=$(id -u)/" .env
# Generate the Airflow Fernet key and put it in .env
python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"

docker compose up -d --build    # sqlserver, postgres, airflow, dbt, grafana

# one-off: restore AdventureWorks and create the dbt login
docker compose exec sqlserver bash /tmp/restore_db.sh
set -a; . ./.env; set +a
docker compose exec -T -e DBT_SQLSERVER_USER -e DBT_SQLSERVER_PASSWORD sqlserver bash -s < scripts/create_dbt_user.sh

docker compose exec dbt dbt deps
docker compose exec dbt dbt build        # all models + 274 tests
```

| Service | URL | Login |
|---|---|---|
| Airflow | http://localhost:8080 | `AIRFLOW_ADMIN_USER` / `AIRFLOW_ADMIN_PASSWORD` |
| dbt docs | http://localhost:8001 | after `docker compose exec dbt bash -c "dbt docs generate && dbt docs serve --host 0.0.0.0 --port 8001"` |
| Grafana | http://localhost:3000 | `admin` / `GRAFANA_ADMIN_PASSWORD` |
| SQL Server | `localhost,1433` | `DBT_SQLSERVER_USER` / `DBT_SQLSERVER_PASSWORD` |

## Running the pipeline

**With Airflow (normal operation).** In http://localhost:8080, turn on the DAG `dbt_transform`, then use **Trigger DAG w/ config** to pick `target` (`dev` / `prod`) and `full_refresh`. **Graph** shows the task groups.

```bash
docker compose exec airflow-scheduler airflow dags trigger dbt_transform
docker compose exec airflow-scheduler airflow dags trigger dbt_transform --conf '{"target": "prod"}'
```

**With dbt directly.**

```bash
docker compose exec dbt dbt build --select tag:gold+      # one layer
docker compose exec dbt dbt source freshness
docker compose exec dbt dbt test --select test_type:singular
```

**As a deployment** (the same script GitHub Actions runs):

```bash
docker compose exec dbt bash /usr/app/scripts/deploy.sh dev
docker compose exec dbt bash /usr/app/scripts/deploy.sh prod                      # with backup + auto-rollback
docker compose exec -e SIMULATE_FAILURE=true dbt bash /usr/app/scripts/deploy.sh prod   # rollback drill
```

## Project structure

```
.
├── .github/
│   ├── actions/              setup-dbt, setup-sqlserver (composite actions)
│   ├── workflows/            ci, pr-validation, deploy, rollback, docs, deployment-metrics
│   ├── dependabot.yml
│   └── pull_request_template.md
├── airflow/
│   ├── dags/dbt_dag.py       DAG dbt_transform
│   ├── plugins/dataops_alerts.py   Slack/log callbacks
│   └── tests/                DAG integrity + alert tests (pytest)
├── dbt/
│   ├── models/{bronze,silver,gold,monitoring}/   SQL + schema.yml (docs + tests)
│   ├── macros/               schema naming, audit logging, backup/restore, T-SQL dbt_utils fixes
│   ├── tests/                singular tests + tests/generic (custom generic tests)
│   ├── dbt_project.yml, profiles.yml (env-var only), packages.yml
├── scripts/                  deploy.sh, rollback.sh, health_check.py, deployment_metrics.py,
│                             benchmark_gold.py, lineage_diagram.py, create_dbt_user.sh, ci/
├── monitoring/grafana/       datasource + dashboard provisioning
├── docs/                     architecture, setup, runbook, testing, models, lineage, performance, slides
├── docker-compose.yml, .env.example
└── .sqlfluff, .flake8, pyproject.toml, .yamllint.yml, .pre-commit-config.yaml
```

## Data models

| Layer | Materialization | Models | Purpose |
|---|---|---|---|
| Bronze | view | `brnz_orders`, `brnz_order_details`, `brnz_customers`, `brnz_persons`, `brnz_products`, `brnz_product_subcategories`, `brnz_product_categories`, `brnz_territories` | 1:1 with sources: snake_case names and types, no business logic |
| Silver | table / view | `slvr_sales_orders`, `slvr_customers`, `slvr_products`, `slvr_customer_metrics`, `slvr_product_performance`, `slvr_territory_performance` | Cleaned, joined and enriched entities |
| Gold | table (columnstore) | `gld_sales_summary`, `gld_territory_sales`, `gld_customer_analytics`, `gld_customer_metrics`, `gld_product_analytics`, `gld_product_performance`, `gld_sale_summary_mart` | Business marts for BI |
| Monitoring | view | `mon_pipeline_runs`, `mon_pipeline_daily_health`, `mon_deployment_history` | Pipeline and deployment observability |

Details for each model are in [docs/MODELS.md](docs/MODELS.md); lineage is in [docs/LINEAGE.md](docs/LINEAGE.md) and `dbt docs`.

## Testing

```bash
docker compose exec dbt dbt test                      # 274 data tests
docker compose exec dbt dbt source freshness          # freshness SLAs
docker compose exec airflow-scheduler pytest -q /opt/airflow/tests   # DAG tests
pre-commit run --all-files                            # sqlfluff, black, flake8, yamllint
```

See [docs/TESTING.md](docs/TESTING.md) for the test strategy, every custom test, and the freshness policy.

## CI/CD and deployment

```
feature/* ──PR──► develop ──PR──► main
   │               │               │
   CI + PR checks  deploy.yml      deploy.yml
                   → development   → production (backup, auto-rollback, approval)
```

| Workflow | Trigger | What it does |
|---|---|---|
| `ci.yml` | PR to develop/main, push to feature/fix/hotfix | Lint, parse, full build + tests on an ephemeral SQL Server, rollback smoke test, health check, docs, DAG tests, PR comment |
| `pr-validation.yml` | PR events | Title, branch, file size, forbidden files, merge conflicts, PR size |
| `deploy.yml` | push to develop/main, manual | Deploys to the GitHub environment with backup and auto-rollback, then history, artifacts and notifications |
| `rollback.yml` | manual | Redeploys a known-good ref, or restores data from the backup |
| `docs.yml` | push to main | Publishes `dbt docs` to GitHub Pages |
| `deployment-metrics.yml` | after each deploy, weekly | Success rate, durations and MTTR report |

Deployment process, environments, secrets and rollback procedures are in [docs/DEPLOYMENT_RUNBOOK.md](docs/DEPLOYMENT_RUNBOOK.md). Branching and commit conventions are in [CONTRIBUTING.md](CONTRIBUTING.md).

## Monitoring

- **Grafana**: dashboard *DataOps – dbt pipeline & deployments* at http://localhost:3000.
- **Audit tables**: `audit.dbt_run_results` holds every dbt node result, written by the `on-run-end` hook. `audit.deployment_history` holds every deployment event. Each table has a `prod_` copy for production.
- **Airflow alerts**: failure, retry, SLA miss and success callbacks are sent to Slack (`SLACK_WEBHOOK_URL`) or to the task log.
- **GitHub**: the Environments page shows deployment history. The *Deployment metrics* workflow reports the success rate and MTTR.

## Documentation index

| Document | Content |
|---|---|
| [docs/SETUP_GUIDE.md](docs/SETUP_GUIDE.md) | Step-by-step setup for new developers (Linux and macOS) |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Components, data flow, environments, design decisions |
| [docs/MODELS.md](docs/MODELS.md) | Model and column reference |
| [docs/LINEAGE.md](docs/LINEAGE.md) | Generated lineage diagram |
| [docs/TESTING.md](docs/TESTING.md) | Test strategy and catalogue, freshness policy |
| [docs/DEPLOYMENT_RUNBOOK.md](docs/DEPLOYMENT_RUNBOOK.md) | Deployment, rollback, incident response, metrics |
| [docs/PERFORMANCE.md](docs/PERFORMANCE.md) | Gold vs. live query benchmark |
| [docs/PRESENTATION.md](docs/PRESENTATION.md) | 15-minute presentation slides and demo script |
| [TROUBLESHOOTING.md](TROUBLESHOOTING.md) | Known problems and fixes |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Branching, commits, PR process |

## Team contributions

| Member | Role | Main contributions |
|---|---|---|
| _Name 1_ | Data engineer | dbt models (bronze/silver/gold), tests |
| _Name 2_ | DataOps engineer | CI/CD workflows, deployment & rollback |
| _Name 3_ | Platform engineer | Airflow DAG, Docker, monitoring |
| _Name 4_ | Analyst / docs | Gold marts, documentation, presentation |

_AI assistance (Claude Code) was used for implementation and debugging, as allowed by the academic integrity policy._
