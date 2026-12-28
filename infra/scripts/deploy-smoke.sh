#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/common.sh"

require_command kubectl
manifest="${SCRIPT_DIR}/../manifests/worker-smoke.yaml"
[[ -f "${manifest}" ]] || { echo "manifest not found: ${manifest}" >&2; exit 1; }

rendered_manifest="$(mktemp)"
trap 'rm -f "${rendered_manifest}"' EXIT
smoke_image="${SMOKE_IMAGE:-busybox:1.36.1}"
sed "s#busybox:1.36.1#${smoke_image}#g" "${manifest}" > "${rendered_manifest}"

kubectl_command apply -f "${rendered_manifest}"
kubectl_command rollout status daemonset/worker-smoke -n lab-system --timeout=180s
kubectl_command wait --for=condition=Ready pod/worker-smoke-client -n lab-system --timeout=180s

worker_pods="$(kubectl_command get pods -n lab-system -l app=worker-smoke --field-selector=status.phase=Running --no-headers | wc -l | tr -d ' ')"
[[ "${worker_pods}" -ge 2 ]] || {
  echo "expected a smoke Pod on both workers, found ${worker_pods}" >&2
  kubectl_command get pods -n lab-system -o wide
  exit 1
}

echo 'Smoke Pods:'
kubectl_command get pods -n lab-system -l app=worker-smoke -o wide
echo 'Service endpoints:'
kubectl_command get endpointslice -n lab-system -l kubernetes.io/service-name=worker-smoke -o wide
echo 'Cross-node service responses:'
kubectl_command exec -n lab-system worker-smoke-client -- \
  /bin/sh -c 'for i in 1 2 3 4 5; do wget -qO- http://worker-smoke.lab-system.svc.cluster.local/; done'
