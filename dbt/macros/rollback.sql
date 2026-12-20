{#
    Data-level backup and rollback, used by deployments.

    backup_layers   copies every table of <env>bronze/silver/gold into
                    <env><layer>_backup and stores every view definition in
                    <env><layer>_backup.__view_definitions.
    restore_layers  drops the current objects of each layer and rebuilds them
                    from the backup (tables + views), in bronze -> silver ->
                    gold order so view dependencies resolve.

    Usage (scripts/deploy.sh and .github/workflows/deploy.yml):
      dbt run-operation backup_layers  --target prod
      dbt run-operation restore_layers --target prod
#}

{% macro _layer_schemas(layers) -%}
    {%- set out = [] -%}
    {%- for layer in layers -%}
        {%- do out.append(env_schema_prefix() ~ layer) -%}
    {%- endfor -%}
    {{- return(out) -}}
{%- endmacro %}


{% macro backup_layers(layers=['bronze', 'silver', 'gold'], suffix='_backup') %}
    {% for src in _layer_schemas(layers) %}
        {% set bkp = src ~ suffix %}
        {% set sql %}
DECLARE @src SYSNAME = N'{{ src }}', @bkp SYSNAME = N'{{ bkp }}', @sql NVARCHAR(MAX);

IF SCHEMA_ID(@src) IS NOT NULL
BEGIN
    IF SCHEMA_ID(@bkp) IS NULL
        EXEC (N'CREATE SCHEMA ' + @bkp);

    -- 1. drop the previous backup
    SET @sql = N'';
    SELECT @sql = @sql + N'DROP TABLE ' + QUOTENAME(@bkp) + N'.' + QUOTENAME(name) + N';'
    FROM sys.tables WHERE schema_id = SCHEMA_ID(@bkp);
    EXEC sp_executesql @sql;

    -- 2. copy every table
    SET @sql = N'';
    SELECT @sql = @sql + N'SELECT * INTO ' + QUOTENAME(@bkp) + N'.' + QUOTENAME(name)
        + N' FROM ' + QUOTENAME(@src) + N'.' + QUOTENAME(name) + N';'
    FROM sys.tables WHERE schema_id = SCHEMA_ID(@src);
    EXEC sp_executesql @sql;

    -- 3. keep view definitions
    SET @sql = N'CREATE TABLE ' + QUOTENAME(@bkp) + N'.[__view_definitions] '
        + N'(view_name SYSNAME NOT NULL, definition NVARCHAR(MAX) NOT NULL);'
        + N'INSERT INTO ' + QUOTENAME(@bkp) + N'.[__view_definitions] '
        + N'SELECT v.name, m.definition FROM sys.views v '
        + N'JOIN sys.sql_modules m ON m.object_id = v.object_id '
        + N'WHERE v.schema_id = SCHEMA_ID(@s);'
        + N'CREATE TABLE ' + QUOTENAME(@bkp) + N'.[__backup_info] '
        + N'(source_schema SYSNAME, backup_taken_at DATETIME2 DEFAULT SYSUTCDATETIME());'
        + N'INSERT INTO ' + QUOTENAME(@bkp) + N'.[__backup_info] (source_schema) VALUES (@s);';
    EXEC sp_executesql @sql, N'@s SYSNAME', @s = @src;
END
        {% endset %}
        {% do run_query(sql) %}
        {% set counts = run_query(
            "SELECT (SELECT COUNT(*) FROM sys.tables WHERE schema_id = SCHEMA_ID('" ~ bkp ~ "')) - 2,"
            ~ " (SELECT COUNT(*) FROM sys.views WHERE schema_id = SCHEMA_ID('" ~ src ~ "'))"
        ) %}
        {% if counts.rows[0][0] is not none and counts.rows[0][0] >= 0 %}
            {{ log("Backed up " ~ src ~ " -> " ~ bkp ~ ": " ~ counts.rows[0][0] ~ " tables, "
                   ~ counts.rows[0][1] ~ " views", info=True) }}
        {% else %}
            {{ log("Schema " ~ src ~ " does not exist yet - nothing to back up", info=True) }}
        {% endif %}
    {% endfor %}
{% endmacro %}


{% macro restore_layers(layers=['bronze', 'silver', 'gold'], suffix='_backup') %}
    {# Validate every backup first so we never restore half of the warehouse #}
    {% for src in _layer_schemas(layers) %}
        {% set bkp = src ~ suffix %}
        {% set check = run_query("SELECT OBJECT_ID('[" ~ bkp ~ "].[__backup_info]', 'U')") %}
        {% if check.rows[0][0] is none %}
            {{ exceptions.raise_compiler_error("No backup found in schema " ~ bkp ~ " - cannot roll back " ~ src) }}
        {% endif %}
    {% endfor %}

    {% for src in _layer_schemas(layers) %}
        {% set bkp = src ~ suffix %}
        {% set sql %}
DECLARE @src SYSNAME = N'{{ src }}', @bkp SYSNAME = N'{{ bkp }}', @sql NVARCHAR(MAX);

IF SCHEMA_ID(@src) IS NULL
    EXEC (N'CREATE SCHEMA ' + @src);

-- 1. remove the objects created by the failed deployment
SET @sql = N'';
SELECT @sql = @sql + N'DROP VIEW ' + QUOTENAME(@src) + N'.' + QUOTENAME(name) + N';'
FROM sys.views WHERE schema_id = SCHEMA_ID(@src);
EXEC sp_executesql @sql;

SET @sql = N'';
SELECT @sql = @sql + N'DROP TABLE ' + QUOTENAME(@src) + N'.' + QUOTENAME(name) + N';'
FROM sys.tables WHERE schema_id = SCHEMA_ID(@src);
EXEC sp_executesql @sql;

-- 2. restore tables (+ clustered columnstore index, as dbt-sqlserver builds them)
SET @sql = N'';
SELECT @sql = @sql
    + N'SELECT * INTO ' + QUOTENAME(@src) + N'.' + QUOTENAME(name)
    + N' FROM ' + QUOTENAME(@bkp) + N'.' + QUOTENAME(name) + N';'
    + N'CREATE CLUSTERED COLUMNSTORE INDEX ' + QUOTENAME(N'cci_' + name)
    + N' ON ' + QUOTENAME(@src) + N'.' + QUOTENAME(name) + N';'
FROM sys.tables
WHERE schema_id = SCHEMA_ID(@bkp) AND name NOT IN (N'__view_definitions', N'__backup_info');
EXEC sp_executesql @sql;

-- 3. recreate views one by one (CREATE VIEW must be alone in its batch).
--    dbt-sqlserver creates views as <name>__dbt_tmp and renames them, so the
--    stored definition still carries the temporary name: put the real one back.
DECLARE @def NVARCHAR(MAX), @view SYSNAME;
DECLARE view_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT view_name, definition FROM {{ bkp }}.[__view_definitions];
OPEN view_cursor;
FETCH NEXT FROM view_cursor INTO @view, @def;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @def = REPLACE(@def, @view + N'__dbt_tmp', @view);
    EXEC sp_executesql @def;
    FETCH NEXT FROM view_cursor INTO @view, @def;
END;
CLOSE view_cursor;
DEALLOCATE view_cursor;
        {% endset %}
        {% do run_query(sql) %}
        {# verify: every backed-up table and view is back under its real name #}
        {% set check %}
SELECT
    (SELECT COUNT(*) FROM sys.tables WHERE schema_id = SCHEMA_ID('{{ bkp }}')
        AND name NOT IN ('__view_definitions', '__backup_info'))
  - (SELECT COUNT(*) FROM sys.tables t WHERE t.schema_id = SCHEMA_ID('{{ src }}')
        AND EXISTS (SELECT 1 FROM sys.tables b WHERE b.schema_id = SCHEMA_ID('{{ bkp }}') AND b.name = t.name)),
    (SELECT COUNT(*) FROM {{ bkp }}.[__view_definitions] d
        WHERE OBJECT_ID(QUOTENAME('{{ src }}') + '.' + QUOTENAME(d.view_name), 'V') IS NULL)
        {% endset %}
        {% set missing = run_query(check).rows[0] %}
        {% if missing[0] != 0 or missing[1] != 0 %}
            {{ exceptions.raise_compiler_error("Restore of " ~ src ~ " incomplete: " ~ missing[0]
                ~ " tables and " ~ missing[1] ~ " views missing") }}
        {% endif %}
        {{ log("Restored " ~ src ~ " from " ~ bkp ~ " (verified)", info=True) }}
    {% endfor %}
{% endmacro %}
