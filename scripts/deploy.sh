#!/usr/bin/env bash
# =============================================================================
# Deploy the dbt project to an environment, with automatic rollback.
#
#   scripts/deploy.sh <dev|ci|prod>
#
# Steps
#   1. pre-deployment validation : connection, dbt deps, parse, compile
#   2. record "started"          : <env>audit.deployment_history
#   3. backup                    : copy bronze/silver/gold (prod by default)
#   4. dbt run                   : build all models (+ monitoring views)
#   5. dbt test                  : all schema, custom and singular tests
#   6. health check              : scripts/health_check.py
#   7. docs                      : dbt docs generate
#   8. record "success"
# If 4, 5 or 6 fails and a backup exists, the environment is restored from the
# backup, the deployment is recorded as "rolled_back" and the script exits 1.
#
# Environment variables
#   DBT_SQLSERVER_* / DBT_PROD_SQLSERVER_*  connection (see .env.example)
#   DEPLOYMENT_ID      unique id           (default: local-<utc timestamp>)
#   GIT_SHA, GIT_REF   version deployed    (default: from git, or "local")
#   BACKUP             auto|true|false     (auto = true for prod only)
#   FULL_REFRESH       true to rebuild tables from scratch
#   SIMULATE_FAILURE   true to inject a failing test (rollback drill)
#   SKIP_DOCS          true to skip docs generation
#   ARTIFACT_DIR       where logs/results go (default: deploy_artifacts/<id>)
#   SLACK_WEBHOOK_URL  optional Slack notification
#
# Local usage (inside the dbt container):
#   docker compose exec dbt bash /usr/app/scripts/deploy.sh dev
# =============================================================================
set -Eeuo pipefail

TARGET="${1:-${DBT_TARGET:-dev}}"
case "$TARGET" in
  dev | ci | prod) ;;
  *)
    echo "usage: $0 <dev|ci|prod>" >&2
    exit 2
    ;;
esac

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DBT_DIR="${DBT_DIR:-$REPO_ROOT/dbt}"
export DBT_PROFILES_DIR="${DBT_PROFILES_DIR:-$DBT_DIR}"

DEPLOYMENT_ID="${DEPLOYMENT_ID:-local-$(date -u +%Y%m%dT%H%M%SZ)}"
GIT_SHA="${GIT_SHA:-$(git -C "$REPO_ROOT" rev-parse --short HEAD 2>/dev/null || echo local)}"
GIT_REF="${GIT_REF:-$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo local)}"
export GIT_SHA
export DBT_TRIGGERED_BY="${DBT_TRIGGERED_BY:-deploy-script}"

BACKUP="${BACKUP:-auto}"
if [ "$BACKUP" = "auto" ]; then
  if [ "$TARGET" = "prod" ]; then BACKUP=true; else BACKUP=false; fi
fi
FULL_REFRESH="${FULL_REFRESH:-false}"
SIMULATE_FAILURE="${SIMULATE_FAILURE:-false}"
SKIP_DOCS="${SKIP_DOCS:-false}"
ARTIFACT_DIR="${ARTIFACT_DIR:-$REPO_ROOT/deploy_artifacts/$DEPLOYMENT_ID}"
mkdir -p "$ARTIFACT_DIR"
SUMMARY="$ARTIFACT_DIR/summary.md"
DEPLOY_LOG="$ARTIFACT_DIR/deploy.log"
: >"$DEPLOY_LOG"

BACKUP_TAKEN=false
STARTED_AT=$(date -u +%s)

# ---------------------------------------------------------------- helpers ----
log() { printf '%s [deploy:%s] %s\n' "$(date -u +%H:%M:%S)" "$TARGET" "$*" | tee -a "$DEPLOY_LOG"; }

group() { if [ -n "${GITHUB_ACTIONS:-}" ]; then echo "::group::$*"; else log "=== $* ==="; fi; }
endgroup() { if [ -n "${GITHUB_ACTIONS:-}" ]; then echo "::endgroup::"; fi; }

dbt_in_project() {
  (cd "$DBT_DIR" && dbt "$@" --target "$TARGET") 2>&1 | tee -a "$DEPLOY_LOG"
  return "${PIPESTATUS[0]}"
}

record() { # record <status> <details>
  local args="{deployment_id: '$DEPLOYMENT_ID', status: '$1', git_ref: '$GIT_REF', details: '$2'}"
  if ! dbt_in_project run-operation log_deployment --args "$args" >/dev/null; then
    log "WARNING: could not record deployment status '$1' in the audit table"
  fi
}

save_results() { # keep dbt artefacts of a step
  local step="$1"
  for file in run_results.json manifest.json; do
    if [ -f "$DBT_DIR/target/$file" ]; then cp "$DBT_DIR/target/$file" "$ARTIFACT_DIR/${step}_$file"; fi
  done
}

