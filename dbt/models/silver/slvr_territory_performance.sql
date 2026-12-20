{{ config(materialized='view') }}

-- Silver: per-territory order totals joined with territory attributes.
with orders as (
    select
        order_id,
        territory_id,
        total_amount
    from {{ ref('brnz_orders') }}
),

territories as (
    select
        territory_id,
        territory_name,
        country_region_code,
        territory_group
    from {{ ref('brnz_territories') }}
),

territory_metrics as (
    select
        territory_id,
        count(order_id) as total_orders,
        sum(total_amount) as total_revenue,
        avg(total_amount) as avg_order_value
    from orders
    group by territory_id
)

select
    m.territory_id,
    t.territory_name,
    t.country_region_code,
    t.territory_group,
    m.total_orders,
    m.total_revenue,
    m.avg_order_value
from territory_metrics as m
left join territories as t
    on m.territory_id = t.territory_id
