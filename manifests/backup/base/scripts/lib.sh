#!/bin/sh

log() {
  echo "[backup] $(date -u +%Y-%m-%dT%H:%M:%SZ) $*"
}

warn() {
  echo "[backup] $(date -u +%Y-%m-%dT%H:%M:%SZ) WARNING: $*" >&2
}

die() {
  echo "[backup] $(date -u +%Y-%m-%dT%H:%M:%SZ) FATAL: $*" >&2
  exit 1
}

require_env() {
  for v in "$@"; do
    eval "val=\${$v:-}"
    [ -n "$val" ] || die "required env variable ${v} is not set"
  done
}

pod_namespace() {
  if [ -n "${POD_NAMESPACE:-}" ]; then
    printf '%s\n' "$POD_NAMESPACE"
  elif [ -r /var/run/secrets/kubernetes.io/serviceaccount/namespace ]; then
    cat /var/run/secrets/kubernetes.io/serviceaccount/namespace
  else
    printf '%s\n' backup
  fi
}

self_job_name() {
  kubectl -n "$(pod_namespace)" get pod "${HOSTNAME:?}" \
    -o jsonpath='{.metadata.labels.job-name}' 2>/dev/null || true
}

# Prints "namespace/job" for every job matching selector with active pods.
active_jobs() {
  _selector=$1
  _attempts=${KUBECTL_RETRIES:-5}
  _attempt=1
  while [ "$_attempt" -le "$_attempts" ]; do
    if _jobs=$(kubectl get jobs -A -l "$_selector" \
      -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}{"\t"}{.status.active}{"\n"}{end}'); then
      printf '%s\n' "$_jobs" | awk -F '\t' '$2 ~ /^[1-9]/ { print $1 }'
      return 0
    fi
    _attempt=$((_attempt + 1))
    [ "$_attempt" -le "$_attempts" ] && sleep 1
  done
  return 1
}

active_jobs_other() {
  _exclude=${2:-}
  _jobs=$(active_jobs "$1") || return 1
  printf '%s\n' "$_jobs" | while IFS= read -r ref; do
    [ -n "$ref" ] || continue
    [ "$ref" = "$_exclude" ] || printf '%s\n' "$ref"
  done
}

print_job_logs() {
  kubectl -n "$1" logs -l "job-name=$2" --tail=80 2>&1 || true
}

wait_job() {
  _ns=$1
  _name=$2
  _timeout=${3:-900}
  _interval=${WAIT_INTERVAL:-2}
  _elapsed=0
  while [ "$_elapsed" -lt "$_timeout" ]; do
    _status=$(kubectl -n "$_ns" get job "$_name" -o jsonpath='{.status.succeeded} {.status.failed}' 2>/dev/null || true)
    _succeeded=$(printf '%s' "$_status" | awk '{ print $1 + 0 }')
    _failed=$(printf '%s' "$_status" | awk '{ print $2 + 0 }')
    if [ "${_succeeded:-0}" -ge 1 ]; then
      return 0
    fi
    if [ "${_failed:-0}" -ge 1 ]; then
      warn "job ${_ns}/${_name} failed"
      print_job_logs "$_ns" "$_name"
      return 1
    fi
    sleep "$_interval"
    _elapsed=$((_elapsed + _interval))
  done
  warn "job ${_ns}/${_name} timed out after ${_timeout}s"
  print_job_logs "$_ns" "$_name"
  return 1
}

delete_job() {
  kubectl -n "$1" delete job "$2" --ignore-not-found >/dev/null 2>&1 || true
}

wait_pods_gone() {
  _ns=$1
  _selector=$2
  _timeout=${3:-120}
  _interval=${WAIT_INTERVAL:-2}
  _elapsed=0
  while [ "$_elapsed" -lt "$_timeout" ]; do
    _pods=$(kubectl -n "$_ns" get pods -l "$_selector" -o name 2>/dev/null || true)
    [ -z "$_pods" ] && return 0
    sleep "$_interval"
    _elapsed=$((_elapsed + _interval))
  done
  return 1
}

delete_job_wait() {
  _ns=$1
  _name=$2
  delete_job "$_ns" "$_name"
  wait_pods_gone "$_ns" "job-name=$_name" 60 || warn "job ${_ns}/${_name} pods still terminating"
}

clean_dir() {
  _dir=$1
  mkdir -p "$_dir"
  for _entry in "$_dir"/* "$_dir"/.[!.]* "$_dir"/..?*; do
    [ -e "$_entry" ] || continue
    rm -rf -- "$_entry"
  done
}

task_image() {
  if [ -z "${BACKUP_IMAGE:-}" ]; then
    BACKUP_IMAGE=$(kubectl -n "$(pod_namespace)" get pod "${HOSTNAME:?}" \
      -o jsonpath='{.spec.containers[0].image}')
  fi
  require_env BACKUP_IMAGE
  printf '%s\n' "$BACKUP_IMAGE"
}
