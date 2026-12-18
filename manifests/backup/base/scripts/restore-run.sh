#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/lib.sh"

require_env RESTORE_APP RESTORE_NAMESPACE RESTORE_REPO RESTORE_SNAPSHOT
require_env LEGACY_RESTIC_REPOSITORY K8S_RESTIC_REPOSITORY LEGACY_RESTIC_PASSWORD K8S_RESTIC_PASSWORD

STAGING_ROOT=${BACKUP_STAGING_ROOT:-/staging}
POD_NS=$(pod_namespace)
SELF_JOB=$(self_job_name)

backup_conflicts=$(active_jobs "app.kubernetes.io/name=homelab-backup,homelab/backup-lock=backup") \
  || die "cannot query jobs for backup lock"
[ -z "$backup_conflicts" ] || die "backup in progress: ${backup_conflicts}"

restore_conflicts=$(active_jobs_other "app.kubernetes.io/name=homelab-backup,homelab/backup-lock=restore" "${POD_NS}/${SELF_JOB}") \
  || die "cannot query jobs for restore lock"
[ -z "$restore_conflicts" ] || die "another restore in progress: ${restore_conflicts}"

cm_name="${RESTORE_APP}-backup"
cm_json=$(kubectl get configmap -n "$RESTORE_NAMESPACE" "$cm_name" -o json) \
  || die "ConfigMap ${RESTORE_NAMESPACE}/${cm_name} not found"
spec=$(printf '%s' "$cm_json" | jq -c '.data["spec.json"] | fromjson')
app=$(printf '%s' "$spec" | jq -r '.app // empty')
data_dir=$(printf '%s' "$spec" | jq -r '.dataDir // empty')
deployment=$(printf '%s' "$spec" | jq -r '.deployment // empty')
[ "$app" = "$RESTORE_APP" ] || die "ConfigMap app '${app}' does not match RESTORE_APP '${RESTORE_APP}'"
[ -n "$data_dir" ] || die "dataDir missing in ${RESTORE_NAMESPACE}/${cm_name}"
[ -n "$deployment" ] || die "deployment missing in ${RESTORE_NAMESPACE}/${cm_name}"

case "$RESTORE_REPO" in
  legacy)
    RESTIC_REPOSITORY=$LEGACY_RESTIC_REPOSITORY
    RESTIC_PASSWORD=$LEGACY_RESTIC_PASSWORD
    include_path="/backups/current/${data_dir}"
    restored_rel="backups/current/${data_dir}"
    ;;
  k8s)
    RESTIC_REPOSITORY=$K8S_RESTIC_REPOSITORY
    RESTIC_PASSWORD=$K8S_RESTIC_PASSWORD
    include_path="/staging/${data_dir}"
    restored_rel="staging/${data_dir}"
    ;;
  *)
    die "RESTORE_REPO must be 'legacy' or 'k8s'"
    ;;
esac
export RESTIC_REPOSITORY RESTIC_PASSWORD

IMAGE=$(task_image)
clean_dir "$STAGING_ROOT"
mkdir -p "$STAGING_ROOT/restore"

log "restoring app ${RESTORE_APP} snapshot ${RESTORE_SNAPSHOT} from ${RESTORE_REPO} repo"
command restic -r "$RESTIC_REPOSITORY" restore "$RESTORE_SNAPSHOT" \
  --target "$STAGING_ROOT/restore" --include "$include_path"

RESTORE_DATA_DIR="${STAGING_ROOT}/restore/${restored_rel}"
[ -d "$RESTORE_DATA_DIR" ] || die "snapshot did not contain ${include_path}"

kubectl -n "$RESTORE_NAMESPACE" get deployment "$deployment" >/dev/null \
  || die "deployment ${RESTORE_NAMESPACE}/${deployment} not found"

selector=$(kubectl -n "$RESTORE_NAMESPACE" get deployment "$deployment" -o json \
  | jq -r '.spec.selector.matchLabels | to_entries | map("\(.key)=\(.value)") | join(",")')
[ -n "$selector" ] || die "deployment ${RESTORE_NAMESPACE}/${deployment} has no selector"

log "scaling deployment ${RESTORE_NAMESPACE}/${deployment} to 0"
kubectl -n "$RESTORE_NAMESPACE" scale deployment "$deployment" --replicas=0 >/dev/null
if ! wait_pods_gone "$RESTORE_NAMESPACE" "$selector" "${SCALE_DOWN_TIMEOUT:-300}"; then
  warn "timed out waiting for ${deployment} pods to stop, scaling back up"
  kubectl -n "$RESTORE_NAMESPACE" scale deployment "$deployment" --replicas=1 >/dev/null 2>&1 || true
  die "restore aborted before touching data"
