# Implementation Progress

Tracks the implementation of `4. DATAOPS_PROJECT_REQUIREMENTS.md`.
Status: ⬜ todo · 🔄 in progress · ✅ done & verified · ⚠️ done, needs manual step · ❌ blocked

Repository root for Git/GitHub = this folder (`dbt_airflow_project/`).

## Phase status

| # | Phase | Status |
|---|---|---|
| 1 | Requirements analysis | ✅ |
| 2 | Repository analysis | ✅ |
| 3 | Infrastructure verification | ✅ |
| 4 | Core implementation (dbt, tests, Airflow) | ✅ |
| 5 | Integration (env vars, environments, audit) | ✅ |
| 6 | CI/CD implementation | ✅ |
| 7 | Documentation | ✅ |
| 8 | Testing & debugging | ✅ |
| 9 | Final requirements audit | ✅ |

## Findings from repository analysis

- `dbt/models/bronze/schema.yml` had two `models:` keys → the first block (brnz_sales_orders tests) was silently dropped.
- `dbt/models/sources.yml` declared a `raw` source in schema `dbo` where none of the tables exist.
- Credentials hard-coded in `dbt/profiles.yml`, `docker-compose.yml`, `sqlserver/restore_db.sh`.
- Bronze models joined several sources (`brnz_customers`, `brnz_sales_orders`) → layering violation.
- No macros, no generic tests, no CI/CD, no environments, no audit/monitoring.
- dbt versions differ: dbt container 1.8.7, Airflow image unpinned (1.10.x).

## Requirements checklist

### Part 1 – DBT models (25)
- [ ] Bronze: ≥3 source tables, cleaning/standardisation, freshness, all columns documented
- [ ] Silver: ≥2 models, business logic, joins of multiple bronze models, tests
- [ ] Gold: ≥2 marts, aggregations/metrics, performance-optimised, analysis-ready
- [ ] Documentation + lineage (dbt docs)

### Part 2 – Testing (20)
- [ ] not_null / unique / relationships / accepted_values
- [ ] ≥3 custom generic tests
- [ ] Business-logic validation & data-quality checks (positive values, date ranges)
- [ ] Source freshness on all sources, warn/error thresholds, latency documented
- [ ] Test documentation

### Part 3 – Airflow (15)
- [ ] DAG runs dbt models in layer order with dependencies
- [ ] Daily schedule, retries, error handling
- [ ] Data-quality checks inside the pipeline
- [ ] Failure notifications
- [ ] DAG documentation

### Part 4 – CI/CD (35)
- [ ] CI: dbt compile, dbt test on PR, flake8+black, sqlfluff, PR validation (title/size/conflicts), docs generation
- [ ] CD: auto trigger on develop/main, dbt deps/run/test, clear status, deployment logs
- [ ] Advanced: dev vs prod targets, notifications, badges, rollback, pre-deploy validation, post-deploy health checks
- [ ] Docs & monitoring: README deploy process, runbook, deployment history, success-rate monitoring, rollback procedure

### Part 5 – Documentation (5)
- [ ] README, architecture diagram (image), setup guide, troubleshooting, presentation material

### Submission / extras
- [ ] .gitignore, branch strategy & conventional commits documented, model/API docs
- [ ] Bonus: monitoring dashboard, lineage visualisation, multi-env, performance benchmark

## Log
- Phase 1–2 complete: requirements read, repository analysed (see findings).
- Phase 3: stack up, dbt 1.8.7 pin verified compatible with Airflow 2.7.1 image (pip dry-run).
- Phase 4 (dbt): env-var profiles (dev/ci/prod), env schema prefix macro, audit + rollback macros,
  5 generic tests, 7 singular tests, bronze 1:1 refactor (+brnz_persons), silver joins, 7 gold marts,
  3 monitoring models, exposures, docs overview. T-SQL overrides for dbt_utils tests.
  Verified: `dbt build` PASS=297 ERROR=0; gold/silver tables use CLUSTERED COLUMNSTORE;
  freshness configured on 8 sources (ERROR STALE expected: static 2014 data).
  Deprecated models disabled (not deleted): brnz_example, brnz_sales_orders, source `raw`.
- Phase 4 (Airflow): DAG dbt_transform rewritten (15 tasks, layer groups, freshness gate, DQ checks,
  retries+backoff, timeouts, SLA, Slack/log alerts in plugins/dataops_alerts.py, params target/full_refresh).
  Airflow image pinned dbt 1.8.7 + pytest, Docker CLI removed. 13 pytest DAG/alert tests pass in container.
  E2E run e2e_1797773523: 15/15 tasks success; freshness alert raised (not enforced).
- Phase 5: credentials moved to .env (.env.example committed); compose uses ${VAR:?}; containers run as
  AIRFLOW_UID (fixes Linux bind-mount permissions); file ownership restored with chown (nothing deleted).
- Phase 6 (scripts): scripts/deploy.sh (pre-validation, backup, run, test, health, docs, auto-rollback,
  history, Slack, summary), rollback.sh, health_check.py, deployment_metrics.py, benchmark_gold.py,
  create_dbt_user.sh, ci/restore_adventureworks.py, dbconn.py. Lint configs (.sqlfluff, black, flake8,
  yamllint, pre-commit). sqlfluff/black/flake8/yamllint all clean.
  Verified locally: dev deploy SUCCESS (274 tests, health 6/6); prod-001 SUCCESS (prod_* schemas);
  drill prod-002 found real bug (views restored under __dbt_tmp names) -> fixed + restore verification;
  manual rollback OK; drill prod-003 auto ROLLED BACK with pre-deploy marker row restored; prod-004 clean.
