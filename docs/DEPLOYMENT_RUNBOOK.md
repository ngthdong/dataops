# Deployment runbook

## 1. How a deployment works

```
push to develop ──► deploy.yml ──► environment "development" (dbt target dev)
push to main    ──► deploy.yml ──► environment "production"  (dbt target prod, needs approval if configured)
manual          ──► Actions → Deploy → Run workflow (environment, full_refresh, simulate_failure)
```

Both GitHub Actions and local runs execute [`scripts/deploy.sh <target>`](../scripts/deploy.sh):

| # | Step | Fails when | On failure |
|---|---|---|---|
| 1 | **Pre-deployment validation**: `dbt debug --connection`, `dbt deps`, `dbt parse`, `dbt compile` | DB unreachable, invalid SQL/YAML | stop; nothing has changed |
| 2 | Record `started` in `<env>audit.deployment_history` | | |
| 3 | **Backup** (`backup_layers`), prod by default (`BACKUP=true` to force) | | stop |
| 4 | `dbt run` (with `--full-refresh` if requested) | model error | **restore backup**, record `rolled_back` |
| 5 | `dbt test` (all 274 tests) | any test fails | **restore backup**, record `rolled_back` |
| 6 | **Post-deployment health check** (`health_check.py`): connectivity, gold tables exist, row counts, silver↔gold revenue reconciliation, last test run clean, query time | any check fails | **restore backup**, record `rolled_back` |
| 7 | `dbt docs generate` | | warning only |
| 8 | Record `success`, notify | | |

Each deployment produces:

- the `deploy_artifacts/<deployment_id>/` directory, containing `deploy.log`, `run_results.json` for each step, `health.json`/`health.md` and `summary.md`. It is uploaded as a workflow artifact and kept for 30 days.
- a GitHub job summary.
- a Slack message, if the `SLACK_WEBHOOK_URL` secret is set.
- a commit comment with the result.
- rows in `<env>audit.deployment_history`, which also appear in the Grafana panel *Deployment history*.

Deployment IDs look like `gh-<run_id>-<attempt>` (GitHub) or `local-<UTC timestamp>` (local).

## 2. Environments

| GitHub environment | Branch | dbt target | Schemas | Protection (recommended) |
|---|---|---|---|---|
| development | develop | dev | `bronze`, `silver`, `gold`, … | none |
| production | main | prod | `prod_bronze`, `prod_silver`, `prod_gold`, … + `prod_*_backup` | required reviewers, `main` only |

Database selection works as follows:

- When the secrets `DBT_SQLSERVER_HOST`, `_PORT`, `_USER`, `_PASSWORD` and `_DATABASE` are set (per environment), the workflow deploys to that server.
- Without them, it starts an ephemeral SQL Server with AdventureWorks on the runner. For production, it first deploys the previous commit as a *baseline*, so backup and rollback are exercised against real data.

## 3. Pre-deployment checklist

- [ ] The PR to `main` is approved, and *CI summary* plus *PR validation* are green.
- [ ] The CI run on the PR shows `dbt build` passing on fresh data.
- [ ] Breaking schema changes (dropped or renamed columns in gold) are announced to the exposure owners (see `models/exposures.yml`).
- [ ] If a model's materialization or columns changed incompatibly, plan to run the deploy with `full_refresh=true`.

## 4. Post-deployment verification

1. Check the job summary. The health check table should be all ✅.
2. Look at Grafana → *Deployment success rate (prod)* and *Deployment history*.
3. Run spot checks, for example:
   ```sql
   SELECT TOP 5 * FROM prod_gold.gld_sales_summary ORDER BY order_date DESC;
   SELECT * FROM prod_monitoring.mon_deployment_history ORDER BY started_at DESC;
   ```

## 5. Rollback procedures

### 5.1 Automatic (no action needed)

If step 4, 5 or 6 fails and a backup was taken, `deploy.sh`:

