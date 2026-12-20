-- Rollback drill: returns one failing row only when the deployment is run with
-- --vars '{simulate_deployment_failure: true}' (scripts/deploy.sh
-- SIMULATE_FAILURE=true). Always passes otherwise.
select 'simulated deployment failure' as reason
where 1 = {{ 1 if var('simulate_deployment_failure', false) else 0 }}
