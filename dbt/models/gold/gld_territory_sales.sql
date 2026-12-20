-- Gold: monthly sales by territory and product category - the main
-- slice-and-dice mart for regional reporting.
with sales as (
    select * from {{ ref('slvr_sales_orders') }}
),

products as (
    select
        product_id,
        category_name
    from {{ ref('slvr_products') }}
)

select
    datefromparts(year(s.order_date), month(s.order_date), 1) as order_month,
    s.territory_id,
    s.territory_name,
    s.territory_group,
    p.category_name,
    count(distinct s.sales_order_id) as total_orders,
    count(distinct s.customer_id) as unique_customers,
    sum(s.order_qty) as total_quantity,
    sum(s.line_total) as total_revenue,
    sum(s.discount_amount) as total_discount
from sales as s
inner join products as p
    on s.product_id = p.product_id
group by
    datefromparts(year(s.order_date), month(s.order_date), 1),
    s.territory_id,
    s.territory_name,
    s.territory_group,
    p.category_name
