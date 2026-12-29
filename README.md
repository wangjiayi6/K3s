# 操作系统实验三：基于 K3s 的管理和调度

共享集群的部署、验收和成员 B 的只读检查见[三机部署与接入手册](docs/shared-cluster.md)。基础环境说明见 [`infra/README.md`](infra/README.md)。

- `infra/`：K3s server/agent 安装、标签、验收、跨节点 smoke 和证据采集
- [`tas/`](tas/README.md) 提供成员 B 的调度参数、无约束基线和同域调度用例。
- `docs/member-a-report.md`：成员 A 报告章节模板
- `docs/member-a-ppt-outline.md`：成员 A PPT 提纲
- `docs/member-a-checklist.md`：已完成项和联测待办

真实节点地址、token、kubeconfig 和未脱敏的实验记录仅在本地保存。完成三机联测后，应把脱敏的命令输出和结果回填到报告模板。
