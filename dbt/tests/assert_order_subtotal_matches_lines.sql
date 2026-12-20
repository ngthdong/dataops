-- Business rule: an order's subtotal must equal the sum of its line totals.
-- Returns the orders that break the rule (test passes when 0 rows).
with lines as (
    select
        order_id,
        sum(line_total) as lines_total
    from {{ ref('brnz_order_details') }}
    group by order_id
)

select
    o.order_id,
    o.subtotal,
    l.lines_total,
    abs(o.subtotal - coalesce(l.lines_total, 0)) as difference
from {{ ref('brnz_orders') }} as o
left join lines as l
    on o.order_id = l.order_id
where abs(o.subtotal - coalesce(l.lines_total, 0)) > 0.01
