-- Monitoring: one row per dbt invocation (run/test/build) with node counts,
-- failures and duration, built from the audit table written by the dbt hooks.
with results as (
    select * from {{ source('pipeline_audit', 'dbt_run_results') }}
)

select
    invocation_id,
    min(run_started_at) as run_started_at,
    max(logged_at) as run_logged_at,
    max(target_name) as target_name,
    max(dbt_command) as dbt_command,
    max(git_sha) as git_sha,
    max(triggered_by) as triggered_by,
    count(*) as nodes_executed,
    sum(case when status in ('success', 'pass') then 1 else 0 end) as nodes_succeeded,
    sum(case when status = 'warn' then 1 else 0 end) as nodes_warned,
    sum(case when status in ('error', 'fail') then 1 else 0 end) as nodes_failed,
    sum(case when status = 'skipped' then 1 else 0 end) as nodes_skipped,
    cast(sum(execution_time_s) as decimal(12, 3)) as total_execution_time_s,
    case
        when sum(case when status in ('error', 'fail') then 1 else 0 end) > 0 then 'failed'
        else 'succeeded'
    end as run_status
from results
group by invocation_id
