#!/usr/bin/env bash
# Run on the server after applying tas-reader.yaml. Never print the token.
set +x
set -euo pipefail
umask 077
ip=${1:?pass the server private IPv4 address}
[[ $ip =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || { echo 'Expected IPv4' >&2; exit 1; }
admin() { k3s kubectl --kubeconfig /etc/rancher/k3s/k3s.yaml "$@"; }
ca=$(admin config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
[[ -n $ca ]] || { echo 'Missing cluster CA' >&2; exit 1; }
token=$(admin -n exp3-tas create token member-b-read --duration=1h)
[[ -n $token ]] || exit 1
out=$(mktemp /root/member-b-XXXXXXXX.kubeconfig)
trap 'rm -f -- "$out"' EXIT
cat >"$out" <<EOF
apiVersion: v1
kind: Config
clusters:
- name: exp3
  cluster:
    server: https://$ip:6443
    certificate-authority-data: $ca
users:
- name: member-b-read
  user:
    token: $token
contexts:
- name: exp3-reader
  context:
    cluster: exp3
    user: member-b-read
    namespace: exp3-tas
current-context: exp3-reader
EOF
unset token
reader() { k3s kubectl --kubeconfig "$out" --request-timeout=10s "$@"; }
reader get nodes -L lab.example.com/role,topology.example.com/rack
reader get namespace exp3-tas
reader get pods,podgroups.scheduling.k8s.io,events -n exp3-tas
for action in 'create pods' 'create podgroups.scheduling.k8s.io' 'get secrets' 'patch nodes'; do
  read -r verb resource <<<"$action"
  answer=$(reader auth can-i "$verb" "$resource" -n exp3-tas) && {
    echo "Unexpected permission: $action" >&2
    exit 1
  }
  [[ "$answer" == no ]] || { echo "Permission check failed: $action" >&2; exit 1; }
done
trap - EXIT
printf 'Read-only kubeconfig for B (requested 1h): %s\n' "$out"
