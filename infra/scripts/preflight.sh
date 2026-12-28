#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/common.sh"

require_command hostname
require_command ip
require_command getent
: "${SERVER_IP:?set SERVER_IP in CLUSTER_ENV}"
: "${K3S_VERSION:?set K3S_VERSION in CLUSTER_ENV}"

role="${ROLE:-unknown}"
echo "host=$(hostname) role=${role} expected_version=${K3S_VERSION}"
echo '--- addresses ---'
ip -brief address || ip address
echo '--- routes ---'
ip route
echo '--- resolver ---'
getent hosts "${SERVER_IP}" || true

if [[ "${role}" == "worker" ]]; then
  require_command curl
  echo "--- API reachability ---"
  # The initial K3s certificate is cluster-generated, so this is only a
  # transport check. Authenticated kubectl checks happen after joining.
  curl --insecure --fail --silent --show-error --connect-timeout 5 \
    "https://${SERVER_IP}:6443/cacerts" >/dev/null && echo "TCP/TLS endpoint reachable"
fi

echo '--- resources ---'
if command -v free >/dev/null 2>&1; then free -h; fi
if command -v nproc >/dev/null 2>&1; then echo "cpu=$(nproc)"; fi
echo 'Preflight checks completed. Record this output with the experiment evidence.'