notify() { # notify <status> <message>
  local text="[$TARGET] Deployment $DEPLOYMENT_ID ($GIT_SHA): $1 - $2"
  log "$text"
  if [ -n "${SLACK_WEBHOOK_URL:-}" ]; then
    local payload
    payload=$(python3 -c 'import json,sys; print(json.dumps({"text": sys.argv[1]}))' "$text")
    curl -fsS -m 10 -X POST -H 'Content-Type: application/json' -d "$payload" "$SLACK_WEBHOOK_URL" >/dev/null ||
      log "WARNING: Slack notification failed"
  fi
}

write_summary() { # write_summary <status> <message>
  local duration=$(($(date -u +%s) - STARTED_AT))
  {
    echo "## Deployment \`$DEPLOYMENT_ID\` → \`$TARGET\`: $1"
    echo
    echo "| Item | Value |"
    echo "|---|---|"
    echo "| Commit | \`$GIT_SHA\` ($GIT_REF) |"
    echo "| Result | $2 |"
    echo "| Backup taken | $BACKUP_TAKEN |"
    echo "| Duration | ${duration}s |"
    echo
    if [ -f "$ARTIFACT_DIR/health.md" ]; then cat "$ARTIFACT_DIR/health.md"; fi
  } >"$SUMMARY"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then cat "$SUMMARY" >>"$GITHUB_STEP_SUMMARY"; fi
}

fail() { # fail <step> - roll back if possible, record and exit
  local step="$1"
  log "Step '$step' FAILED"
  if [ "$BACKUP_TAKEN" = true ]; then
    group "Rollback: restoring $TARGET from backup"
    if dbt_in_project run-operation restore_layers; then
      endgroup
      record rolled_back "step $step failed; restored from backup"
      notify "ROLLED BACK" "step '$step' failed, previous version restored"
      write_summary "⏪ rolled back" "step \`$step\` failed - previous data restored from backup"
    else
      endgroup
      record failed "step $step failed and the rollback failed"
      notify "FAILED" "step '$step' failed and the ROLLBACK FAILED - manual action required"
      write_summary "🔥 failed (rollback failed)" "step \`$step\` failed and restore_layers failed - see runbook"
    fi
  else
    record failed "step $step failed (no backup)"
    notify "FAILED" "step '$step' failed (no backup for this environment)"
    write_summary "❌ failed" "step \`$step\` failed - no backup taken for this environment"
  fi
  exit 1
}

# ------------------------------------------------------------- pipeline ------
log "Deploying $GIT_SHA ($GIT_REF) to '$TARGET' as $DEPLOYMENT_ID (backup=$BACKUP)"

group "1. Pre-deployment validation"
dbt_in_project debug --connection || fail connection_check
(cd "$DBT_DIR" && dbt deps) 2>&1 | tee -a "$DEPLOY_LOG" || fail dependencies
dbt_in_project parse || fail pre_validation
dbt_in_project compile --quiet || fail pre_validation
endgroup

record started "deployment started"

if [ "$BACKUP" = true ]; then
  group "2. Backup current $TARGET state"
  dbt_in_project run-operation backup_layers || fail backup
  BACKUP_TAKEN=true
  endgroup
fi

group "3. dbt run"
run_args=(run)
if [ "$FULL_REFRESH" = true ]; then run_args+=(--full-refresh); fi
dbt_in_project "${run_args[@]}" || {
  save_results run
  fail run
}
save_results run
endgroup

group "4. dbt test"
test_args=(test)
if [ "$SIMULATE_FAILURE" = true ]; then
  log "SIMULATE_FAILURE=true: injecting a failing test to exercise the rollback path"
  test_args+=(--vars '{simulate_deployment_failure: true}')
fi
dbt_in_project "${test_args[@]}" || {
  save_results test
  fail test
}
save_results test
endgroup

group "5. Post-deployment health check"
if ! python3 "$REPO_ROOT/scripts/health_check.py" --target "$TARGET" \
  --manifest "$DBT_DIR/target/manifest.json" \
  --json "$ARTIFACT_DIR/health.json" --markdown "$ARTIFACT_DIR/health.md" 2>&1 | tee -a "$DEPLOY_LOG"; then
  fail health_check
fi
endgroup

if [ "$SKIP_DOCS" != true ]; then
  group "6. Generate documentation"
  dbt_in_project docs generate || log "WARNING: docs generation failed (deployment kept)"
  endgroup
fi

record success "deployed and healthy"
notify "SUCCESS" "deployed and healthy"
write_summary "✅ success" "all models built, all tests passed, health check green"
log "Deployment $DEPLOYMENT_ID finished successfully. Artefacts: $ARTIFACT_DIR"
