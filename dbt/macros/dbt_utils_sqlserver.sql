{#
    T-SQL implementations of dbt_utils generic tests whose default SQL is not
    valid on SQL Server. dbt picks these automatically through the `dispatch`
    config in dbt_project.yml (search order: this project, then dbt_utils).

    - expression_is_true: default selects an unnamed column (`select 1`),
      which SQL Server rejects inside the view dbt wraps tests in.
    - equal_rowcount: default groups by a column alias, which T-SQL forbids.
#}

{% macro sqlserver__test_expression_is_true(model, expression, column_name) %}

select *
from {{ model }}
{% if column_name is none %}
where not ({{ expression }})
{% else %}
where not ({{ column_name }} {{ expression }})
{% endif %}

{% endmacro %}


{% macro sqlserver__test_equal_rowcount(model, compare_model, group_by_columns) %}

with model_count as (
    select count(*) as row_count from {{ model }}
),

compare_count as (
    select count(*) as row_count from {{ compare_model }}
)

select
    m.row_count as model_row_count,
    c.row_count as compare_row_count,
    abs(m.row_count - c.row_count) as diff_count
from model_count as m
cross join compare_count as c
where m.row_count <> c.row_count

{% endmacro %}
