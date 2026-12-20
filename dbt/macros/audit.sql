{#
    Pipeline observability.

    <env>audit.dbt_run_results    one row per model/test/seed executed
                                  (written by the on-run-end hook)
    <env>audit.deployment_history one row per deployment event
                                  (written by `dbt run-operation log_deployment`)

    Both tables feed the monitoring models (models/monitoring) and the Grafana
    dashboard (monitoring/grafana).
#}

{% macro audit_schema() -%}
    {{- env_schema_prefix() ~ 'audit' -}}
{%- endmacro %}


{% macro create_audit_tables() -%}
    {%- if execute -%}
        {%- set schema = audit_schema() -%}
IF SCHEMA_ID('{{ schema }}') IS NULL
    EXEC('CREATE SCHEMA [{{ schema }}]');

IF OBJECT_ID('[{{ schema }}].[dbt_run_results]', 'U') IS NULL
    CREATE TABLE [{{ schema }}].[dbt_run_results] (
        id               BIGINT IDENTITY(1, 1) PRIMARY KEY,
        invocation_id    VARCHAR(64)    NOT NULL,
        run_started_at   DATETIME2      NOT NULL,
        logged_at        DATETIME2      NOT NULL DEFAULT SYSUTCDATETIME(),
        target_name      VARCHAR(32)    NOT NULL,
        dbt_command      VARCHAR(32)    NOT NULL,
        node_id          VARCHAR(400)   NOT NULL,
        node_name        VARCHAR(256)   NOT NULL,
        resource_type    VARCHAR(32)    NOT NULL,
        layer            VARCHAR(32)    NULL,
        status           VARCHAR(32)    NOT NULL,
        execution_time_s DECIMAL(12, 3) NULL,
        rows_affected    BIGINT         NULL,
        failures         BIGINT         NULL,
        message          NVARCHAR(2000) NULL,
        git_sha          VARCHAR(64)    NULL,
        triggered_by     VARCHAR(64)    NULL
    );

IF OBJECT_ID('[{{ schema }}].[deployment_history]', 'U') IS NULL
    CREATE TABLE [{{ schema }}].[deployment_history] (
        id            BIGINT IDENTITY(1, 1) PRIMARY KEY,
        deployment_id VARCHAR(100)   NOT NULL,
        environment   VARCHAR(32)    NOT NULL,
        status        VARCHAR(32)    NOT NULL,
        git_sha       VARCHAR(64)    NULL,
        git_ref       VARCHAR(200)   NULL,
        triggered_by  VARCHAR(100)   NULL,
        details       NVARCHAR(2000) NULL,
        logged_at     DATETIME2      NOT NULL DEFAULT SYSUTCDATETIME()
    );
    {%- endif -%}
{%- endmacro %}


{% macro _sql_str(value, max_len=1900) -%}
    {%- if value is none -%}NULL
    {%- else -%}N'{{ (value | string)[:max_len] | replace("'", "''") }}'
    {%- endif -%}
{%- endmacro %}


{% macro _sql_num(value) -%}
    {%- if value is none or (value is number and value < 0) -%}NULL
    {%- else -%}{{ value }}
    {%- endif -%}
{%- endmacro %}


{% macro log_run_results(results) -%}
    {%- if execute and flags.WHICH in ['run', 'test', 'build', 'seed', 'snapshot'] and results -%}
        {%- set schema = audit_schema() -%}
        {%- set git_sha = env_var('GIT_SHA', 'local') -%}
        {%- set triggered_by = env_var('DBT_TRIGGERED_BY', 'manual') -%}
        {%- set rows = [] -%}
        {%- for r in results -%}
            {%- set node = r.node -%}
            {%- set response = r.adapter_response or {} -%}
            {%- set layer = node.fqn[1] if node.fqn | length > 2 else none -%}
            {%- set row -%}
(
    '{{ invocation_id }}',
    '{{ run_started_at.strftime("%Y-%m-%d %H:%M:%S") }}',
    '{{ target.name }}',
    '{{ flags.WHICH }}',
    {{ _sql_str(node.unique_id, 400) }},
    {{ _sql_str(node.name, 256) }},
    '{{ node.resource_type }}',
    {{ _sql_str(layer, 32) }},
    '{{ r.status }}',
    {{ _sql_num(r.execution_time | round(3)) }},
    {{ _sql_num(response.get('rows_affected')) }},
    {{ _sql_num(r.failures) }},
    {{ _sql_str(r.message) }},
    {{ _sql_str(git_sha, 64) }},
    {{ _sql_str(triggered_by, 64) }}
)
            {%- endset -%}
            {%- do rows.append(row) -%}
        {%- endfor -%}
        {%- for chunk in rows | batch(500) %}
INSERT INTO [{{ schema }}].[dbt_run_results] (
    invocation_id, run_started_at, target_name, dbt_command, node_id, node_name,
    resource_type, layer, status, execution_time_s, rows_affected, failures,
    message, git_sha, triggered_by
)
VALUES {{ chunk | join(',') }};
        {%- endfor -%}
    {%- endif -%}
{%- endmacro %}


{#
    Record a deployment event. Used by scripts/deploy.sh and the GitHub
    Actions deploy workflow:

    dbt run-operation log_deployment --args '{deployment_id: abc, status: success}'
#}
{% macro log_deployment(deployment_id, status, git_sha=none, git_ref=none, triggered_by=none, details=none) -%}
    {%- set schema = audit_schema() -%}
    {%- do run_query(create_audit_tables()) -%}
    {%- set sql -%}
INSERT INTO [{{ schema }}].[deployment_history]
    (deployment_id, environment, status, git_sha, git_ref, triggered_by, details)
VALUES (
    {{ _sql_str(deployment_id, 100) }},
    '{{ target.name }}',
    {{ _sql_str(status, 32) }},
    {{ _sql_str(git_sha or env_var('GIT_SHA', 'local'), 64) }},
    {{ _sql_str(git_ref, 200) }},
    {{ _sql_str(triggered_by or env_var('DBT_TRIGGERED_BY', 'manual'), 100) }},
    {{ _sql_str(details) }}
);
    {%- endset -%}
    {%- do run_query(sql) -%}
    {{ log("Deployment " ~ deployment_id ~ " on " ~ target.name ~ " recorded as '" ~ status ~ "'", info=True) }}
{%- endmacro %}
