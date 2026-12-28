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
