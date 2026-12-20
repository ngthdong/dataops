{#
    Environment-aware schema naming.

    dev   -> bronze, silver, gold, ...          (unchanged local behaviour)
    other -> <target>_bronze, <target>_silver   (e.g. prod_gold, ci_silver)

    This keeps every environment isolated even when they share one SQL Server
    database. Point DBT_PROD_SQLSERVER_* at another server/database to isolate
    production physically as well.
#}
{% macro env_schema_prefix() -%}
    {{- '' if target.name == 'dev' else target.name ~ '_' -}}
{%- endmacro %}

{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set base = custom_schema_name | trim if custom_schema_name is not none else target.schema -%}
    {{- env_schema_prefix() ~ base -}}
{%- endmacro %}
