# Setup guide for new developers

This takes about 20 minutes, most of it spent downloading images.

## 1. Prerequisites

| Tool | Linux (Ubuntu 22.04+) | macOS |
|---|---|---|
| Docker | Docker Engine + Compose plugin (`docker compose version` ≥ 2.20); add your user to the `docker` group | Docker Desktop (allocate ≥ 6 GB RAM) |
| Git | `sudo apt install git` | `xcode-select --install` |
| Python 3.10+ (optional, for pre-commit and lint) | `sudo apt install python3-venv` | `brew install python` |

On **Apple Silicon**, SQL Server runs under amd64 emulation. Enable *Use Rosetta for x86/amd64 emulation* in Docker Desktop.

## 2. Clone and configure

```bash
git clone https://github.com/ngthdong/dataops.git && cd dataops
cp .env.example .env
```

Edit `.env`:

| Variable | Value |
|---|---|
| `SQLSERVER_SA_PASSWORD` | Strong password (8+ characters with upper, lower, digit and symbol) |
| `DBT_SQLSERVER_USER` / `DBT_SQLSERVER_PASSWORD` | The login dbt will use (created in step 4) |
| `AIRFLOW_UID` | **Linux: the output of `id -u`** (usually 1000). macOS: keep 50000 |
| `AIRFLOW_FERNET_KEY` | Output of `python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"` (or `docker run --rm python:3.11-slim sh -c "pip -q install cryptography && python -c '...'"`) |
| `AIRFLOW_ADMIN_PASSWORD`, `GRAFANA_ADMIN_PASSWORD` | UI passwords |
| `SLACK_WEBHOOK_URL` | Optional Slack incoming webhook |

Compose refuses to start if a required variable is missing, for example `set SQLSERVER_SA_PASSWORD in .env`.

## 3. Start the stack

```bash
docker compose up -d --build
docker compose ps            # every service is "running"; sqlserver and webserver become "healthy"
```

The first build takes 5–10 minutes. On first start, the Airflow webserver migrates its database and creates the admin user.

## 4. Load AdventureWorks and create the dbt login (one-off)

```bash
docker compose exec sqlserver bash /tmp/restore_db.sh          # idempotent
set -a; . ./.env; set +a
docker compose exec -T -e DBT_SQLSERVER_USER -e DBT_SQLSERVER_PASSWORD \
  sqlserver bash -s < scripts/create_dbt_user.sh                # idempotent
```

## 5. Build and test with dbt

```bash
docker compose exec dbt dbt deps
docker compose exec dbt dbt debug            # "All checks passed!"
docker compose exec dbt dbt build            # PASS=298 (24 models + 274 tests), ERROR=0
docker compose exec dbt dbt source freshness # stale: expected for the 2014 sample
```

## 6. Airflow

1. Open http://localhost:8080 and log in with `AIRFLOW_ADMIN_USER` / `AIRFLOW_ADMIN_PASSWORD`.
2. Turn on the `dbt_transform` DAG, then click ▶ **Trigger DAG**.
3. Open **Graph** to watch the task groups. A full run takes about 4–6 minutes.

## 7. Documentation and monitoring

```bash
docker compose exec dbt bash -c "dbt docs generate && dbt docs serve --host 0.0.0.0 --port 8001"
```

- dbt docs are at http://localhost:8001. Click the lineage icon at the bottom right to see the graph.
- Grafana is at http://localhost:3000 (`admin` / `GRAFANA_ADMIN_PASSWORD`). The DataOps dashboard is the home page.

## 8. Developer tooling (optional, recommended)

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements-dev.txt   # also needs the msodbcsql18 driver to run dbt outside Docker
pre-commit install                    # sqlfluff, black, flake8, yamllint on every commit
pre-commit run --all-files
```

## 9. GitHub setup (for CI/CD)

1. Push the repository and create the branches `main` and `develop`.
2. **Settings → Environments.** Create `development` and `production`. For `production`, add *Required reviewers* and restrict deployments to the `main` branch.
3. **Settings → Secrets and variables → Actions**. All of these are optional:
   - `SLACK_WEBHOOK_URL` for deployment notifications.
   - `DBT_SQLSERVER_HOST`, `DBT_SQLSERVER_PORT`, `DBT_SQLSERVER_USER`, `DBT_SQLSERVER_PASSWORD` and `DBT_SQLSERVER_DATABASE`, set per environment, to deploy to a persistent SQL Server. Without them, deployments run against an ephemeral SQL Server on the runner.
4. **Settings → Pages.** Set *Source* to **GitHub Actions** so the dbt docs get published.
5. **Settings → Branches.** Protect `main` and `develop` and require the checks *CI summary*, *Title, branch and description* and *File size, conflicts and secrets*.
6. Replace `ngthdong/dataops` in the README badges.

## Linux notes

- `host.docker.internal` does not exist on Linux. All services use the compose service names (`sqlserver`, `postgres`).
- If you see `Permission denied` on `airflow/logs` or `dbt/target`, `AIRFLOW_UID` does not match your user. Fix `.env`, then run:
  `docker compose run --rm --user root airflow-scheduler chown -R $(id -u):0 /opt/airflow/logs /opt/airflow/dbt`

See [../TROUBLESHOOTING.md](../TROUBLESHOOTING.md) for other problems.
