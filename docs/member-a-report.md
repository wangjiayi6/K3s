# 成员 A 报告章节：K3s 多机部署、集成与交付

> 这是可直接合并进总报告的成员 A 草稿。方括号内容必须用真实三机输出替换，不能把模板值当成实验结果。

## 1. 任务边界

成员 A 负责一台 K3s server 和两台 worker 的部署、节点标签、跨节点网络验收、交接参数、集成维护，以及最终报告和 PPT 汇总。成员 B 负责拓扑感知调度，成员 C 负责管理用例和量化验证。

## 2. 实验架构

| 节点 | 设备/IP | K3s 角色 | 关键标签 |
| --- | --- | --- | --- |
| server-1 | `[真实 IP]` | server | `lab.example.com/role=server` |
| worker-1 | `[真实 IP]` | agent | `lab.example.com/role=worker`, `topology.example.com/rack=rack-a` |
| worker-2 | `[真实 IP]` | agent | `lab.example.com/role=worker`, `topology.example.com/rack=rack-b` |

控制面固定在 server-1。两个 worker 用于 B 的拓扑场景和 C 的故障演练，故障演练时保持 server 在线。

## 3. 复现步骤

1. 三台节点设置唯一 hostname，确认时间同步和网络互通。
2. 在 server 上准备脱敏参数文件并运行 `install-server.sh`。
3. 通过受控渠道分发 `/var/lib/rancher/k3s/server/node-token`，在两个 worker 上运行 `join-agent.sh`。
4. 在 server 上运行 `label-workers.sh`、`verify-cluster.sh` 和 `deploy-smoke.sh`。
5. 运行 `collect-evidence.sh`，导出证据后脱敏，再交给 B、C。

真实命令、K3s 版本、镜像、网络接口和防火墙规则记录在下表。

| 项目 | 实际值 |
| --- | --- |
| K3s 版本 | `[kubectl version 输出]` |
| Linux 发行版 | `[三台节点发行版和内核]` |
| server API 地址 | `[脱敏后的地址]` |
| CNI/网络接口 | `[实际值]` |
| 放行端口 | `[实际值]` |
| 验收时间 | `[UTC 时间]` |

## 4. 验收结果

`verify-cluster.sh` 的结果应证明所有节点 Ready、至少一个 server 和两个 worker 存在，两个 worker 具有角色和拓扑标签。`deploy-smoke.sh` 的结果应证明两个 worker 各运行一个 smoke Pod，并且客户端多次访问 Service 时能得到包含 Pod 名和节点名的响应。

| 证据 | 文件 | 结论 |
| --- | --- | --- |
| 节点状态和版本 | `evidence/<时间>/nodes.txt`, `versions.txt` | `[填写]` |
| Pod 到节点映射 | `pods-wide.txt`, `smoke-pods.txt` | `[填写]` |
| 跨节点 Service | `cross-node-smoke.txt` | `[填写]` |
| 事件与排障 | `events.txt` | `[填写]` |

## 5. 交接与限制

交给 B 的内容是实际版本、server 参数、worker 标签、可分配资源和节点验收证据。交给 C 的内容是跨节点 Service 验收结果和可复演命令。本地工作区没有三台 Linux 节点，因此安装、网络互通和故障恢复结果不在此模板中虚构，须由联测时补齐。

## 6. Bug/Debug 记录

| 现象 | 触发方法 | 定位证据 | 修复 | 复验 |
| --- | --- | --- | --- | --- |
| `[填写]` | `[填写]` | `[日志/命令]` | `[填写]` | `[命令和结果]` |
