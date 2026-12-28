#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/common.sh"

require_command kubectl
: "${WORKER_1_NAME:?set WORKER_1_NAME in CLUSTER_ENV}"
: "${WORKER_2_NAME:?set WORKER_2_NAME in CLUSTER_ENV}"
: "${TOPOLOGY_KEY:?set TOPOLOGY_KEY in CLUSTER_ENV}"
: "${WORKER_1_RACK:?set WORKER_1_RACK in CLUSTER_ENV}"
: "${WORKER_2_RACK:?set WORKER_2_RACK in CLUSTER_ENV}"
WORKER_ROLE_LABEL="${WORKER_ROLE_LABEL:-lab.example.com/role=worker}"

kubectl_command label node "${WORKER_1_NAME}" \
  "${WORKER_ROLE_LABEL}" "${TOPOLOGY_KEY}=${WORKER_1_RACK}" --overwrite
kubectl_command label node "${WORKER_2_NAME}" \
  "${WORKER_ROLE_LABEL}" "${TOPOLOGY_KEY}=${WORKER_2_RACK}" --overwrite
kubectl_command get nodes -l lab.example.com/role=worker \
  -o custom-columns='NAME:.metadata.name,STATUS:.status.conditions[-1].type,ROLE:.metadata.labels.lab\.example\.com/role,RACK:.metadata.labels.topology\.example\.com/rack,INTERNAL-IP:.status.addresses[?(@.type=="InternalIP")].address'
