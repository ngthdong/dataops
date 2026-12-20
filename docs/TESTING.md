# Testing strategy

The pipeline is tested at five levels, from the quickest check to the most thorough:

| Level | Tool | Where it runs |
|---|---|---|
| Code style and SQL lint | black, flake8, sqlfluff (T-SQL dialect + dbt templater), yamllint | pre-commit, CI `lint-*` jobs |
| Project validity | `dbt parse`, `dbt compile` | CI `dbt-parse`, deploy pre-validation |
| Data tests (274) | dbt schema tests, custom generic tests, singular tests | `dbt build` / `dbt test`, Airflow per layer, CI, every deployment |
| Source freshness | `dbt source freshness` | Airflow gate, CI (report only) |
| Orchestration and tooling | pytest: 13 DAG and alert tests, 5 deployment-metrics tests | CI `airflow-dag-tests`, locally |
| Post-deployment | `scripts/health_check.py` (6 checks) | every deployment and rollback |

## Data tests by category

| Category | Count | Examples |
|---|---|---|
| Source tests | 16 | `unique` / `not_null` on the primary key of every source table |
| Primary keys | every model | `unique` + `not_null`, or `dbt_utils.unique_combination_of_columns` for composite keys |
| Referential integrity | relationships tests | `brnz_order_details.sales_order_id → brnz_orders`, `slvr_sales_orders.customer_id → slvr_customers`, … |
| Domain values | `accepted_values` | order status 1–6, person type, product class/style, customer value segment, product performance tier |
| Ranges | `dbt_utils.accepted_range`, `positive_value`, `date_in_range` | quantities > 0, discount 0–1, success rate 0–100 |
| Business logic | `dbt_utils.expression_is_true`, `reconcile_sum`, `equal_rowcount`, singular tests | `total_amount = subtotal + tax + freight`, `gross − discount = line_total`, `online + offline = total orders`, gold revenue = silver revenue |
| Completeness | `min_row_count` | every gold mart has rows |
| Singular | 8 | see below |

### Custom generic tests (`dbt/tests/generic`)

| Test | Purpose | Example |
|---|---|---|
| `positive_value(allow_zero=false)` | Values must be > 0 (or ≥ 0) | `line_total`, `unit_price` |
| `not_in_future(tolerance_days=0)` | No dates after today | `order_date`, `modified_date` |
| `date_in_range(min_date, max_date=today)` | Dates inside a business window | `order_date >= var('min_valid_order_date')` |
| `reconcile_sum(column_name, compare_model, compare_column, tolerance)` | Totals match across layers, which catches lost or duplicated rows | `gld_sales_summary.daily_revenue` vs `slvr_sales_orders.line_total` |
| `min_row_count(min_rows)` | Guards against a model silently becoming empty | every gold model |

### Singular business-rule tests (`dbt/tests`)

| Test | Rule |
|---|---|
| `assert_lifetime_value_is_positive` | Every customer in `slvr_customer_metrics` has lifetime value > 0 |
| `assert_order_dates_not_in_future` | No order is dated after today |
| `assert_orders_have_valid_customer` | Every order belongs to an existing customer |
| `assert_order_subtotal_matches_lines` | Header subtotal equals the sum of its line totals |
| `assert_order_dates_are_sequential` | `due_date` and `ship_date` are never before `order_date` |
| `assert_running_total_is_monotonic` | The running revenue in `gld_sale_summary_mart` never decreases |
| `assert_customer_segment_matches_thresholds` | Segments match `high_value_customer_threshold` / `medium_value_customer_threshold` |
| `assert_deployment_drill` | Always passes, unless `--vars '{simulate_deployment_failure: true}'` is set (used for rollback drills) |

### SQL Server compatibility

`dbt_utils.expression_is_true` and `dbt_utils.equal_rowcount` generate SQL that SQL Server rejects. T-SQL versions in `macros/dbt_utils_sqlserver.sql` replace them through `dispatch` in `dbt_project.yml`, so the same YAML works unchanged.

## Source freshness

`loaded_at_field: ModifiedDate`. The thresholds follow how often each kind of data is expected to change:

| Data class | Tables | Warn after | Error after |
|---|---|---|---|
| Transactional | SalesOrderHeader, SalesOrderDetail | 24 h | 48 h |
| Master data | Customer, Person | 48 h | 7 days |
| Reference / catalogue data | SalesTerritory, Product, ProductSubcategory, ProductCategory | 30 days | 90 days |

AdventureWorks2014 is a static snapshot (last change in 2014), so **every source reports `ERROR STALE`, which is the expected and correct result.** In Airflow, `check_source_freshness` always alerts on stale sources. It fails the DAG only when `FRESHNESS_ENFORCE=true`, which is the setting for a live source. CI runs freshness as report-only.

## Running tests

```bash
docker compose exec dbt dbt test                                   # everything
docker compose exec dbt dbt test --select tag:gold                 # one layer
docker compose exec dbt dbt test --select test_type:singular       # business rules
docker compose exec dbt dbt test --select test_name:reconcile_sum  # one custom test
docker compose exec dbt dbt source freshness
docker compose exec airflow-scheduler pytest -q /opt/airflow/tests
python -m pytest -q scripts/tests                                  # needs pytest locally
```

Every test result is also stored in `audit.dbt_run_results`. Failed tests appear in the Grafana panel *Recent test failures*.

## Writing a new test

1. Use a schema test in the layer's `schema.yml` for column rules, a custom generic test when the same rule applies to several models, and a singular test in `dbt/tests/` for a one-off business rule.
2. Document it, in `tests/schema.yml` for singular tests or in the macro header for generic tests.
3. Run `dbt test --select <model>` locally. CI runs the full suite on the PR.
