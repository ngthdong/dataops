-- Gold: daily sales KPI mart - one row per order date.
with sales as (
    select * from {{ ref('slvr_sales_orders') }}
)

select
    order_date,
    count(distinct sales_order_id) as total_orders,
    count(distinct customer_id) as unique_customers,
    sum(order_qty) as total_items_sold,
    sum(line_total) as total_revenue,
    sum(line_total) / nullif(count(distinct sales_order_id), 0) as avg_order_value,
    count(distinct case when order_channel = 'Online' then sales_order_id end) as online_orders,
    count(distinct case when order_channel = 'Offline' then sales_order_id end) as offline_orders,
    sum(case when has_discount = 1 then line_total else 0 end) as discounted_revenue
from sales
group by order_date
