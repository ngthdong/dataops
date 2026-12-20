{#
    Custom generic test (business-logic validation): the total of a column
    must equal the total of a column in another model, within a tolerance.
    Catches rows lost or duplicated between layers (e.g. silver -> gold).

    Usage (model level):
      data_tests:
        - reconcile_sum:
            column_name: daily_revenue
            compare_model: ref('slvr_sales_orders')
            compare_column: line_total
            tolerance: 0.01
#}
{% test reconcile_sum(model, column_name, compare_model, compare_column, tolerance=0.01) %}

with model_total as (
    select cast(coalesce(sum({{ column_name }}), 0) as decimal(38, 4)) as total
    from {{ model }}
),

compare_total as (
    select cast(coalesce(sum({{ compare_column }}), 0) as decimal(38, 4)) as total
    from {{ compare_model }}
)

select
    m.total as model_total,
    c.total as compare_total,
    abs(m.total - c.total) as difference
from model_total as m
cross join compare_total as c
where abs(m.total - c.total) > {{ tolerance }}

{% endtest %}
