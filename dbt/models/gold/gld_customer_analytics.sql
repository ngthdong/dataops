-- Gold: customer segmentation mart - value segment and loyalty type for every
-- customer who placed at least one order.
with customers as (
    select * from {{ ref('slvr_customers') }}
),

metrics as (
    select * from {{ ref('slvr_customer_metrics') }}
)

select
    c.customer_id,
    c.full_name,
    c.customer_type as account_type,
    c.territory_id,
    c.territory_name,
    m.total_orders,
    m.lifetime_value,
    m.avg_order_value,
    m.first_order_date,
    m.last_order_date,
    m.customer_tenure_days,
    case
        when m.lifetime_value >= {{ var('high_value_customer_threshold') }} then 'High Value'
        when m.lifetime_value >= {{ var('medium_value_customer_threshold') }} then 'Medium Value'
        else 'Low Value'
    end as customer_segment,
    case
        when m.customer_tenure_days >= 365 then 'Loyal'
        when m.customer_tenure_days >= 180 then 'Regular'
        else 'New'
    end as customer_type
from customers as c
inner join metrics as m
    on c.customer_id = m.customer_id
