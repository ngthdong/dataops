{{ config(materialized='view') }}

-- Silver: per-customer order behaviour (one row per customer who ordered).
with customer_orders as (
    select
        customer_id,
        order_id,
        order_date,
        total_amount
    from {{ ref('brnz_orders') }}
)

select
    customer_id,
    count(order_id) as total_orders,
    sum(total_amount) as lifetime_value,
    avg(total_amount) as avg_order_value,
    min(order_date) as first_order_date,
    max(order_date) as last_order_date,
    datediff(day, min(order_date), max(order_date)) as customer_tenure_days
from customer_orders
group by customer_id
