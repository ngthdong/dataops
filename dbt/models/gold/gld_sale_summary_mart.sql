-- Gold: sales summary mart - daily revenue, running total and year-over-year
-- growth. Revenue = sum of order line totals (excludes tax and freight).
with sales as (
    select
        order_date,
        sales_order_id,
        line_total
    from {{ ref('slvr_sales_orders') }}
),

-- 1. daily sales totals
daily_sales as (
    select
        order_date,
        sum(line_total) as daily_revenue,
        count(distinct sales_order_id) as daily_orders
    from sales
    group by order_date
),

-- 2. running total (cumulative revenue since the first order date)
with_running_total as (
    select
        order_date,
        daily_revenue,
        daily_orders,
        sum(daily_revenue) over (
            order by order_date
            rows between unbounded preceding and current row
        ) as running_total_revenue
    from daily_sales
)

-- 3. year-over-year: compare with the same calendar date one year earlier.
--    A self-join (instead of LAG) stays correct when some days have no orders.
select
    cur.order_date,
    cur.daily_revenue,
    cur.daily_orders,
    cur.running_total_revenue,
    cast(
        (cur.daily_revenue - prev.daily_revenue) * 100.0
        / nullif(prev.daily_revenue, 0)
        as decimal(10, 2)
    ) as yoy_growth_pct
from with_running_total as cur
left join daily_sales as prev
    on dateadd(year, -1, cur.order_date) = prev.order_date
