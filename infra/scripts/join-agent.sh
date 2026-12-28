#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/common.sh"

require_root
require_command curl
require_command hostnamectl
: "${K3S_VERSION:?set K3S_VERSION in CLUSTER_ENV}"
: "${NODE_NAME:?set NODE_NAME to a unique worker name}"
: "${K3S_TOKEN:?set K3S_TOKEN through a protected environment or file}"
WORKER_ROLE_LABEL="${WORKER_ROLE_LABEL:-lab.example.com/role=worker}"

hostnamectl set-hostname "${NODE_NAME}"
: "${SERVER_IP:?set SERVER_IP in CLUSTER_ENV}"
SERVER_URL="$(server_url)"

if [[ -n "${FLANNEL_IFACE:-}" ]]; then
  INSTALL_K3S_EXEC=(agent --server "${SERVER_URL}" --node-name "${NODE_NAME}" --node-label "${WORKER_ROLE_LABEL}" --flannel-iface "${FLANNEL_IFACE}")
else
  INSTALL_K3S_EXEC=(agent --server "${SERVER_URL}" --node-name "${NODE_NAME}" --node-label "${WORKER_ROLE_LABEL}")
fi

echo "Joining ${NODE_NAME} to ${SERVER_URL}."
curl --fail --show-error --silent --location https://get.k3s.io \
  | INSTALL_K3S_VERSION="${K3S_VERSION}" K3S_URL="${SERVER_URL}" K3S_TOKEN="${K3S_TOKEN}" \
    sh -s - "${INSTALL_K3S_EXEC[@]}"

systemctl enable --now k3s-agent
echo "Agent ${NODE_NAME} started. Run verify-cluster.sh on the server."
