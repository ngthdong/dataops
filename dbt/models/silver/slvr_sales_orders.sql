-- Silver: order-line grain sales fact.
-- Joins order headers with their lines, keeps only valid lines and derives
-- channel, status label and discount/amount measures.
with orders as (
    select * from {{ ref('brnz_orders') }}
),

order_details as (
    select * from {{ ref('brnz_order_details') }}
),

territories as (
    select * from {{ ref('brnz_territories') }}
),

joined as (
    select
        o.order_id as sales_order_id,
        d.order_detail_id,
        o.order_number as sales_order_number,
        o.purchase_order_number,
        o.order_date,
        o.due_date,
        o.ship_date,
        o.status,
        case o.status
            when 1 then 'In Process'
            when 2 then 'Approved'
            when 3 then 'Backordered'
            when 4 then 'Rejected'
            when 5 then 'Shipped'
            when 6 then 'Cancelled'
        end as status_description,
        case
            when o.online_order_flag = 1 then 'Online'
            else 'Offline'
        end as order_channel,
        o.customer_id,
        o.sales_person_id,
        o.territory_id,
        t.territory_name,
        t.territory_group,
        d.product_id,
        d.special_offer_id,
        d.quantity as order_qty,
        d.unit_price,
        d.unit_price_discount,
        d.line_total,
        d.unit_price * d.quantity as gross_amount,
        d.unit_price * d.quantity - d.line_total as discount_amount,
        d.line_total / nullif(d.quantity, 0) as effective_unit_price,
        case
            when d.unit_price_discount > 0 then 1
            else 0
        end as has_discount,
        datediff(day, o.order_date, o.ship_date) as days_to_ship
    from orders as o
    inner join order_details as d
        on o.order_id = d.order_id
    left join territories as t
        on o.territory_id = t.territory_id
)

select * from joined
where
    order_qty > 0
    and unit_price >= 0
