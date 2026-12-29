# K3s 多机集群部署与验收（成员 A）

PR #1 合并后，正式部署请按 [三机部署与 B 的只读接入](../docs/shared-cluster.md) 操作。下文是基础环境说明。首次安装脚本会重写配置并设置主机名，已有集群请跳过安装步骤。

这部分交付用于搭建一套一台 server、两台 worker 的 K3s 实验集群，并向成员 B、C 提供可复现的连接参数、节点标签、跨节点网络验收和原始证据。脚本只在 Linux 节点上执行，当前工作区不保存 kubeconfig、K3s token 或真实 IP。

## 1. 目标拓扑

```text
                         ┌──────────────────────────────┐
                         │ server-1                      │
                         │ K3s server + kube-apiserver  │
                         │ <SERVER_IP>:6443             │
                         └──────────────┬───────────────┘
                                        │
              ┌─────────────────────────┴─────────────────────────┐
              │                                                   │
   ┌──────────▼──────────┐                             ┌──────────▼──────────┐
   │ worker-1             │                             │ worker-2             │
   │ role=worker          │                             │ role=worker          │
   │ rack=rack-a          │                             │ rack=rack-b          │
   └──────────────────────┘                             └──────────────────────┘
```

控制面保持在线，两个 worker 用于 B 的拓扑调度和 C 的故障恢复实验。三个节点必须处于可互通的实验网络，节点名不能重复。

## 2. 目录

| 路径 | 用途 |
| --- | --- |
| `config/cluster.env.example` | 版本、地址、节点名和标签的脱敏参数模板 |
| `config/inventory.example.yaml` | 节点、角色和拓扑的清单样例 |
| `config/server-config.yaml.example` | `/etc/rancher/k3s/config.yaml` 的 server 配置样例 |
| `scripts/preflight.sh` | 在每台 Linux 节点记录地址、路由、API 可达性和资源 |
| `scripts/install-server.sh` | 在 server 节点安装并启动 K3s |
| `scripts/join-agent.sh` | 在 worker 节点安装并加入集群 |
| `scripts/label-workers.sh` | 给两个 worker 写入统一角色和拓扑标签 |
| `scripts/verify-cluster.sh` | 检查节点 Ready、标签、版本和 API 可用性 |
| `scripts/deploy-smoke.sh` | 部署跨节点 DaemonSet、Service 和客户端，验证服务访问 |
| `scripts/cleanup-smoke.sh` | 删除 A 的 smoke 命名空间，释放验收资源 |
| `scripts/collect-evidence.sh` | 保存节点、Pod、Service、事件和跨节点访问原始证据 |
| `manifests/worker-smoke.yaml` | 成员 A 的最小跨节点验收工作负载 |
| `docs/member-a-report.md` | 报告中成员 A 章节的可填模板 |
| `docs/member-a-ppt-outline.md` | PPT 讲解提纲 |

## 3. 安装前检查

1. 三台 Linux 设备使用同一候选版本。默认模板是任务书提出的 `v1.36.8+k3s1`，安装前应在实际环境确认该版本可用，若不可用，统一修改 `K3S_VERSION` 后再安装。
2. server 的 TCP `6443` 端口必须能被两个 worker 访问。使用默认 Flannel VXLAN 时，节点间还要放行 UDP `8472`；若改用 Flannel WireGuard，则按实际模式放行 UDP `51820`（IPv6 还包括 `51821`）。实际防火墙策略写入报告。
3. 三台机器设置唯一 hostname，时间同步，关闭会改写路由或过滤容器流量的实验外部网络策略。
4. 在每台机器执行 `hostname -f`、`ip route`，并从 worker 执行 `nc -vz <SERVER_IP> 6443`。这些输出保存到实验原始记录。
5. 需要 root 权限。安装脚本会创建 `/etc/rancher/k3s`，并通过官方安装脚本安装 K3s。

从 Windows 或压缩包复制到 Linux 后，先执行 `chmod +x infra/scripts/*.sh`。

也可以在每台节点执行以下基线检查，worker 节点会额外检查 API TLS 端点：

```bash
sudo -E env CLUSTER_ENV=/tmp/cluster.env ROLE=server bash infra/scripts/preflight.sh
sudo -E env CLUSTER_ENV=/tmp/cluster.env ROLE=worker bash infra/scripts/preflight.sh
```

