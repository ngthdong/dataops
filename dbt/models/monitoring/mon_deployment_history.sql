-- Monitoring: deployment history - one row per deployment with its final
-- status, start/end time and duration.
with events as (
    select * from {{ source('pipeline_audit', 'deployment_history') }}
),

per_deployment as (
    select
        deployment_id,
        max(environment) as environment,
        max(git_sha) as git_sha,
        max(git_ref) as git_ref,
        max(triggered_by) as triggered_by,
        min(logged_at) as started_at,
        max(logged_at) as finished_at,
        max(case when status = 'rolled_back' then 1 else 0 end) as was_rolled_back,
        max(case when status = 'success' then 1 else 0 end) as has_success,
        max(case when status = 'failed' then 1 else 0 end) as has_failure
    from events
    group by deployment_id
)

select
    deployment_id,
    environment,
    git_sha,
    git_ref,
    triggered_by,
    started_at,
    finished_at,
    datediff(second, started_at, finished_at) as duration_s,
    case
        when was_rolled_back = 1 then 'rolled_back'
        when has_failure = 1 then 'failed'
        when has_success = 1 then 'success'
        else 'in_progress'
    end as final_status
from per_deployment
