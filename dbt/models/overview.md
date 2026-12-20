{% docs __overview__ %}
# AdventureWorks DataOps Pipeline

Medallion-architecture transformation project for the AdventureWorks2014
SQL Server database, orchestrated by Apache Airflow and deployed by GitHub
Actions.

| Layer | Schema (dev) | Materialisation | Purpose |
|---|---|---|---|
| Sources | `Sales`, `Production`, `Person` | - | Raw OLTP tables, freshness-checked |
| Bronze | `bronze` | view | 1:1 with source tables: renamed, trimmed, typed |
| Silver | `silver` | table / view | Conformed entities: joins + business rules |
| Gold | `gold` | table (columnstore) | Analysis-ready marts |
| Monitoring | `monitoring` | view | Pipeline run & deployment health |

Other environments use prefixed schemas (`prod_gold`, `ci_silver`, ...).

**Quality gates**: schema tests (unique, not_null, relationships,
accepted_values), five custom generic tests (`positive_value`,
`not_in_future`, `date_in_range`, `reconcile_sum`, `min_row_count`),
singular business-rule tests and source freshness.

Use the lineage graph (bottom-right button) to follow data from the
AdventureWorks sources to the exposures (dashboards and analyses).
{% enddocs %}