## 4. 部署步骤

在 server 节点：

```bash
cp infra/config/cluster.env.example /tmp/cluster.env
${EDITOR:-vi} /tmp/cluster.env
sudo -E env CLUSTER_ENV=/tmp/cluster.env bash infra/scripts/install-server.sh
```

安装完成后，读取 server 上的 token，并通过受控方式传给两个 worker。token 不要提交到仓库：

```bash
sudo cat /var/lib/rancher/k3s/server/node-token
```

在每个 worker 节点设置 `K3S_TOKEN` 和该节点的 `NODE_NAME`。脚本会根据 `SERVER_IP` 生成 `K3S_URL`，然后执行：

```bash
sudo -E env CLUSTER_ENV=/tmp/cluster.env \
  K3S_TOKEN='从受控渠道取得的真实 token' \
  NODE_NAME='worker-1' \
  bash infra/scripts/join-agent.sh
```

第二台 worker 只需把 `NODE_NAME` 改为 `worker-2`。加入完成后，在 server 上执行：

```bash
sudo -E env CLUSTER_ENV=/tmp/cluster.env bash infra/scripts/label-workers.sh
sudo -E env CLUSTER_ENV=/tmp/cluster.env bash infra/scripts/verify-cluster.sh
sudo -E env CLUSTER_ENV=/tmp/cluster.env bash infra/scripts/deploy-smoke.sh
sudo -E env CLUSTER_ENV=/tmp/cluster.env bash infra/scripts/collect-evidence.sh
```

默认 kubeconfig 是 `/etc/rancher/k3s/k3s.yaml`。脚本不会把它复制进仓库。给 B、C 的 kubeconfig 应使用最小权限、短期凭据或受控文件传输。

## 5. 交接给 B、C 的固定约定

- worker 选择器：`lab.example.com/role=worker`
- 拓扑键：`topology.example.com/rack`
- 初始拓扑：`worker-1=rack-a`，`worker-2=rack-b`
- 测试命名空间：`lab-system`
- A 的验收镜像：`busybox:1.36.1`，B、C 的业务镜像和资源请求由他们的清单明确写出
- 交付给 B：真实 K3s 版本、server 参数、两个 worker 的标签和可分配资源，至少一份 `verify-cluster` 输出
- 交付给 C：`worker-smoke` 的跨节点访问结果、节点/Pod 映射和可重复执行的命令

如果 B 需要修改 server 组件参数，应先在副本环境验证，再把变更写入 `config/server-config.yaml.example` 和报告的变更记录。

## 6. 验收证据

`collect-evidence.sh` 默认写入 `evidence/<UTC 时间>/`，内容包括：

- `nodes.txt` 和 `nodes.json`，节点状态、地址、版本和标签
- `pods-wide.txt`，Pod 到节点的映射
- `services.txt` 和 `endpoints.txt`
- `events.txt`，按时间排序的事件
- `cross-node-smoke.txt`，从客户端访问 Service 的响应，响应体包含 Pod 名和节点名
- `cluster-info.txt` 和 `versions.txt`

证据目录可能包含环境中的内部地址。提交前先脱敏，并确认没有 kubeconfig、token、私钥或云平台凭据。

## 7. 清理

只在实验结束并确认 B、C 已导出结果后执行：

```bash
sudo /usr/local/bin/k3s-uninstall.sh       # server
sudo /usr/local/bin/k3s-agent-uninstall.sh # worker
```

清理后不要覆盖原始证据。故障演练中只停止目标 worker，保持 server 在线，恢复节点后再进行下一轮实验。

## 8. 当前限制

本交付没有宣称真实三机已经安装完成，因为当前工作区没有三台 Linux 节点、真实 IP 或 token。安装、跨节点访问和节点故障结果必须由实际设备执行并把原始输出补进报告。B 的 TAS/PodGroup 清单与 C 的扩缩容、调度效率、故障恢复率不在本部分代为实现。

## 9. 官方参考

- [K3s Quick Start](https://docs.k3s.io/quick-start)
- [K3s Installation Requirements](https://docs.k3s.io/installation/requirements)
- [K3s Configuration](https://docs.k3s.io/installation/configuration)
