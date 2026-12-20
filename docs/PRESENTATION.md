# Final presentation: 15 minutes

The slide outline, speaker notes and live demo script are below. Each `---` is one slide, so the file can be pasted into Marp, reveal.js or Google Slides as is.

---

## 1. Title (0:30)

**AdventureWorks DataOps Pipeline**
dbt · Airflow · SQL Server · GitHub Actions · Grafana
Team members and roles

---

## 2. Problem and goal (1:00)

- AdventureWorks is an OLTP database: normalised, and slow to query for analysis.
- **Goal:** trusted, tested and documented analytics marts, refreshed daily, where every change is deployed automatically and safely.
- **Success criteria:** zero manual steps from merge to production, tests at every layer, rollback in minutes.

---

## 3. Architecture (1:30)

![architecture](images/architecture.png)

- Medallion layers: bronze (views), silver (tables), gold (columnstore tables).
- Airflow orchestrates, GitHub Actions delivers, Grafana observes.
- dev, ci and prod are isolated by schema prefix.

---

## 4. Data models (1:30)

- 8 bronze, 6 silver, 7 gold, 3 monitoring models, plus 4 exposures. Lineage graph (dbt docs or [LINEAGE.md](LINEAGE.md)).
- Examples: `gld_territory_sales` (month × territory × category) and `gld_customer_analytics` (segmentation driven by `vars`).
- Every model and column is documented.

---

## 5. Testing (1:30)

- 274 data tests: schema, relationships, accepted values and ranges.
- 5 custom generic tests: `positive_value`, `not_in_future`, `date_in_range`, `reconcile_sum`, `min_row_count`.
- 8 singular business rules, for example header subtotal = sum of lines, and the running total is monotonic.
- Freshness SLAs by data class. They are stale by design on 2014 data, so the gate only alerts.

---

## 6. Orchestration (1:00)

- DAG `dbt_transform`: pre-checks → freshness gate → bronze → silver → gold (run + test each) → DQ → monitoring and docs.
- Retries with exponential backoff, timeouts, a 1-hour SLA, and Slack or log callbacks.

---

## 7. CI/CD (2:00)

- **PR:** lint (black, flake8, sqlfluff, yamllint) → `dbt build` on an **ephemeral SQL Server with real data** → rollback smoke test → DAG tests → PR comment.
- **PR validation:** conventional title, branch rules, 1 MB limit, merge conflicts.
- **CD:** `develop` deploys to dev and `main` deploys to prod. Each deploy runs validate → backup → run → test → health check → docs.
- **Automatic rollback** on any failure. Deployment history, Slack, badges.

---

## 8. Live demo (4:00), see the script below

---

## 9. Monitoring and performance (1:00)

- Grafana: success rate, failed nodes, durations, slowest models, test failures, and dev/prod deployment history.
- Gold marts are 28–159× faster than live queries ([PERFORMANCE.md](PERFORMANCE.md)).

---

## 10. Challenges and solutions (1:00)

| Challenge | Solution |
|---|---|
| Built for macOS, run on Linux (`host.docker.internal`, file permissions) | Compose service names, `AIRFLOW_UID` |
| `dbt_utils` tests generate invalid T-SQL | T-SQL overrides through `dispatch` |
| Sum reconciliation off by 0.025 | Cast after aggregating, not per row |
| The rollback drill found restored views named `__dbt_tmp` | Rewrite the definitions and verify after restore |
| Freshness on static sample data | Data-class SLAs, with an alert-only gate controlled by a flag |

---

## 11. Lessons learned and next steps (0:30)

- Drills find real bugs, so test the rollback, not only the deployment.
- Next steps: incremental models for orders, dbt snapshots (SCD2) for customers, a separate production server, and data contracts.

---

## Live demo script (4 minutes)

Prepare before the talk: the stack is running, the DAG has run at least once, Grafana and Airflow are open in browser tabs, and a feature branch is ready with a small change.

1. **Airflow (60 s):** trigger `dbt_transform`, show the **Graph** view with the task groups and point out retries and the freshness alert in the log.
2. **dbt docs (45 s):** http://localhost:8001. Open `gld_territory_sales`, then the lineage graph.
3. **CI (60 s):** open the prepared PR. Show the green checks, the CI summary comment, and the dbt artifacts.
4. **Deploy and rollback (60 s):** show a completed *Deploy* run (summary with the health check). Then show a drill run with `simulate_failure=true`: "rolled back" and the restored data.
   - If no GitHub run is available, run this locally: `docker compose exec -e SIMULATE_FAILURE=true dbt bash /usr/app/scripts/deploy.sh prod`.
5. **Grafana (15 s):** the dashboard updates with the deployment that just ran.

Fallback if the network is down: screenshots of each step, kept in `docs/images/`.
