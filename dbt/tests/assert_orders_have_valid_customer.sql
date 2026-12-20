-- Referential integrity: every order must belong to an existing customer.
-- The test FAILS if this query returns any rows (orphan orders).
select
    o.order_id,
    o.customer_id
from {{ ref('brnz_orders') }} as o
left join {{ ref('brnz_customers') }} as c
    on o.customer_id = c.customer_id
where c.customer_id is null
