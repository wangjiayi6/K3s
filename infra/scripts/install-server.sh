#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/common.sh"

require_root
require_command curl
require_command hostnamectl
: "${K3S_VERSION:?set K3S_VERSION in CLUSTER_ENV}"
: "${SERVER_NAME:?set SERVER_NAME in CLUSTER_ENV}"

hostnamectl set-hostname "${SERVER_NAME}"
mkdir -p /etc/rancher/k3s

if [[ -n "${FLANNEL_IFACE:-}" ]]; then
  cat > /etc/rancher/k3s/config.yaml <<EOF
write-kubeconfig-mode: "0640"
node-name: "${SERVER_NAME}"
node-label:
  - "lab.example.com/role=server"
secrets-encryption: true
flannel-iface: "${FLANNEL_IFACE}"
EOF
else
  cat > /etc/rancher/k3s/config.yaml <<EOF
write-kubeconfig-mode: "0640"
node-name: "${SERVER_NAME}"
node-label:
  - "lab.example.com/role=server"
secrets-encryption: true
EOF
fi
chmod 0600 /etc/rancher/k3s/config.yaml

echo "Installing K3s ${K3S_VERSION} on ${SERVER_NAME}."
curl --fail --show-error --silent --location https://get.k3s.io \
  | INSTALL_K3S_VERSION="${K3S_VERSION}" sh -s - server

systemctl enable --now k3s
kubectl_command version --short 2>/dev/null || kubectl_command version
kubectl_command get nodes -o wide