1. Runs `restore_layers`. This restores tables and view definitions in bronze → silver → gold order, then checks that nothing is missing.
2. Records `rolled_back` and exits 1, so the workflow shows red.
3. Sends a Slack alert and writes "⏪ rolled back" in the summary.

**Verified:** drill `prod-003-drill` (with `SIMULATE_FAILURE=true`). A marker row written before the deployment was present again after the automatic restore.

### 5.2 Code rollback: redeploy a known-good version

Use this when a bad change was merged and the data is fine but must be rebuilt from older logic.

1. Find the last good commit or tag. Use the Environments page (deployment history), `mon_deployment_history`, or `git log main`.
2. Go to **Actions → Rollback → Run workflow** and set `environment=production`, `mode=redeploy`, `ref=<sha or tag>` and `reason`.
3. The workflow checks out that ref and runs the full `deploy.sh`, including backup and auto-rollback.
4. Revert the bad commit on `main` with `git revert <sha>` in a PR, so the next push does not re-deploy it.

### 5.3 Data rollback: restore the last backup

Use this when the data is wrong but the deployment itself succeeded, for example when a logic bug is found after the fact.

- **GitHub:** **Actions → Rollback** with `mode=restore`. This needs the `DBT_SQLSERVER_*` secrets for that environment.
- **Locally:**
  ```bash
  docker compose exec dbt bash /usr/app/scripts/rollback.sh prod          # asks for confirmation
  docker compose exec dbt bash /usr/app/scripts/rollback.sh prod --yes
  ```

`rollback.sh` restores the backup, runs the health check and records `rolled_back`.

> ⚠️ The backup is taken at the start of **every** production deployment. After two deployments, the backup holds the state from before the most recent one. Restore before deploying again.

### 5.4 Practising (rollback drill)

Do this at least once per release cycle:

```bash
# local
docker compose exec -e SIMULATE_FAILURE=true dbt bash /usr/app/scripts/deploy.sh prod
# GitHub: Actions → Deploy → Run workflow → environment=production, simulate_failure=true
```

Expected result: the deploy exits 1, the summary shows "rolled back", and `deployment_history` contains `started` followed by `rolled_back`.

## 6. Incident response

| Symptom | First checks | Action |
|---|---|---|
| Deploy failed at validation | `deploy.log`: connection or compile error | Fix the code or secrets, then re-run. Nothing was changed. |
| Deploy rolled back | `run_results.json` of the failed step, the failing test's SQL (`dbt test --select <test> --store-failures`) | Fix forward in a PR. Production is already on the previous data. |
| Airflow DAG failed | Airflow UI → task log, Slack alert, `audit.dbt_run_results` | Clear the failed task after fixing it. Retries already happened automatically. |
| Freshness alert | `sources.json`, upstream load | Contact the source owner. Enforce with `FRESHNESS_ENFORCE=true` once the source is live. |
| Health check: reconciliation | gold vs silver revenue differ | Look for duplicated joins or filters. Data rollback (5.3) if users are affected. |

## 7. Deployment metrics

- **Deployment history:** GitHub Environments page, `<env>audit.deployment_history`, the `mon_deployment_history` view and Grafana.
- **Success rate, durations, MTTR:** the *Deployment metrics* workflow runs after every deployment and weekly, and writes a job summary and an artifact. To run it locally:
  ```bash
  GITHUB_TOKEN=... python scripts/deployment_metrics.py --repository ngthdong/dataops --output metrics.md
  ```
- **Targets:** production success rate ≥ 95 % and MTTR < 60 min. `--min-success-rate 95` turns the first target into a failing check.

## 8. Secrets and configuration

| Name | Where | Purpose |
|---|---|---|
| `SLACK_WEBHOOK_URL` | repo secret | deployment and rollback notifications |
| `DBT_SQLSERVER_HOST`, `_PORT`, `_USER`, `_PASSWORD`, `_DATABASE` | environment secrets | persistent target database (optional) |
| `GITHUB_TOKEN` | automatic | PR and commit comments, metrics |

No credentials are stored in the repository. CI uses a random SA password for each run, masked in the logs.
