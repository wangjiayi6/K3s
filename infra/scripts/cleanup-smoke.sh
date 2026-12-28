#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/common.sh"

require_command kubectl
if kubectl_command get namespace lab-system >/dev/null 2>&1; then
  kubectl_command delete namespace lab-system --wait=true --timeout=120s
else
  echo 'namespace lab-system is already absent'
fi
