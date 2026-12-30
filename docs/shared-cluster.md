# PR #1 后的三机部署与 B 的只读接入

本流程基于 PR #1 的 TAS 配置，适用于三台独立的 Linux 实验机、systemd 和默认 Flannel VXLAN。实机验收通过后由 A 单独发放接入信息。B 在本机的结果只用于设计联测。

## 当前实验组使用 Tailscale

控制节点已安装并完成组网。B、C 直接使用[异地接入指南](worker-join.md)，跳过下方第 1 至 3 节的普通安装流程。两种入群脚本只执行一种。

如需在新环境复现，A 完成第 2 节、登录 Tailscale 并应用 `infra/manifests/tas-reader.yaml` 后，在首台 worker 加入前运行 `sudo bash infra/scripts/connect-exp3-server.sh`。脚本首次写入网络配置时会重启 K3s，随后核对节点 IP、API、命名空间和 PodGroup。联测时保持控制节点和 WSL 会话在线。

等各自的加入脚本提示输入令牌时，A 在控制节点分别执行 `sudo k3s token create --ttl 30m`，逐人私发。两台 worker 启动后，A 在本机按第 1 节准备 `/root/exp3.env`，填写三台节点的组网地址。使用本次离线镜像包时将 `SMOKE_IMAGE` 设为 `docker.io/rancher/mirrored-library-busybox:1.38.0`，再从第 4 节开始验收。

## 1. A 先确认三台主机

在本地 `infra/config/hosts.local.md` 登记 SSH 地址、端口、内网 IP 和资源。该表已忽略。建议最稳定的一台做 server，两个 worker 尽量各有 4 vCPU。B 的每个 Pod 请求 1000m CPU 和 32Mi 内存，同域成功场景至少有一台 worker 的可分配量扣除已申请资源后仍有 2000m 和 64Mi。只有两核的机器要特别核对余量。

- 三机之间只在受信网络放通 UDP 8472，使用 metrics-server 时还需 TCP 10250。两个 worker 和 B 的客户端要能访问 server 内网 TCP 6443。B 在外网时先接入实验内网或 VPN。不要将 VXLAN 端口开放到公网。
- 三机均从 main 获取同一版本的 `infra/` 与 `tas/`，用 `git rev-parse --short HEAD` 核对提交。所有命令都在项目根目录用 Bash 执行。
- 在每台节点先执行以下检查。已装 K3s、已有配置或同机运行其他集群时停止首次安装，先核实归属、版本和现状。下文会更改新机的 hostname。

```bash
hostname
ip -br addr
ip route
nproc
free -h
systemctl is-active k3s k3s-agent
command -v k3s && k3s --version
sudo ls -ld /etc/rancher/k3s /var/lib/rancher/k3s
```

全新机器上，最后两项可能显示未安装或路径不存在。每台机器创建仅 root 可写的参数文件。将三个示例 IP 都改成实际内网地址，网卡名按本机填写。保留默认节点名、标签和版本 `v1.36.8+k3s1`。多网卡时先核实默认出口与节点内网，避免默认节点 IP 选错。

```bash
sudo install -m 600 infra/config/cluster.env.example /root/exp3.env
sudoedit /root/exp3.env
```

## 2. 在 server 上启用 B 的参数

**仅新装**时执行这两条。原安装脚本会覆盖 `config.yaml`，已有 server 跳过。

```bash
sudo env CLUSTER_ENV=/root/exp3.env ROLE=server bash infra/scripts/preflight.sh
sudo env CLUSTER_ENV=/root/exp3.env bash infra/scripts/install-server.sh
```

先在 server 本机核对配置、服务启动参数及目录。若已有 `kube-apiserver-arg`、`kube-scheduler-arg`、自定义配置路径或同名文件，先备份并逐项合并，**不要直接覆盖**。重复的参数列表可能覆盖原值。以下命令仅适用于默认路径、无冲突的配置，在维护窗口执行。独立配置文件与主配置一起加载。

```bash
sudo install -d -m 700 /etc/rancher/k3s/config.yaml.d
sudo grep -nHE 'kube-(apiserver|scheduler)-arg|feature-gates|runtime-config' /etc/rancher/k3s/config.yaml
sudo ls -la /etc/rancher/k3s/config.yaml.d
cat tas/server-config.example.yaml
```

```bash
dest=/etc/rancher/k3s/config.yaml.d/30-exp3-tas.yaml
sudo test ! -e "$dest" && sudo install -m 600 tas/server-config.example.yaml "$dest" && sudo systemctl restart k3s
sudo systemctl is-active k3s
sudo k3s kubectl get --raw=/readyz
sudo k3s kubectl get --raw=/apis/scheduling.k8s.io/v1alpha2 | grep -o '"podgroups"'
sudo journalctl -u k3s -b --no-pager | grep -E 'Running kube-(scheduler|apiserver)|unknown feature gate|unrecognized feature gate' | tail -n 6
```

