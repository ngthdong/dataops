"""Generate the Grafana provisioning files (datasource + dashboard JSON).

Run from the repository root:  python3 monitoring/grafana/generate_dashboard.py
"""

import json
import pathlib

root = pathlib.Path("monitoring/grafana")
D = "$"
(root / "provisioning/datasources/mssql.yml").write_text(
    f"""# Provisioned SQL Server datasource. Credentials come from the container
# environment (docker-compose.yml -> .env); nothing is stored in this file.
apiVersion: 1
datasources:
  - name: AdventureWorks DWH
    uid: adventureworks-mssql
    type: mssql
    access: proxy
    url: sqlserver:1433
    user: {D}{{DBT_SQLSERVER_USER}}
    isDefault: true
    jsonData:
      database: {D}{{DBT_SQLSERVER_DATABASE}}
      encrypt: "false"
      maxOpenConns: 5
    secureJsonData:
      password: {D}{{DBT_SQLSERVER_PASSWORD}}
    editable: false
"""
)
(root / "provisioning/dashboards/dashboards.yml").write_text(
    """apiVersion: 1
providers:
  - name: dataops
    folder: DataOps
    type: file
    disableDeletion: true
    allowUiUpdates: false
    options:
      path: /var/lib/grafana/dashboards
"""
)

ds = {"type": "mssql", "uid": "adventureworks-mssql"}
pid = iter(range(1, 100))


def panel(title, kind, sql, x, y, w, h, fmt="table", **extra):
    p = {
        "id": next(pid),
        "title": title,
        "type": kind,
        "datasource": ds,
        "gridPos": {"x": x, "y": y, "w": w, "h": h},
        "targets": [
            {
                "refId": "A",
                "datasource": ds,
                "format": fmt,
                "rawQuery": True,
                "editorMode": "code",
                "rawSql": sql.strip(),
            }
        ],
    }
    p.update(extra)
    return p


def stat(title, sql, x, unit="none", thresholds=None, desc=""):
    steps = thresholds or [{"color": "green", "value": None}]
    return panel(
        title,
        "stat",
        sql,
        x,
        0,
        6,
        4,
        description=desc,
        fieldConfig={
            "defaults": {"unit": unit, "thresholds": {"mode": "absolute", "steps": steps}},
            "overrides": [],
        },
        options={
            "colorMode": "background",
            "reduceOptions": {"calcs": ["lastNotNull"], "fields": "", "values": False},
        },
    )


