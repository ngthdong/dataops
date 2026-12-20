#!/usr/bin/env bash
# =============================================================================
# Manual data rollback: restore an environment from its last backup.
#
#   scripts/rollback.sh <dev|ci|prod> [--yes]
#
# Restores <env>bronze/silver/gold from <env><layer>_backup (taken by
# scripts/deploy.sh before every prod deployment), runs the health check and
# records a "rolled_back" event in <env>audit.deployment_history.
#
# Code rollback (redeploying an older Git version) is done with the GitHub
# workflow "Rollback" (.github/workflows/rollback.yml). See
# docs/DEPLOYMENT_RUNBOOK.md.
# =============================================================================
set -Eeuo pipefail

TARGET="${1:-}"
CONFIRM="${2:-}"
case "$TARGET" in
  dev | ci | prod) ;;
  *)
    echo "usage: $0 <dev|ci|prod> [--yes]" >&2
    exit 2
    ;;
esac

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DBT_DIR="${DBT_DIR:-$REPO_ROOT/dbt}"
export DBT_PROFILES_DIR="${DBT_PROFILES_DIR:-$DBT_DIR}"
export DBT_TRIGGERED_BY="${DBT_TRIGGERED_BY:-manual-rollback}"
ROLLBACK_ID="${ROLLBACK_ID:-rollback-$(date -u +%Y%m%dT%H%M%SZ)}"

if [ "$CONFIRM" != "--yes" ]; then
  read -r -p "Replace the current '$TARGET' bronze/silver/gold objects with the last backup? [y/N] " answer
  [ "$answer" = "y" ] || [ "$answer" = "Y" ] || {
    echo "aborted"
    exit 1
  }
fi

cd "$DBT_DIR"
echo "Restoring $TARGET from backup ..."
dbt run-operation restore_layers --target "$TARGET"

echo "Running post-rollback health check ..."
# Health check of the restored data; the last recorded test run may belong to
# the failed deployment, so only data checks decide the outcome here.
if python3 "$REPO_ROOT/scripts/health_check.py" --target "$TARGET" --skip latest_test_run; then
  status="rolled_back"
else
  status="failed"
fi

dbt run-operation log_deployment --target "$TARGET" \
  --args "{deployment_id: '$ROLLBACK_ID', status: '$status', details: 'manual rollback from backup'}"
echo "Rollback $ROLLBACK_ID finished with status: $status"
[ "$status" = "rolled_back" ]
