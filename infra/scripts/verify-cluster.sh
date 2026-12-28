#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/common.sh"

require_command kubectl
: "${WORKER_1_NAME:?set WORKER_1_NAME in CLUSTER_ENV}"
: "${WORKER_2_NAME:?set WORKER_2_NAME in CLUSTER_ENV}"

kubectl_command wait --for=condition=Ready node --all --timeout=180s
kubectl_command get nodes -o wide
kubectl_command get nodes --show-labels

for node in "${WORKER_1_NAME}" "${WORKER_2_NAME}"; do
  kubectl_command get node "${node}" \
    -o jsonpath="{.metadata.labels['lab.example.com/role']}{' '}{.metadata.labels['topology.example.com/rack']}{'\\n'}" \
    | grep -Eq '^worker rack-[^[:space:]]+$' || {
      echo "worker ${node} is missing the required role or topology label" >&2
      exit 1
    }
done

server_count="$(kubectl_command get nodes -l lab.example.com/role=server --no-headers | wc -l | tr -d ' ')"
worker_count="$(kubectl_command get nodes -l lab.example.com/role=worker --no-headers | wc -l | tr -d ' ')"
[[ "${server_count}" -ge 1 ]] || { echo 'no server-labeled node found' >&2; exit 1; }
[[ "${worker_count}" -ge 2 ]] || { echo 'fewer than two worker-labeled nodes found' >&2; exit 1; }

kubectl_command get --raw='/readyz?verbose'
kubectl_command cluster-info
echo "K3s multi-node baseline is ready."
