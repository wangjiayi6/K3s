#!/usr/bin/env bash
# Run only on A's already installed exp3 server, before either worker joins.
set -euo pipefail
umask 077
[[ $EUID -eq 0 ]] || { echo 'Requires root'; exit 1; }
cd /etc/rancher/k3s
grep -Eq '^node-name:[[:space:]]*("server-1"|server-1)[[:space:]]*$' config.yaml
test -s config.yaml.d/30-exp3-tas.yaml
addr=$(tailscale ip -4)
[[ $addr =~ ^100\.[0-9]+\.[0-9]+\.[0-9]+$ ]]
ip -4 addr show tailscale0 | grep -Fq "inet $addr/"
file=config.yaml.d/20-exp3-net.yaml
new=$(mktemp)
trap 'rm -f -- "$new"' EXIT
printf 'node-ip: "%s"\nadvertise-address: "%s"\nflannel-iface: tailscale0\ntls-san:\n  - "%s"\n' "$addr" "$addr" "$addr" >"$new"
k() { k3s kubectl --kubeconfig /etc/rancher/k3s/k3s.yaml --request-timeout=8s "$@"; }
if [[ -e $file ]]; then
  cmp -s "$new" "$file" || { echo 'Network config differs. Check existing file before proceeding.'; exit 1; }
else
  [[ "$(k get nodes -o name)" == node/server-1 ]] || { echo "Expected server-1 only"; exit 1; }
  install -m 600 "$new" "$file"
  if ! systemctl restart k3s; then
    mv "$file" "$file.failed-$(date +%s)"
    systemctl restart k3s
    exit 1
  fi
fi
for attempt in {1..30}; do
  internal=$(k get node server-1 -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}' || true)
  if [[ $internal == "$addr" ]] && k --server="https://$addr:6443" get --raw=/readyz; then break; fi
  sleep 2
done
[[ $internal == "$addr" ]]
k --server="https://$addr:6443" get --raw=/readyz
k wait --for=condition=Ready node/server-1 --timeout=90s
k get nodes -o wide
k get namespace exp3-tas
k get --raw=/apis/scheduling.k8s.io/v1alpha2 | grep -q '"podgroups"'
printf 'B: sudo bash join-tailscale-worker.sh worker-1 %s\nC: sudo bash join-tailscale-worker.sh worker-2 %s\n' "$addr" "$addr"
