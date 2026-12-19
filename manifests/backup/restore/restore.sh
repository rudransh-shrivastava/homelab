#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../../.." && pwd)
TEMPLATE="$ROOT/manifests/backup/restore/restore-job.yaml"

: "${RESTORE_APP:?RESTORE_APP is required}"
: "${RESTORE_NAMESPACE:?RESTORE_NAMESPACE is required}"
RESTORE_REPO=${RESTORE_REPO:-legacy}
RESTORE_SNAPSHOT=${RESTORE_SNAPSHOT:-latest}

die() {
  echo "restore: $*" >&2
  exit 1
}

command -v kubectl >/dev/null 2>&1 || die "kubectl is required"
[ -f "$TEMPLATE" ] || die "missing template ${TEMPLATE}"

kubectl get namespace backup >/dev/null 2>&1 || die "namespace backup does not exist"
kubectl get namespace "$RESTORE_NAMESPACE" >/dev/null 2>&1 \
  || die "namespace ${RESTORE_NAMESPACE} does not exist"
kubectl -n backup get configmap backup-scripts >/dev/null 2>&1 \
  || die "ConfigMap backup/backup-scripts does not exist"
kubectl -n backup get secret backup-secrets >/dev/null 2>&1 \
  || die "Secret backup/backup-secrets does not exist"

cm_name="${RESTORE_APP}-backup"
kubectl -n "$RESTORE_NAMESPACE" get configmap "$cm_name" >/dev/null 2>&1 \
  || die "ConfigMap ${RESTORE_NAMESPACE}/${cm_name} does not exist"
cm_label=$(kubectl -n "$RESTORE_NAMESPACE" get configmap "$cm_name" \
  -o go-template='{{index .metadata.labels "homelab/backup"}}' 2>/dev/null || true)
[ "$cm_label" = "true" ] \
  || die "ConfigMap ${RESTORE_NAMESPACE}/${cm_name} is missing the homelab/backup=true label"

active_restores=$(kubectl get jobs -A \
  -l app.kubernetes.io/name=homelab-backup,homelab/backup-lock=restore \
  -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}{"\t"}{.status.active}{"\n"}{end}' \
  | awk -F '\t' '$2 ~ /^[1-9]/ { print $1 }')
[ -z "$active_restores" ] || die "restore already running: ${active_restores}"

active_backups=$(kubectl get jobs -A \
  -l app.kubernetes.io/name=homelab-backup,homelab/backup-lock=backup \
  -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}{"\t"}{.status.active}{"\n"}{end}' \
  | awk -F '\t' '$2 ~ /^[1-9]/ { print $1 }')
[ -z "$active_backups" ] || die "backup in progress: ${active_backups}"

if [ -f "$SCRIPT_DIR/checks/${RESTORE_APP}.sh" ]; then
  . "$SCRIPT_DIR/checks/${RESTORE_APP}.sh"
fi

if [ "${YES:-0}" != "1" ]; then
  printf 'Restore %s (namespace %s) from %s repo, snapshot %s.\n' \
    "$RESTORE_APP" "$RESTORE_NAMESPACE" "$RESTORE_REPO" "$RESTORE_SNAPSHOT"
  printf 'The deployment will be scaled to 0, data restored, and scaled back up. Continue? [y/N] '
  read -r answer || answer=""
  case "$answer" in
    y | Y) ;;
    *) die "aborted" ;;
  esac
fi

manifest=$(sed \
  -e "s|__RESTORE_APP__|${RESTORE_APP}|g" \
  -e "s|__RESTORE_NAMESPACE__|${RESTORE_NAMESPACE}|g" \
  -e "s|__RESTORE_REPO__|${RESTORE_REPO}|g" \
  -e "s|__RESTORE_SNAPSHOT__|${RESTORE_SNAPSHOT}|g" \
  "$TEMPLATE")

job_ref=$(printf '%s\n' "$manifest" | kubectl -n backup create -f - -o name) \
  || die "failed to create restore job"
job_name=${job_ref#*/}
[ -n "$job_name" ] || die "restore job name is empty"

echo "restore: created backup/${job_name}"

log_pid=""
cleanup_logs() {
  if [ -n "$log_pid" ]; then
    kill "$log_pid" 2>/dev/null || true
    wait "$log_pid" 2>/dev/null || true
    log_pid=""
  fi
}
trap cleanup_logs EXIT INT TERM HUP

kubectl -n backup logs -f -l "job-name=${job_name}" \
  --pod-running-timeout=5m --tail=-1 &
log_pid=$!

timeout=${RESTORE_WAIT_TIMEOUT:-1800}
elapsed=0
result=timeout
while [ "$elapsed" -lt "$timeout" ]; do
  status=$(kubectl -n backup get job "$job_name" -o jsonpath='{.status.succeeded} {.status.failed}' 2>/dev/null || true)
  succeeded=$(printf '%s' "$status" | awk '{ print $1 + 0 }')
  failed=$(printf '%s' "$status" | awk '{ print $2 + 0 }')
  if [ "${succeeded:-0}" -ge 1 ]; then
    result=ok
    break
  fi
  if [ "${failed:-0}" -ge 1 ]; then
    result=fail
    break
  fi
  sleep 2
  elapsed=$((elapsed + 2))
done

if [ "$result" = "timeout" ]; then
  cleanup_logs
else
  wait "$log_pid" 2>/dev/null || true
  log_pid=""
fi

[ "$result" = "ok" ] || die "restore job backup/${job_name} finished with ${result}"
echo "restore: complete (job backup/${job_name})"