fi

job_name="homelab-restored-$(date +%s)"
job_json=$(printf '%s' "$spec" | jq \
  --arg ns "$RESTORE_NAMESPACE" \
  --arg name "$job_name" \
  --arg image "$IMAGE" \
  --arg cm "$cm_name" \
  --arg data_dir "$data_dir" \
  --arg restore_data_dir "$RESTORE_DATA_DIR" '
  {
    apiVersion: "batch/v1",
    kind: "Job",
    metadata: {
      name: $name,
      namespace: $ns,
      labels: {
        "app.kubernetes.io/name": "homelab-backup",
        "app.kubernetes.io/component": "restore-task",
        "homelab/backup-lock": "restore",
        "homelab/backup-app": .app
      }
    },
    spec: {
      backoffLimit: 0,
      ttlSecondsAfterFinished: 3600,
      template: {
        metadata: {
          labels: {
            "app.kubernetes.io/name": "homelab-backup",
            "app.kubernetes.io/component": "restore-task",
            "homelab/backup-lock": "restore",
            "homelab/backup-app": .app
          }
        },
        spec: {
          restartPolicy: "Never",
          automountServiceAccountToken: false,
          securityContext: {
            runAsUser: 0,
            runAsGroup: 0,
            seccompProfile: { type: "RuntimeDefault" }
          },
          containers: [{
            name: "task",
            image: $image,
            imagePullPolicy: "Always",
            command: ["/bin/sh", "/app-config/restore.sh"],
            env: (
              ((.env // []) | map(
                if has("secret") then
                  { name: .name, valueFrom: { secretKeyRef: { name: .secret, key: .key, optional: false } } }
                else
                  { name: .name, value: .value }
                end
              )) + [
                { name: "APP_DATA_DIR", value: $data_dir },
                { name: "RESTORE_DATA_DIR", value: $restore_data_dir }
              ]
            ),
            resources: {
              requests: { cpu: "50m", memory: "64Mi" },
              limits: { cpu: "500m", memory: "512Mi" }
            },
            volumeMounts: ([
              { name: "staging", mountPath: "/staging", readOnly: true },
              { name: "app-config", mountPath: "/app-config", readOnly: true }
            ] + ((.pvcs // []) | to_entries | map({
              name: ("pvc-" + (.key | tostring)),
              mountPath: .value.mountPath,
              readOnly: false
            })))
          }],
          volumes: ([
            { name: "staging", hostPath: { path: "/var/lib/homelab-backup/staging", type: "DirectoryOrCreate" } },
            { name: "app-config", configMap: { name: $cm, defaultMode: 365 } }
          ] + ((.pvcs // []) | to_entries | map({
            name: ("pvc-" + (.key | tostring)),
            persistentVolumeClaim: { claimName: .value.name, readOnly: false }
          })))
        }
      }
    }
  }')

if ! printf '%s' "$job_json" | kubectl create -f - >/dev/null; then
  warn "cannot create restore job, scaling ${deployment} back up"
  kubectl -n "$RESTORE_NAMESPACE" scale deployment "$deployment" --replicas=1 >/dev/null 2>&1 || true
  die "restore aborted before touching data"
fi

if ! wait_job "$RESTORE_NAMESPACE" "$job_name" "${RESTORE_TIMEOUT:-900}"; then
  delete_job_wait "$RESTORE_NAMESPACE" "$job_name"
  die "restore task failed; deployment ${RESTORE_NAMESPACE}/${deployment} left scaled to 0"
fi
delete_job_wait "$RESTORE_NAMESPACE" "$job_name"

log "scaling deployment ${RESTORE_NAMESPACE}/${deployment} back to 1"
kubectl -n "$RESTORE_NAMESPACE" scale deployment "$deployment" --replicas=1 >/dev/null
if ! kubectl -n "$RESTORE_NAMESPACE" rollout status deployment/"$deployment" \
  --timeout="${ROLLOUT_TIMEOUT:-300}s"; then
  warn "restore finished but ${RESTORE_NAMESPACE}/${deployment} is not ready yet"
fi

clean_dir "$STAGING_ROOT"
log "restore complete"
