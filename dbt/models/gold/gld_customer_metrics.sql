-- Gold: customer 360 mart - one row per customer (including customers who
-- never ordered), with order KPIs based on order lines.
with customers as (
    select * from {{ ref('slvr_customers') }}
),

sales as (
    select * from {{ ref('slvr_sales_orders') }}
),

customer_sales as (
    select
        customer_id,
        count(distinct sales_order_id) as total_orders,
        sum(line_total) as total_revenue,
        sum(order_qty) as total_items_purchased,
        min(order_date) as first_order_date,
        max(order_date) as last_order_date,
        count(distinct case when has_discount = 1 then sales_order_id end) as orders_with_discount
    from sales
    group by customer_id
)

select
    c.customer_id,
    c.full_name,
    c.customer_type,
    c.territory_id,
    c.territory_name,
    coalesce(s.total_orders, 0) as total_orders,
    coalesce(s.total_revenue, 0) as total_revenue,
    coalesce(s.total_revenue / nullif(s.total_orders, 0), 0) as avg_order_value,
    coalesce(s.total_items_purchased, 0) as total_items_purchased,
    s.first_order_date,
    s.last_order_date,
    coalesce(s.orders_with_discount, 0) as orders_with_discount
from customers as c
left join customer_sales as s
    on c.customer_id = s.customer_id
