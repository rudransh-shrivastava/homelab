#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -f "${ROOT_DIR}/.env" ]]; then
    set -a
    # shellcheck disable=SC1091
    . "${ROOT_DIR}/.env"
    set +a
fi

GRAFANA_URL="${GRAFANA_URL:-https://${GRAFANA_PUBLIC_HOST:-}}"
GRAFANA_URL="${GRAFANA_URL%/}"
GRAFANA_USER="${GRAFANA_ADMIN_USER:-admin}"
DASHBOARD_DIR="${GRAFANA_DASHBOARD_DIR:-${ROOT_DIR}/config/grafana/dashboards}"

: "${GRAFANA_ADMIN_PASSWORD:?Set GRAFANA_ADMIN_PASSWORD in .env or the environment}"

if [[ -z "${GRAFANA_URL}" || "${GRAFANA_URL}" == "https://" ]]; then
    echo "Set GRAFANA_PUBLIC_HOST in .env or provide GRAFANA_URL." >&2
    exit 1
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR:-}"' EXIT

GRAFANA_URL_HOST="$(python3 -c 'import sys,urllib.parse; u=urllib.parse.urlparse(sys.argv[1]); print(u.hostname or "")' "${GRAFANA_URL}")"
GRAFANA_PORT="$(python3 -c 'import sys,urllib.parse; u=urllib.parse.urlparse(sys.argv[1]); print(u.port or (443 if u.scheme == "https" else 80))' "${GRAFANA_URL}")"

CURL=(curl -sS --fail-with-body --max-time 30 -k)
if [[ "${GRAFANA_RESOLVE:-1}" == "1" ]]; then
    CURL+=(--resolve "${GRAFANA_URL_HOST}:${GRAFANA_PORT}:${GRAFANA_RESOLVE_IP:-${TAILSCALE_IP:-127.0.0.1}}")
fi

usage() {
    echo "Usage: $0 {export|import}" >&2
    echo "  export  Export all Grafana dashboards to ${DASHBOARD_DIR}" >&2
    echo "  import  Import all JSON dashboards from ${DASHBOARD_DIR} into Grafana" >&2
}

export_dashboards() {
    mkdir -p "${DASHBOARD_DIR}"
    local search_json="${WORK_DIR}/search.json"
    "${CURL[@]}" -u "${GRAFANA_USER}:${GRAFANA_ADMIN_PASSWORD}" \
        "${GRAFANA_URL}/api/search?type=dash-db&limit=5000" > "${search_json}"

    python3 - "${search_json}" "${DASHBOARD_DIR}" > "${WORK_DIR}/dashboards.tsv" <<'PY'
import glob
import json
import os
import sys

existing = {}
for path in glob.glob(os.path.join(sys.argv[2], "*.json")):
    try:
        obj = json.load(open(path))
        dashboard = obj.get("dashboard", obj)
        uid = dashboard.get("uid")
        if uid:
            existing[uid] = os.path.basename(path)
    except (OSError, ValueError):
        continue

for dashboard in json.load(open(sys.argv[1])):
    if dashboard.get("type") != "dash-db":
        continue
    uid = dashboard.get("uid") or ""
    slug = dashboard.get("slug") or dashboard.get("uri", "").rsplit("/", 1)[-1]
    if uid:
        print(f"{uid}\t{slug or uid}\t{existing.get(uid, '')}")
PY

    if [[ ! -s "${WORK_DIR}/dashboards.tsv" ]]; then
        echo "No dashboards found in Grafana." >&2
        exit 1
    fi

    local uid slug existing_name safe_slug title target
    while IFS=$'\t' read -r uid slug existing_name; do
        if [[ -n "${existing_name}" ]]; then
            target="${DASHBOARD_DIR}/${existing_name}"
        else
            safe_slug="$(printf '%s' "${slug:-${uid}}" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9._-]+/-/g; s/^-+//; s/-+$//')"
            [[ -n "${safe_slug}" ]] || safe_slug="${uid}"
            target="${DASHBOARD_DIR}/${safe_slug}.json"
        fi

        "${CURL[@]}" -u "${GRAFANA_USER}:${GRAFANA_ADMIN_PASSWORD}" \
            "${GRAFANA_URL}/api/dashboards/uid/${uid}" > "${WORK_DIR}/dashboard.json"

        title="$(python3 - "${WORK_DIR}/dashboard.json" "${target}" <<'PY'
import json
import sys

obj = json.load(open(sys.argv[1]))
dashboard = obj.get("dashboard", obj)
dashboard["id"] = None
with open(sys.argv[2], "w") as handle:
    json.dump(dashboard, handle, indent=2, ensure_ascii=False)
    handle.write("\n")
print(dashboard.get("title", "Untitled"))
PY
)"

        echo "exported  ${title}  ->  ${target#"${ROOT_DIR}/"}"
    done < "${WORK_DIR}/dashboards.tsv"
}

import_dashboards() {
    shopt -s nullglob
    local files=("${DASHBOARD_DIR}"/*.json)
    if (( ${#files[@]} == 0 )); then
        echo "No dashboard JSON files found in ${DASHBOARD_DIR}" >&2
        exit 1
    fi

    local file
    for file in "${files[@]}"; do
        python3 - "${file}" "${WORK_DIR}/payload.json" <<'PY'
import json
import sys

obj = json.load(open(sys.argv[1]))
dashboard = obj.get("dashboard", obj)
dashboard["id"] = None
payload = {"dashboard": dashboard, "overwrite": True, "folderUid": ""}
json.dump(payload, open(sys.argv[2], "w"), ensure_ascii=False)
PY

        if ! "${CURL[@]}" -u "${GRAFANA_USER}:${GRAFANA_ADMIN_PASSWORD}" \
            -H 'Content-Type: application/json' \
            --data-binary @"${WORK_DIR}/payload.json" \
            "${GRAFANA_URL}/api/dashboards/db" > "${WORK_DIR}/response.json"; then
            echo "import FAILED: ${file#"${ROOT_DIR}/"}" >&2
            cat "${WORK_DIR}/response.json" >&2
            exit 1
        fi

        python3 - "${WORK_DIR}/response.json" "${file}" <<'PY'
import json
import sys

response = json.load(open(sys.argv[1]))
print(f"imported  {response.get('slug', '?')}  ->  {sys.argv[2].split('/')[-1]}  (version {response.get('version', '?')})")
PY
    done
}

case "${1:-}" in
    export) export_dashboards ;;
    import) import_dashboards ;;
    *) usage; exit 1 ;;
esac
