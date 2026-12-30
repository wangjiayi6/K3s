# 实验三 · B、C 异地加入共享集群

B 使用 worker-1，机架为 rack-a。C 使用 worker-2，机架为 rack-b。请使用自己的实验机和 Tailscale 账号。不要给其他成员发送密码、私钥、登录链接、节点令牌或 kubeconfig 截图。

## 1. 确认实验机可以使用

需要能使用 sudo 的独立 x86_64 Linux 环境，使用 systemd，建议至少 4 vCPU、4 GB 内存。联测期间保持运行。B 的 TAS 实验至少要有一个节点扣除已申请资源后仍可申请 2 核 CPU。
已安装 K3s 的主机请保留原环境，准备另一台干净的 Linux 虚拟机。k3d 或 Docker 容器内搭建的临时集群可先停止，检查是否有冲突的网段、端口和路由。不要在已有生产环境操作。

```bash
uname -m
ps -p 1 -o comm=
nproc
free -h
ip -4 route
command -v k3s
```

## 2. 加入 A 的实验网络

先请 A 私下发实验网络成员邀请，使用自己的账号接受。按 [Tailscale 官方 Linux 安装说明](https://tailscale.com/download/linux) 在实际运行 K3s 的 Linux 内安装 Tailscale。使用 WSL2 时请查阅 [WSL 官方接入说明](https://tailscale.com/kb/1295/install-windows-wsl2)，避免在 Windows 和 WSL 内同时运行两层 Tailscale。

```bash
sudo tailscale up --accept-dns=false
tailscale ip -4
```

在本机浏览器打开自己终端提示的链接，选择 A 邀请的网络，确认设备。把上一步显示的 100.x 地址私下告诉 A。确认三台 Linux 在同一实验网络内可互相访问，组网策略允许节点之间 UDP 8472、TCP 10250 及 worker 到 server 的 TCP 6443。不要将这些端口直接暴露在公网。

## 3. 等 A 确认后再加入 K3s

从仓库根目录执行 `cd infra/scripts`。若使用 A 发的压缩包，直接进入解压后的目录即可。以下命令在同一个 Bash 窗口执行。A 会私下提供控制节点的组网 IPv4 地址。

```bash
read -rp 'A 的 Tailscale IPv4 地址: ' server
tailscale ping --c 3 "$server"
```

B 只执行这一条。

```bash
sudo bash join-tailscale-worker.sh worker-1 "$server"
```

C 只执行这一条。

```bash
sudo bash join-tailscale-worker.sh worker-2 "$server"
```

脚本从官方源下载同版本的程序和系统镜像并校验。等它显示 Ask A for a fresh K3s bootstrap token，再向 A 单独领取短期入群令牌，粘贴到隐藏输入行。脚本安装并启用 k3s-agent 服务，指定本机 tailscale0 和节点标签。无需更改主机名。

## 4. 报告结果

执行 `systemctl is-active k3s-agent`，将节点名、Tailscale 地址和服务状态私发 A。若失败，先把报错中的口令、令牌、个人信息打码，再发错误摘要。不要直接重装。A 核对节点同版本、标签和跨机通信，再单独向 B 发只读 kubeconfig。

联测期间保持 Linux 和 Tailscale 在线。故障测试由 C 与 A、B 商定时间，保留控制节点在线。