- Phase 6 (GitHub): composite actions setup-dbt / setup-sqlserver; workflows ci.yml (black, flake8,
  sqlfluff, yamllint, dbt parse, dbt build+rollback smoke test+freshness+health+docs on ephemeral SQL
  Server, Airflow DAG tests, PR comment), pr-validation.yml (conventional title, branch rules, 1 MB limit,
  forbidden files, test-merge conflicts, conflict markers, PR size), deploy.yml (develop->development/dev,
  main->production/prod, GitHub environments, baseline+backup+auto-rollback, audit history, artifacts,
  Slack + commit comment), rollback.yml (redeploy ref / restore data), docs.yml (GitHub Pages),
  deployment-metrics.yml; dependabot, PR template. scripts/tests (5 pytest) pass.
  Verified: yamllint + shellcheck on every run block clean. actionlint NOT run (binary download denied
  by sandbox). Local CI simulation on a FRESH SQL Server container: restore script OK (71 tables),
  deploy.sh ci SUCCESS (24 models, 274 tests, HEALTHY), backup/restore smoke test OK (64 gold tests).
  sqlserver/restore_db.sh no longer hardcodes the SA password.
- Bonus: Grafana provisioned (datasource from env + 10-panel dashboard); API check: datasource OK, 10/10
  panel queries return data. Benchmark docs/PERFORMANCE.md (gold 28-159x faster). Lineage generator
  scripts/lineage_diagram.py -> docs/LINEAGE.md (Mermaid, 46 edges).
- Phase 7: README.md (new), docs/ARCHITECTURE.md + images/architecture.svg/.png, SETUP_GUIDE, MODELS
  (generated from manifest), TESTING, DEPLOYMENT_RUNBOOK, PRESENTATION, CONTRIBUTING; TROUBLESHOOTING
  extended (existing content kept). All relative links checked.
- Phase 8 (final verification, 2026-12-20): dbt build dev PASS=298 ERROR=0; health check 6/6 HEALTHY;
  DAG run final_1797776567 15/15 success; pytest 13 (airflow) + 5 (scripts) pass; black, flake8,
  sqlfluff, yamllint, shellcheck clean; restore_db.sh tested on fresh + existing server (idempotent);
  CI restore script re-tested on fresh server.

## Final audit
| Requirement | Implementation | Verification | Status |
|---|---|---|---|
| Bronze/silver/gold models | 8 / 6 / 7 models + 3 monitoring | dbt build PASS=298 | ✅ |
| Documentation & lineage | schema.yml for all models/columns, exposures, overview, docs/MODELS.md, LINEAGE.md | dbt docs generate, link check | ✅ |
| Schema tests | unique/not_null/relationships/accepted_values/dbt_utils | 274 tests pass | ✅ |
| >=3 custom generic tests | 5 in tests/generic | pass in build | ✅ |
| Business-logic tests | 8 singular + reconcile_sum/expression_is_true | pass in build | ✅ |
| Source freshness | per data class, ModifiedDate | runs; STALE expected (2014 data) | ✅ |
| Airflow DAG, deps, schedule | dbt_transform, task groups, 02:00 daily | 15/15 success, 13 pytest | ✅ |
| Retries, error handling, notifications | retries+backoff, timeouts, SLA, callbacks | pytest + alert logged in run | ✅ (Slack needs webhook) |
| CI: compile/test on PR, lint | ci.yml | jobs simulated locally (fresh SQL Server) | ✅ (not run on GitHub yet) |
| PR validation | pr-validation.yml | shellcheck/yamllint | ✅ (not run on GitHub yet) |
| Docs generation in CI | ci.yml artifacts + docs.yml Pages | dbt docs generate locally | ✅ (Pages needs enabling) |
| CD develop/main, deps/run/test | deploy.yml + deploy.sh | local dev/ci/prod deploys SUCCESS | ✅ (not run on GitHub yet) |
| Deployment logs, history | artifacts + audit.deployment_history | rows recorded, Grafana panel | ✅ |
| Dev vs prod | targets + schema prefix + GitHub environments | prod_* schemas built | ✅ |
| Notifications, badges | Slack + commit comment + README badges | Slack skipped (no webhook) | ⚠️ needs secret / OWNER/REPO |
| Rollback | auto restore + rollback.yml + rollback.sh | drills prod-003 + CI smoke test | ✅ |
| Pre/post-deploy validation | deploy.sh steps 1 and 6 | 6/6 HEALTHY | ✅ |
| Runbook, metrics, success rate | DEPLOYMENT_RUNBOOK.md, deployment_metrics.py + workflow | 5 unit tests | ✅ |
| README, architecture image, setup, troubleshooting, slides | docs/* | link check | ✅ |
| Bonus: Grafana, lineage, multi-env, performance | see above | API / benchmark verified | ✅ |
| Bonus: property/mutation testing | not implemented | - | ❌ |
| Not done by design: actionlint | binary download blocked by sandbox | yamllint + shellcheck instead | ⚠️ |

## GitHub delivery (2026-12-20) - repo ngthdong/dataops
- Branches: main, develop, feature/* (docker-environment, dbt-bronze-layer, dbt-silver-layer,
  dbt-gold-layer, pipeline-monitoring, airflow-orchestration, deployment-automation),
  ci/github-actions, docs/project-documentation; every change merged through a PR with
  Conventional Commit titles and small, focused commits.
- Course lab guides (0.-3., docker_commands.md) kept local only (they contain the lab default
  passwords; repo is public).
- Environments development + production (production restricted to main); Pages = GitHub Actions.
- First real CI run on PR #8 found 2 issues, fixed in the same PR: pytest pin conflicting with
  Airflow constraints; DAG param default 'ci' rejected by enum -> fallback to dev. Then 9/9 green.
- Deploy to development (run 50639110848): 24 models, 274 tests, HEALTHY, history recorded.
