#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "$SCRIPT_DIR/lib.sh"

require_env RESTIC_REPOSITORY RESTIC_PASSWORD RESTIC_HOST
STAGING_ROOT=${BACKUP_STAGING_ROOT:-/staging}
STAGING_TIMEOUT=${STAGING_TIMEOUT:-900}
TAB=$(printf '\t')

conflicts=$(active_jobs "app.kubernetes.io/name=homelab-backup,homelab/backup-lock=restore") \
  || die "cannot query jobs for restore lock"
[ -z "$conflicts" ] || die "restore in progress: ${conflicts}"

IMAGE=$(task_image)
clean_dir "$STAGING_ROOT"

list_file=$(mktemp)
kubectl get configmaps -A -l homelab/backup=true -o json \
  | jq -r '.items[] | "\(.metadata.namespace)\t\(.metadata.name)"' > "$list_file"
[ -s "$list_file" ] || die "no ConfigMaps with label homelab/backup=true found"

restic_cmd() {
  command restic -r "$RESTIC_REPOSITORY" "$@"
}

succeeded=0
failed=""
idx=0
run_id=$(date +%s)

while IFS="$TAB" read -r ns cm_name; do
  [ -n "$ns" ] || continue
  idx=$((idx + 1))
  job_name="homelab-stage-${run_id}-${idx}"
  log "${ns}/${cm_name}: staging"

  cm_json=$(kubectl get configmap -n "$ns" "$cm_name" -o json 2>/dev/null) || {
    warn "${ns}/${cm_name}: cannot read ConfigMap"
    failed="${failed} ${ns}/${cm_name}"
    continue
  }
  spec=$(printf '%s' "$cm_json" | jq -c '.data["spec.json"] | fromjson' 2>/dev/null) || {
    warn "${ns}/${cm_name}: invalid spec.json"
    failed="${failed} ${ns}/${cm_name}"
    continue
  }
  app=$(printf '%s' "$spec" | jq -r '.app // empty')
  data_dir=$(printf '%s' "$spec" | jq -r '.dataDir // empty')
  if [ -z "$app" ] || [ -z "$data_dir" ]; then
    warn "${ns}/${cm_name}: app and dataDir are required"
    failed="${failed} ${ns}/${cm_name}"
    continue
  fi
  case "$data_dir" in
    */* | . | ..)
      warn "${ns}/${cm_name}: invalid dataDir '${data_dir}'"
      failed="${failed} ${ns}/${cm_name}"
      continue
      ;;
  esac
  if ! printf '%s' "$spec" | jq -e '
    (.pvcs | type == "array") and
    (.pvcs | all((.name // "") != "" and (.mountPath // "") != "")) and
    ((.env // []) | type == "array")
  ' >/dev/null; then
    warn "${ns}/${cm_name}: invalid pvcs/env in spec"
    failed="${failed} ${ns}/${cm_name}"
    continue
  fi

  job_json=$(printf '%s' "$spec" | jq \
    --arg ns "$ns" \
    --arg name "$job_name" \
    --arg image "$IMAGE" \
    --arg cm "$cm_name" \
    --arg data_dir "$data_dir" '
    {
      apiVersion: "batch/v1",
      kind: "Job",
      metadata: {
        name: $name,
        namespace: $ns,
        labels: {
          "app.kubernetes.io/name": "homelab-backup",
          "app.kubernetes.io/component": "backup-task",
          "homelab/backup-lock": "backup",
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
              "app.kubernetes.io/component": "backup-task",
              "homelab/backup-lock": "backup",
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
              command: ["/bin/sh", "/app-config/backup.sh"],
              env: (
                ((.env // []) | map(
                  if has("secret") then
                    { name: .name, valueFrom: { secretKeyRef: { name: .secret, key: .key, optional: false } } }
                  else
                    { name: .name, value: .value }
                  end
                )) + [{ name: "APP_DATA_DIR", value: $data_dir }]
              ),
              resources: {
                requests: { cpu: "50m", memory: "64Mi" },
                limits: { cpu: "500m", memory: "512Mi" }
              },
              volumeMounts: ([
                { name: "staging", mountPath: "/staging", readOnly: false },
                { name: "app-config", mountPath: "/app-config", readOnly: true }
              ] + ((.pvcs // []) | to_entries | map({
                name: ("pvc-" + (.key | tostring)),
                mountPath: .value.mountPath,
                readOnly: (if (.value | has("readOnly")) then .value.readOnly else true end)
              })))
            }],
            volumes: ([
              { name: "staging", hostPath: { path: "/var/lib/homelab-backup/staging", type: "DirectoryOrCreate" } },
              { name: "app-config", configMap: { name: $cm, defaultMode: 365 } }
            ] + ((.pvcs // []) | to_entries | map({
              name: ("pvc-" + (.key | tostring)),
              persistentVolumeClaim: {
                claimName: .value.name,
                readOnly: (if (.value | has("readOnly")) then .value.readOnly else true end)
              }
            })))
          }
        }
      }
    }')

  if ! printf '%s' "$job_json" | kubectl create -f - >/dev/null; then
    warn "${ns}/${app}: cannot create staging job"
    failed="${failed} ${ns}/${app}"
    continue
  fi

  if wait_job "$ns" "$job_name" "$STAGING_TIMEOUT"; then
    log "${ns}/${app}: staged"
    succeeded=$((succeeded + 1))
  else
    warn "${ns}/${app}: staging failed"
    failed="${failed} ${ns}/${app}"
  fi
  delete_job "$ns" "$job_name"
done < "$list_file"
rm -f "$list_file"

[ "$succeeded" -gt 0 ] || die "no apps staged; failed:${failed}"

if ! restic_cmd cat config >/dev/null 2>&1; then
  log "initializing restic repository ${RESTIC_REPOSITORY}"
  restic_cmd init
fi

log "snapshotting ${STAGING_ROOT}"
restic_cmd backup "$STAGING_ROOT" --host "$RESTIC_HOST" --tag auto

forget_args=""
for kv in \
  "daily:${RESTIC_KEEP_DAILY:-30}" \
  "weekly:${RESTIC_KEEP_WEEKLY:-8}" \
  "monthly:${RESTIC_KEEP_MONTHLY:-6}"; do
  n="${kv#*:}"
  if [ "$n" -gt 0 ] 2>/dev/null; then
    forget_args="${forget_args} --keep-${kv%%:*} ${n}"
  fi
done
log "forgetting expired snapshots${forget_args}"
restic_cmd forget --host "$RESTIC_HOST" $forget_args

if [ "$(date +%u)" = "7" ]; then
  log "weekly prune"
  restic_cmd prune
  log "weekly repository check"
  restic_cmd check
fi

clean_dir "$STAGING_ROOT"

if [ -n "$failed" ]; then
  warn "run completed with failed apps:${failed}"
  exit 1
fi

log "completed"
