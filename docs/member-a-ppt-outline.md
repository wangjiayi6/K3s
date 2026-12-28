# 成员 A PPT 提纲

## 1. 目标和分工

- 实验目标：基于 K3s 完成多机容器调度管理框架部署。
- A：多机集群、集成和报告汇总。
- B：拓扑感知调度。
- C：集群管理和量化验证。

## 2. 架构图

- 一台 server，两个 worker。
- server 提供 API 和控制面，worker 承载实验 Pod。
- worker 标签统一为 `lab.example.com/role=worker`，拓扑键为 `topology.example.com/rack`。

## 3. 部署流程

1. 版本和网络基线。
2. 安装 server，安全交付 token。
3. 两个 agent 加入集群。
4. 写入角色和拓扑标签。
5. 运行 Ready、跨节点 Service 和证据采集验收。

## 4. 关键证据

- `kubectl get nodes -o wide`：三机 Ready 和不同设备地址。
- `kubectl get pods -n lab-system -o wide`：两个 worker 各有 smoke Pod。
- `cross-node-smoke.txt`：客户端访问 Service 的 Pod/节点响应。
- 事件日志：部署过程和排障过程。

## 5. 交接给 B、C

- B 获取 server 参数、版本、标签和资源边界。
- C 获取跨节点验收命令、命名空间约定和原始证据目录。
- 联测前每轮恢复节点、标签和资源初始状态。

## 6. 问题、修复和局限

- 放置实际网络、版本兼容和镜像拉取问题。
- 每个问题展示现象、命令、修复和复验。
- 说明当前验证依赖三台设备，结果不能直接外推到不同网络拓扑。
