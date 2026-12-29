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

check_node() {
  local name=$1 selector=$2 matched actual
  matched=$(kubectl_command get nodes -l "$selector" -o name)
  [[ "$matched" == "node/$name" ]] || {
    echo "Expected only $name for $selector, found: $matched" >&2
    exit 1
  }
  actual=$(kubectl_command get node "$name" -o jsonpath='{.status.nodeInfo.kubeletVersion}')
  [[ "$actual" == "${K3S_VERSION:?}" ]] || {
    echo "$name: kubelet $actual, expected $K3S_VERSION" >&2
    exit 1
  }
}
check_node "${SERVER_NAME:?}" lab.example.com/role=server
check_node "$WORKER_1_NAME" "${WORKER_ROLE_LABEL:?},${TOPOLOGY_KEY:?}=${WORKER_1_RACK:?}"
check_node "$WORKER_2_NAME" "$WORKER_ROLE_LABEL,$TOPOLOGY_KEY=${WORKER_2_RACK:?}"

server_count="$(kubectl_command get nodes -l lab.example.com/role=server --no-headers | wc -l | tr -d ' ')"
worker_count="$(kubectl_command get nodes -l lab.example.com/role=worker --no-headers | wc -l | tr -d ' ')"
[[ "${server_count}" -ge 1 ]] || { echo 'no server-labeled node found' >&2; exit 1; }
[[ "${worker_count}" -ge 2 ]] || { echo 'fewer than two worker-labeled nodes found' >&2; exit 1; }

kubectl_command get --raw='/readyz?verbose'
kubectl_command cluster-info
echo "K3s multi-node baseline is ready."
