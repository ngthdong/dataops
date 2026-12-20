-- Business rule: the running revenue total can never go down, because daily
-- revenue is never negative.
with ordered as (
    select
        order_date,
        running_total_revenue,
        lag(running_total_revenue) over (order by order_date) as previous_running_total
    from {{ ref('gld_sale_summary_mart') }}
)

select *
from ordered
where running_total_revenue < previous_running_total
