-- No order can be dated after today.
-- The test FAILS if this query returns any rows.
select
    order_id,
    order_date
from {{ ref('brnz_orders') }}
where order_date > getdate()
