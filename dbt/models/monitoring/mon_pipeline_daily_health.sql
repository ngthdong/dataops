-- Monitoring: daily pipeline health - runs, success rate and test failures
-- per environment. Feeds the Grafana dashboard and the deployment metrics.
with runs as (
    select * from {{ ref('mon_pipeline_runs') }}
)

select
    cast(run_started_at as date) as run_date,
    target_name,
    count(*) as total_runs,
    sum(case when run_status = 'succeeded' then 1 else 0 end) as successful_runs,
    sum(case when run_status = 'failed' then 1 else 0 end) as failed_runs,
    cast(
        100.0 * sum(case when run_status = 'succeeded' then 1 else 0 end) / count(*)
        as decimal(5, 2)
    ) as success_rate_pct,
    sum(nodes_failed) as failed_nodes,
    cast(avg(total_execution_time_s) as decimal(12, 3)) as avg_execution_time_s
from runs
group by
    cast(run_started_at as date),
    target_name
