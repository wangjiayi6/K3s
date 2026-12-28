# 成员 A 现阶段交付清单

## 已完成

- [x] 多机目标架构和节点角色约定
- [x] K3s 版本、地址、节点名和拓扑标签的脱敏配置模板
- [x] server 安装脚本和配置样例
- [x] agent 加入脚本
- [x] worker 角色和 rack 标签脚本
- [x] Ready、版本、API 健康检查
- [x] 两 worker DaemonSet、Service、客户端跨节点 smoke 验收
- [x] 节点、Pod、Service、Endpoint、事件和版本的证据采集
- [x] B/C 交接约定、报告章节和 PPT 提纲
- [x] 本地 Bash 语法和 YAML 结构检查

## 现场联测时必须补齐

- [ ] 三台 Linux 节点真实 hostname、IP、发行版、内核和网卡
- [ ] 实际 K3s 版本是否能安装，若版本调整需三台统一
- [ ] server 到 worker 的端口和跨节点 CNI 网络结果
- [ ] `verify-cluster.sh`、`deploy-smoke.sh` 和 `collect-evidence.sh` 的真实输出
- [ ] 交给 B 的实际 server 参数、节点资源和标签证据
- [ ] 交给 C 的跨节点 Service 证据
- [ ] B 的拓扑调度结果和 C 的量化实验结果合并进总报告/PPT

工作区没有三台 Linux 节点和真实凭据，所以未把安装成功、网络成功或调度/故障指标写成已完成结果。
