-- Every customer with orders must have a lifetime value greater than 0.
-- The test FAILS if this query returns any rows.
select
    customer_id,
    lifetime_value
from {{ ref('slvr_customer_metrics') }}
where lifetime_value <= 0
    or lifetime_value is null
