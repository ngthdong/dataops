{{ config(materialized='view') }}

-- Silver: per-product sales performance (one row per product that sold).
with order_details as (
    select
        product_id,
        order_id,
        quantity,
        unit_price,
        line_total
    from {{ ref('brnz_order_details') }}
)

select
    product_id,
    count(distinct order_id) as times_ordered,
    sum(quantity) as total_quantity_sold,
    sum(line_total) as total_revenue,
    avg(unit_price) as avg_selling_price
from order_details
group by product_id
