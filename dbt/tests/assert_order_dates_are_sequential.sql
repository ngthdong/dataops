-- Business rule: an order cannot be due or shipped before it was placed.
select
    sales_order_id,
    order_date,
    due_date,
    ship_date
from {{ ref('slvr_sales_orders') }}
where
    due_date < order_date
    or ship_date < order_date
