#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CLUSTER_ENV="${CLUSTER_ENV:-${REPO_ROOT}/infra/config/cluster.env}"

if [[ -f "${CLUSTER_ENV}" ]]; then
  # shellcheck disable=SC1090
  source "${CLUSTER_ENV}"
fi

require_command() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "missing required command: $1" >&2
    exit 1
  }
}

require_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    echo "run this script as root or with sudo" >&2
    exit 1
  fi
}

server_url() {
  : "${SERVER_IP:?set SERVER_IP in CLUSTER_ENV}"
  printf 'https://%s:6443' "${SERVER_IP}"
}

kubectl_command() {
  if [[ -n "${KUBECONFIG:-}" ]]; then
    kubectl --kubeconfig "${KUBECONFIG}" "$@"
  elif [[ -f /etc/rancher/k3s/k3s.yaml ]]; then
    KUBECONFIG=/etc/rancher/k3s/k3s.yaml kubectl "$@"
  else
    kubectl "$@"
  fi
}

timestamp_utc() {
  date -u +%Y%m%dT%H%M%SZ
}

# A local Service response alone does not prove that VXLAN works.
check_cross_node() {
  local source remote_pod response attempt
  source=$(kubectl_command -n lab-system get pod worker-smoke-client -o jsonpath='{.spec.nodeName}') || return 1
  [[ "$source" == "${WORKER_1_NAME:?}" && "$source" != "${WORKER_2_NAME:?}" ]] || {
    echo "Unexpected client node: $source" >&2
    return 1
  }
  remote_pod=$(kubectl_command -n lab-system get pods -l app=worker-smoke \
    --field-selector "spec.nodeName=$WORKER_2_NAME,status.phase=Running" \
    -o jsonpath='{.items[0].metadata.name}') || return 1
  [[ -n "$remote_pod" ]] || return 1
  echo "client=$source target=$remote_pod@$WORKER_2_NAME"
  for ((attempt=1; attempt<=20; attempt++)); do
    if response=$(kubectl_command -n lab-system exec worker-smoke-client -- \
      wget -T 3 -qO- http://worker-smoke.lab-system.svc.cluster.local/); then
      echo "attempt=$attempt $response"
      if [[ "$response" == "pod=$remote_pod node=$WORKER_2_NAME" ]]; then return 0; fi
    fi
    sleep 1
  done
  echo "No verified cross-node Service response" >&2
  return 1
}