red_green = [
    {"color": "red", "value": None},
    {"color": "orange", "value": 90},
    {"color": "green", "value": 99},
]
panels = [
    stat(
        "Pipeline success rate (7d)",
        """
select cast(100.0 * sum(successful_runs) / nullif(sum(total_runs), 0) as decimal(5,2)) as success_rate
from monitoring.mon_pipeline_daily_health
where run_date >= dateadd(day, -7, cast(sysutcdatetime() as date))""",
        0,
        "percent",
        red_green,
        "Share of dbt invocations (run/test/build) without failed nodes, dev environment",
    ),
    stat(
        "Failed nodes (24h)",
        """
select count(*) as failed_nodes from audit.dbt_run_results
where status in ('error', 'fail') and logged_at >= dateadd(hour, -24, sysutcdatetime())""",
        6,
        "none",
        [{"color": "green", "value": None}, {"color": "red", "value": 1}],
    ),
    stat(
        "Deployment success rate (dev)",
        """
select cast(100.0 * sum(case when final_status = 'success' then 1 else 0 end)
            / nullif(count(*), 0) as decimal(5,2)) as rate
from monitoring.mon_deployment_history""",
        12,
        "percent",
        red_green,
    ),
    stat(
        "Deployment success rate (prod)",
        """
select cast(100.0 * sum(case when final_status = 'success' then 1 else 0 end)
            / nullif(count(*), 0) as decimal(5,2)) as rate
from prod_monitoring.mon_deployment_history""",
        18,
        "percent",
        red_green,
        "Rollback drills count as non-successful deployments",
    ),
    panel(
        "dbt runs per day",
        "barchart",
        """
select convert(varchar(10), run_date, 23) as day,
       sum(successful_runs) as succeeded, sum(failed_runs) as failed
from monitoring.mon_pipeline_daily_health
where run_date >= dateadd(day, -30, cast(sysutcdatetime() as date))
group by run_date order by run_date""",
        0,
        4,
        12,
        8,
        options={
            "stacking": "normal",
            "xField": "day",
            "legend": {"displayMode": "list", "placement": "bottom"},
        },
        fieldConfig={
            "defaults": {},
            "overrides": [
                {
                    "matcher": {"id": "byName", "options": "succeeded"},
                    "properties": [{"id": "color", "value": {"mode": "fixed", "fixedColor": "green"}}],
                },
                {
                    "matcher": {"id": "byName", "options": "failed"},
                    "properties": [{"id": "color", "value": {"mode": "fixed", "fixedColor": "red"}}],
                },
            ],
        },
    ),
    panel(
        "Pipeline duration (s)",
        "timeseries",
        """
select run_started_at as time, total_execution_time_s as duration_s
from monitoring.mon_pipeline_runs
where $__timeFilter(run_started_at) and dbt_command in ('run', 'build')
order by run_started_at""",
        12,
        4,
        12,
        8,
        fmt="time_series",
        fieldConfig={
            "defaults": {"unit": "s", "custom": {"drawStyle": "points", "pointSize": 6}},
            "overrides": [],
        },
    ),
    panel(
        "Slowest models (avg seconds, 7d)",
        "bargauge",
        """
select top 10 node_name, cast(avg(execution_time_s) as decimal(10,2)) as avg_s
from audit.dbt_run_results
where resource_type = 'model' and logged_at >= dateadd(day, -7, sysutcdatetime())
group by node_name order by avg_s desc""",
        0,
        12,
        12,
        9,
        options={
            "orientation": "horizontal",
            "displayMode": "gradient",
            "reduceOptions": {"values": True, "calcs": [], "fields": ""},
        },
        fieldConfig={"defaults": {"unit": "s"}, "overrides": []},
    ),
    panel(
        "Recent test failures",
        "table",
        """
select top 50 logged_at, target_name, node_name, status, failures, left(message, 200) as message
from audit.dbt_run_results
where status in ('error', 'fail', 'warn')
order by logged_at desc""",
        12,
        12,
        12,
        9,
    ),
    panel(
        "Recent pipeline runs",
        "table",
        """
select top 20 run_started_at, target_name, dbt_command, triggered_by, git_sha, nodes_executed,
       nodes_failed, total_execution_time_s, run_status
from monitoring.mon_pipeline_runs order by run_started_at desc""",
        0,
        21,
        24,
        8,
    ),
    panel(
        "Deployment history (dev + prod)",
        "table",
        """
select top 30 * from (
  select environment, deployment_id, git_sha, git_ref, triggered_by, started_at, duration_s, final_status
  from monitoring.mon_deployment_history
  union all
  select environment, deployment_id, git_sha, git_ref, triggered_by, started_at, duration_s, final_status
  from prod_monitoring.mon_deployment_history
) d order by started_at desc""",
        0,
        29,
        24,
        9,
    ),
]
dashboard = {
    "uid": "dataops-pipeline",
    "title": "DataOps - dbt pipeline & deployments",
    "tags": ["dataops", "dbt"],
    "timezone": "utc",
    "schemaVersion": 39,
    "version": 1,
    "refresh": "1m",
    "time": {"from": "now-30d", "to": "now"},
    "editable": False,
    "panels": panels,
}
(root / "dashboards/dataops_pipeline.json").write_text(
    json.dumps(dashboard, indent=2, ensure_ascii=False) + "\n"
)
print("ok", len(panels))
