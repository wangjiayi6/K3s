# 成员 A 现阶段交付清单

## 控制节点实测

2026-12-30 01:56 UTC，A 在 WSL2 Ubuntu 内通过本机 Tailscale 地址访问 K3s API。此时只有控制节点，尚无其他组网设备。下表摘自本地验收记录，已省略真实地址。

| 检查项 | 实测结果 |
| --- | --- |
| 控制节点 | `server-1` 为 Ready，版本 `v1.36.8+k3s1` |
| API 和系统组件 | `/readyz` 返回 `ok`，CoreDNS、local-path-provisioner、metrics-server 均为 1/1 Running |
| 调度接口 | `exp3-tas` 为 Active，`scheduling.k8s.io/v1alpha2` 包含 `podgroups` |

另在控制面通过服务端 dry-run 检查了两份 TAS 实验清单。使用 B 的只读身份做权限检查，允许查看节点、列出 PodGroup，拒绝创建 Pod 和读取 Secret。实际调度结果和 B 从异地登录的结果留待联测。

## 已完成的准备工作

- [x] 多机目标架构和节点角色约定
- [x] K3s 版本、地址、节点名和拓扑标签的脱敏配置模板
- [x] server 安装脚本和配置样例
- [x] agent 加入脚本
- [x] worker 角色和 rack 标签脚本
- [x] Ready、版本、API 健康检查
- [x] 跨节点验收清单和脚本
- [x] 节点、Pod、Service、Endpoint、事件和版本的证据采集脚本
- [x] B/C 交接约定、报告章节和 PPT 提纲
- [x] 本地 Bash 语法和 YAML 结构检查

## 现场联测时必须补齐

- [ ] 三台 Linux 节点真实 hostname、IP、发行版、内核和网卡
- [ ] 两台 worker 均加入集群，三台节点版本一致且全部 Ready
- [ ] server 到 worker 的端口和跨节点 CNI 网络结果
- [ ] `verify-cluster.sh`、`deploy-smoke.sh` 和 `collect-evidence.sh` 的真实输出
- [ ] 交给 B 的实际 server 参数、节点资源和标签证据
- [ ] 交给 C 的跨节点 Service 证据
- [ ] B 的拓扑调度结果和 C 的量化实验结果合并进总报告/PPT

原始日志仅保存在 A 的本地 `evidence/` 目录。联测后再补充跨节点响应、调度落点和故障恢复指标。