确认 API 返回 ok，发现 podgroups，并从本次启动日志核对 B 的两组参数。日志仅本机查看，分享前脱敏。若失败，暂停加机，查看 `sudo journalctl -u k3s -n 100`。若本次新建的配置导致启动失败且尚无实验负载，将该文件移至 /root 下未使用的备份路径并重启 k3s，复查 readyz。已有负载时先与 B 确认清理和回退顺序。

## 3. 两台 worker 分别加入

新机在 server 启动后执行。由 A 在安全终端为每台 worker 单独运行一次 `sudo k3s token create --ttl 30m`，只通过受控渠道交给对应机器的操作者。加入用令牌与 B 的只读凭据分开。不要记录到 Git、命令历史、群聊或截图。

```bash
sudo env CLUSTER_ENV=/root/exp3.env ROLE=worker bash infra/scripts/preflight.sh
node=worker-1  # 另一台改成 worker-2
sudo env CLUSTER_ENV=/root/exp3.env NODE_NAME="$node" bash -c '
  read -rsp "Join token: " K3S_TOKEN < /dev/tty || exit 1
  echo
  export K3S_TOKEN
  exec bash infra/scripts/join-agent.sh'
```

## 4. A 验收后再通知 B

回到 server，逐条执行，任意一步失败就先排查。只在初始状态打标签。全程用实验集群的 kubeconfig，核对两台 worker 的真实设备、地址、版本与机架。

```bash
sudo k3s kubectl get nodes -o wide
sudo env CLUSTER_ENV=/root/exp3.env bash infra/scripts/label-workers.sh
sudo env CLUSTER_ENV=/root/exp3.env bash infra/scripts/verify-cluster.sh
sudo k3s kubectl describe nodes worker-1 worker-2
sudo env CLUSTER_ENV=/root/exp3.env bash infra/scripts/deploy-smoke.sh
sudo env CLUSTER_ENV=/root/exp3.env bash infra/scripts/collect-evidence.sh
```

查看 `evidence/<时间>/cross-node-smoke.txt`，核对源是 worker-1、响应来自 worker-2 的实际 Pod。若已有旧的 smoke 客户端，先核对 lab-system 的归属，在保留证据后仅删除旧的 worker-smoke-client 再部署。实验前可用下列命令释放 A 的测试资源，保留命名空间。

```bash
sudo k3s kubectl -n lab-system delete pod/worker-smoke-client daemonset/worker-smoke service/worker-smoke
```

确认 exp3-tas 是空闲的实验命名空间，且 RBAC 名称没有被其他项目使用。以下操作先创建命名空间和只读身份，再让 API 校验两组对象，不会实际启动 B 的用例。检查输出有 `schedulingGroup`，TAS 还应保留 `schedulingConstraints.topology`。真实调度效果仍需 B、C 联测。

```bash
sudo k3s kubectl apply -f infra/manifests/tas-reader.yaml
sudo k3s kubectl create --dry-run=server --validate=strict -f tas/baseline.json -o yaml
sudo k3s kubectl create --dry-run=server --validate=strict -f tas/tas.json -o yaml
read -rp 'Server 内网 IPv4: ' ip
sudo bash infra/scripts/issue-b-reader.sh "$ip"
```

## 5. 私下交接

脚本申请 1 小时的令牌，实际有效期由 API 决定。脚本检查读取节点、指定命名空间及实验对象的权限，并检查创建 Pod/PodGroup、读取 Secret、修改节点被拒绝。成功后只输出检查结果和 /root 下专用文件的路径。经安全渠道单独交给 B，确认收到后清理本机临时副本。禁止发送管理员 `k3s.yaml`、节点令牌或私钥。**不要用 kubectl delete -f tas-reader.yaml 撤权**，文件含有整个实验命名空间。

B 将文件保存为 `~/.kube/exp3-b.kubeconfig`，在能访问实验内网的终端执行以下命令。最后一项预期为 no。正式测试时由 A 操作创建，或另行给 B 授予限时的实验操作权限。C 单独使用自己的身份。

```bash
export KUBECONFIG="$HOME/.kube/exp3-b.kubeconfig"
chmod 600 "$KUBECONFIG"
kubectl config current-context
kubectl version
kubectl get nodes -L lab.example.com/role,topology.example.com/rack
kubectl get --raw=/apis/scheduling.k8s.io/v1alpha2
kubectl -n exp3-tas get pods,podgroups.scheduling.k8s.io,events
kubectl auth can-i create pods -n exp3-tas
```

A 若要提前撤销本次接入，在 server 运行以下命令，仅移除 B 的绑定和身份。

```bash
sudo k3s kubectl delete clusterrolebinding exp3-tas-member-b-read
sudo k3s kubectl -n exp3-tas delete rolebinding/member-b-read serviceaccount/member-b-read
```

参考 [K3s 版本](https://docs.k3s.io/release-notes/v1.36.X)、[网络要求](https://docs.k3s.io/installation/requirements)、[配置加载](https://docs.k3s.io/installation/configuration)、[节点令牌](https://docs.k3s.io/cli/token)、[集群访问](https://docs.k3s.io/cluster-access)、[RBAC](https://kubernetes.io/docs/reference/access-authn-authz/rbac/) 和 [短期令牌](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_token/)。
