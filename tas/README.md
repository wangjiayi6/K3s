# 实验三成员 B 拓扑感知调度

候选版本为 K3s v1.36.8+k3s1。两份清单均让内置调度器处理一个包含两个 Pod 的组。有约束组通过 KEP 5732 的拓扑键要求两个 Pod 落入同一个 rack。

## A 接入正式集群

1. 完成 A 的 `infra/scripts/install-server.sh` 后，将 `server-config.example.yaml` 的参数合入 server 上的 `/etc/rancher/k3s/config.yaml`。若已有 feature-gates 或 runtime-config 参数，合并对应键值。A 应用配置并确认 API Server 和 scheduler 就绪。再次执行安装脚本会重新生成该配置。
2. 两个工作节点都使用 `lab.example.com/role=worker`，分别设置 `topology.example.com/rack=rack-a` 和 `topology.example.com/rack=rack-b`。
3. 启用后验证 `scheduling.k8s.io/v1alpha2` 中有 podgroups，把实际 K3s 版本、节点名、标签和访问方式交给 B、C。共享集群由三人先确认 `exp3-tas` 命名空间和访问权限。A 的 smoke 使用 `lab-system`，其清理脚本会删除该命名空间。

~~~sh
kubectl config current-context
kubectl version
kubectl get nodes -L lab.example.com/role,topology.example.com/rack
kubectl get --raw /apis/scheduling.k8s.io/v1alpha2
~~~

## B 触发用例，C 采集

两组的命名空间都是 exp3-tas。baseline.json 创建组 baseline 和 baseline-0、baseline-1，tas.json 创建组 tas 和 tas-0、tas-1。两组分别使用标签 lab.example.com/scenario=baseline 和 lab.example.com/scenario=tas。各 Pod 均请求 1000m CPU 与 32Mi 内存，镜像固定为 docker.io/rancher/mirrored-pause:3.10.2。C 用相同的镜像预热、容量和观察窗口比较两组可调度的耗时。分散容量组的待调度与超时单独记录。

确认当前 kubectl 上下文指向目标实验集群。首次运行时创建 exp3-tas 命名空间。下面在 tas/ 目录下运行，以有约束组为例。

~~~sh
kubectl create namespace exp3-tas
kubectl create -f tas.json
kubectl -n exp3-tas get pods -l lab.example.com/scenario=tas -o wide
kubectl -n exp3-tas get podgroup tas -o yaml
kubectl -n exp3-tas get events --sort-by=.metadata.creationTimestamp
~~~

完成一轮后先删除本轮 Pod，再删除对应的 PodGroup。无约束组使用 baseline.json，将命令中的选择器和组名切换为 baseline。

~~~sh
kubectl -n exp3-tas delete pods -l lab.example.com/scenario=tas
kubectl -n exp3-tas delete podgroup tas
~~~

## 场景和检查方式

| 场景 | 操作与预期 |
| --- | --- |
| 有约束且单域容量足够 | 在一台 worker 至少剩余 2000m CPU 请求容量时启动 TAS。两个 Pod 均 Ready，且节点的 rack 标签相同。 |
| 无约束且容量分散 | 用占位 Pod 将每个 rack 的剩余 CPU 请求容量控制在 1000m 至低于 2000m。基线组的两个 Pod 均 Ready，分属两个 rack。 |
| 有约束且容量分散 | 清理基线组，保持两台 worker 上的占位 Pod，然后启动 TAS。记录固定观察窗口，核对组内两个 Pod 均未绑定节点和调度失败事件。 |
| 释放容量后恢复 | 保留 TAS 组，删除 rack-a 上的占位 Pod。观察这两个 Pod 是否自动在 rack-a 调度和就绪。 |

占位 Pod 的 CPU 请求量等于该节点上可分配 CPU 减去已分配 CPU 请求，再减去 1500m。执行前用 kubectl describe node 查看 Allocatable 和 Allocated resources，按目标节点分别计算。占位 Pod 通过 kubernetes.io/hostname 选择器固定到指定节点，使用同一 pause 镜像。下面给出占位 Pod 示例，节点标签值和请求量按现场计算替换。

~~~yaml
apiVersion: v1
kind: Pod
metadata:
  name: reserve-rack-a
  namespace: exp3-tas
spec:
  nodeSelector:
    kubernetes.io/hostname: k3d-exp3-b-agent-0
  containers:
    - name: pause
      image: docker.io/rancher/mirrored-pause:3.10.2
      resources:
        requests:
          cpu: 14500m
          memory: 32Mi
~~~

正式联测先在双组均可容纳的场景比较耗时，再验证分散容量。每轮记录 Git 提交、节点标签、Pod 的创建和 PodScheduled 时间、Ready、事件和结果目录。结束后清理本轮工作负载及占位 Pod。

## 原理与本机实测

拓扑感知调度先按节点的 rack 标签生成候选域，再模拟将同一组 Pod 放入各个候选域，最后按评分选择可行域。两个 Pod 各请求 1000m CPU，所以同一个域须有至少 2000m 的可用请求容量。每域剩余 1500m 时，无约束组可以跨域凑足容量，有约束组要继续等待。

| 本机用例 | 观察结果 |
| --- | --- |
| TAS，同域容量充足 | 两 Pod 同落 rack-a，均 Ready。 |
| 基线，分散容量 | 一 Pod 落 rack-a，一 Pod 落 rack-b，均 Ready。 |
| TAS，分散容量 | 两 Pod 在 15.7 秒内均未绑定，Pod 调度条件为 Unschedulable，并记录到 FailedScheduling 事件。 |
| 释放 rack-a 容量 | 同一对 Pod 的 UID 保持一致，随后均在 rack-a Ready。 |

本机集群为 K3s v1.36.8+k3s1，一个 server 和两个容器化 worker。原始 Pod、PodGroup、事件与容量口径存放在相邻的 results/。正式多机结果由 A 的集群复测产生。

## 迁入与回退

迁入前记录 A 集群的 K3s 版本、既有 server 配置与两台 worker 的标签。A 合入配置，B 验证 API 和实际保存的 topology 字段，再与 C 执行对照。需要回退时，先移除实验 Pod 与 PodGroup，再由 A 恢复原 server 配置并确认集群与正常调度就绪。

算法参考 [KEP 5732](https://github.com/kubernetes/enhancements/blob/master/keps/sig-scheduling/5732-topology-aware-workload-scheduling/README.md) 与 [Kubernetes v1.36 拓扑感知调度](https://v1-36.docs.kubernetes.io/docs/concepts/workloads/workload-api/topology-aware-scheduling/)。
