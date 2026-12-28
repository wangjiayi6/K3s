#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/common.sh"

require_command kubectl
root="${EVIDENCE_ROOT:-evidence}"
out="${root}/$(timestamp_utc)"
mkdir -p "${out}"

kubectl_command get nodes -o wide > "${out}/nodes.txt"
kubectl_command get nodes -o json > "${out}/nodes.json"
kubectl_command get pods --all-namespaces -o wide > "${out}/pods-wide.txt"
kubectl_command get services --all-namespaces -o wide > "${out}/services.txt"
kubectl_command get endpointslices --all-namespaces -o wide > "${out}/endpoints.txt"
kubectl_command get events --all-namespaces --sort-by=.lastTimestamp > "${out}/events.txt"
kubectl_command cluster-info dump --all-namespaces --output-directory="${out}/cluster-info" >/dev/null 2>&1 || true
kubectl_command version > "${out}/versions.txt" 2>&1 || true

if kubectl_command get pod worker-smoke-client -n lab-system >/dev/null 2>&1; then
  kubectl_command get pods -n lab-system -o wide > "${out}/smoke-pods.txt"
  kubectl_command get svc,endpointslice -n lab-system -o wide > "${out}/smoke-services.txt"
  kubectl_command exec -n lab-system worker-smoke-client -- \
    /bin/sh -c 'for i in 1 2 3 4 5; do wget -qO- http://worker-smoke.lab-system.svc.cluster.local/; done' \
    > "${out}/cross-node-smoke.txt"
fi

cat > "${out}/README.txt" <<EOF
Collected at UTC: $(date -u +%Y-%m-%dT%H:%M:%SZ)
Source host: $(hostname)
This directory is raw evidence. Review and redact internal addresses before submission.
Do not add kubeconfig, node-token, private keys, or other credentials.
EOF

echo "Evidence written to ${out}"
