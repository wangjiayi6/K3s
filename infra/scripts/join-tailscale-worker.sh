#!/usr/bin/env bash
# Usage: sudo bash join-tailscale-worker.sh worker-1 100.x.y.z
set +x
set -euo pipefail
fail() { echo "$*" >&2; exit 1; }
case ${1:-} in
  worker-1) rack=rack-a ;;
  worker-2) rack=rack-b ;;
  *) fail "Use worker-1 (B) or worker-2 (C)" ;;
esac
name=$1
server=${2:-}
is_tail_ip() {
  [[ "$1" =~ ^100\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]] &&
    (( 10#${BASH_REMATCH[1]} >= 64 && 10#${BASH_REMATCH[1]} <= 127 && 10#${BASH_REMATCH[2]} <= 255 && 10#${BASH_REMATCH[3]} <= 255 ))
}
is_tail_ip "$server" || fail "Supply A's Tailscale IPv4 address"
[[ $EUID -eq 0 ]] || fail "Run with sudo"
[[ $(uname -m) == x86_64 && -d /run/systemd/system ]] || fail "Use x86_64 Linux with systemd"
for cmd in curl tailscale ip sha256sum systemctl; do command -v "$cmd" >/dev/null || fail "Missing: $cmd"; done
for path in /etc/rancher/k3s /var/lib/rancher/k3s /etc/kubernetes /var/lib/kubelet /etc/systemd/system/k3s{,-agent}.service /usr/local/bin/k3s; do
  [[ ! -e $path ]] || fail "Existing installation: $path. Use a clean Linux instance."
done
if command -v k3s >/dev/null || command -v kubelet >/dev/null; then fail "Existing Kubernetes binaries. Use a clean instance."; fi
local_ip=$(tailscale ip -4)
is_tail_ip "$local_ip" && [[ $server != "$local_ip" ]] || fail "Check Tailscale login and server IP"
ip -4 route get "$server" | grep -qw tailscale0 || fail "No tailscale0 route to A"
# Transport only. The K3s secure bootstrap token authenticates the CA at join.
url="https://$server:6443"
curl --noproxy '*' -kfsS --max-time 8 "$url/cacerts" -o /dev/null || fail "Cannot reach server. Check VPN and TCP 6443."
echo "Joining $name ($local_ip) as $rack to $url"
version='v1.36.8+k3s1'
base='https://github.com/k3s-io/k3s/releases/download/v1.36.8%2Bk3s1'
images=k3s-airgap-images-amd64.tar.zst
tmp=$(mktemp -d)
trap 'rm -f -- "$tmp/k3s" "$tmp/$images" "$tmp/install.sh"; rmdir "$tmp"' EXIT
cd "$tmp"
curl -fsSL --retry 2 --max-time 90 https://get.k3s.io -o install.sh
sh -n install.sh
for file in k3s "$images"; do
  curl -fsSL --retry 3 --max-time 1200 "$base/$file" -o "$file"
done
sha256sum -c <<'EOF'
6f549a6b19f92a3626de9490ac63ae5286504e42de05aca58de85a7d95ac0ae8  k3s
f4d8b877350eac327e5851826317efc9e884339d558bc842d28a112f4230b3e6  k3s-airgap-images-amd64.tar.zst
EOF
read -rsp 'Ask A for a fresh K3s bootstrap token, then paste it here: ' join_token </dev/tty
echo
[[ "$join_token" =~ ^K10[0-9a-fA-F]{64}::[a-z0-9]{6}\.[a-z0-9]{16}$ ]] || fail "Expected a short-lived secure K3s bootstrap token"
install -d -m 700 /etc/rancher/k3s /var/lib/rancher/k3s/agent/images
install -m 600 "$images" /var/lib/rancher/k3s/agent/images/
install -m 755 k3s /usr/local/bin/k3s
(umask 077; printf '%s\n' "$join_token" >/etc/rancher/k3s/exp3-join.token)
unset join_token
INSTALL_K3S_VERSION="$version" INSTALL_K3S_SKIP_DOWNLOAD=true \
 K3S_TOKEN_FILE=/etc/rancher/k3s/exp3-join.token K3S_URL="$url" \
 sh install.sh agent --node-name "$name" --node-ip "$local_ip" --flannel-iface tailscale0 \
 --node-label lab.example.com/role=worker --node-label "topology.example.com/rack=$rack"
systemctl is-active k3s-agent
echo "$name joined. Ask A to verify Ready and cross-node traffic."
