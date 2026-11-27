# Kubeflow 26.10 on Azure Kubernetes Service (AKS)

로컬 설치(`section1_install/1~5_*.sh`, `kubeflow.sh`)를 AKS 로 옮긴 버전입니다.
AKS 가 드라이버 / 컨테이너 런타임 / CNI / StorageClass 를 관리하므로 로컬 1~5 단계는 클러스터 생성 한 번으로 대체됩니다.

| 로컬 설치 | AKS |
|---|---|
| 1_install_cudnn.sh (NVIDIA 드라이버) | GPU 노드풀 생성 시 AKS 가 드라이버 자동 설치 |
| 2_install_docker.sh (containerd) | AKS 노드에 containerd 기본 포함 |
| 3_install_nvidia_docker.sh | AKS GPU 노드에 NVIDIA container runtime 포함 |
| 4_install_k8s.sh / 5_init_k8s.sh (kubeadm, Cilium) | `1_create_aks.sh` (Azure CNI Overlay) |
| GPU Operator | `2_add_gpu_nodepool.sh` (NVIDIA device plugin) |
| local-path StorageClass | AKS 기본 `default` StorageClass (Azure Disk) |
| kubeflow.sh | `3_install_kubeflow.sh` (동일한 kustomize 방식) |
| certificate.yaml / gateway.yaml | `4_expose_https.sh` (Azure LB + DNS 라벨 + HTTPS) |

## 버전

| 항목 | 버전 | 근거 |
|---|---|---|
| Kubeflow (community-distribution) | 26.10.0 | 최신 릴리스 |
| Kubernetes (AKS) | 1.36 | 26.10 CI 테스트 범위 1.35 ~ 1.37 |
| kustomize | v5.8.1 | 26.10 CI 기준 |
| 노드 | Standard_D8s_v5 x 2 (오토스케일 2~4) | 권장 사양: 8코어, 16GB 이상 |
| GPU (선택) | Standard_NC4as_T4_v3 (0~1대, 오토스케일) | |

모든 값은 [env.sh](env.sh) 에서 바꾸거나 환경변수로 덮어쓸 수 있습니다.

## 사전 준비

- Azure 구독, 그리고 리소스 그룹을 만들 수 있는 권한 (Contributor 이상)
- 작업 PC(macOS / Linux): `az`, `kubectl`, `helm`, `kustomize`, `git`
- vCPU 쿼터: 일반 노드 `Standard DSv5 Family` 16 vCPU 이상. GPU 를 쓰려면 `Standard NCASv3_T4 Family` 4 vCPU 이상
  (Azure Portal → 구독 → 사용량 + 할당량)

## 설치 절차

```bash
cd section1_install/azure

# 0. 도구 확인/설치 + az login
./0_prereq.sh

# 1. AKS 클러스터 생성 (5~10분)
./1_create_aks.sh

# 2. (선택) GPU 노드풀 + NVIDIA device plugin
./2_add_gpu_nodepool.sh
kubectl apply -f gpu-test.yaml && kubectl logs -f pod/gpu-test    # nvidia-smi 출력 확인
kubectl delete -f gpu-test.yaml

# 3. Kubeflow 설치 (10~20분)
./3_install_kubeflow.sh

# 4. 접속 - 둘 중 하나
./port_forward.sh          # http://localhost:8080 (가장 간단, 외부 노출 없음)
./4_expose_https.sh        # https://<DNS_LABEL>.<LOCATION>.cloudapp.azure.com (내 IP 만 허용)

# 5. 기본 비밀번호 변경 (외부 공개 시 필수)
./5_change_password.sh
```

리전이나 이름을 바꾸려면 다음처럼 실행합니다.

```bash
LOCATION=japaneast CLUSTER_NAME=aks-kf-demo ./1_create_aks.sh
```

같은 값을 모든 스크립트에 적용하려면 [env.sh](env.sh) 를 직접 수정하세요.

로그인 계정: `user@example.com` / `12341234` (변경 전)

## 단계별 설명

### 1. 클러스터 ([1_create_aks.sh](1_create_aks.sh))
- **Azure CNI Overlay**: Kubeflow 는 Istio CNI 를 사용합니다. Azure CNI powered by Cilium 은 Istio 와 함께 쓰려면 별도 설정이 필요해서 일반 Azure CNI 를 사용합니다.
- **노드 sysctl**: `fs.inotify.max_user_watches=1255360` 를 AKS custom node configuration 으로 지정합니다 (Kubeflow 권장값).
- **StorageClass**: AKS 기본 `default` (Azure Disk, ReadWriteOnce) 를 그대로 사용합니다. 여러 Pod 가 같은 볼륨을 함께 써야(RWX) 하면 `azurefile-csi` 를 사용하세요.

### 2. GPU ([2_add_gpu_nodepool.sh](2_add_gpu_nodepool.sh))
- GPU 노드에는 `nvidia.com/gpu=present:NoSchedule` taint 가 걸려 있습니다.
  GPU Pod, Workspace, Pipeline 단계에는 아래 toleration 을 추가해야 합니다.
  ```yaml
  tolerations:
  - key: nvidia.com/gpu
    operator: Exists
    effect: NoSchedule
  ```
- `GPU_MIN_COUNT=0` 이면 GPU Pod 가 없을 때 노드가 0 대로 줄어듭니다. 첫 GPU Pod 를 띄우면 노드가 생성되기까지 5분 이상 걸립니다.

### 3. Kubeflow ([3_install_kubeflow.sh](3_install_kubeflow.sh))
- 로컬 `kubeflow.sh` 와 같은 명령(`kustomize build example | kubectl apply --server-side`)을 성공할 때까지 반복합니다.
- 26.10.0 태그에는 대시보드에 버전이 26.03.1 로 표시되는 버그가 있습니다. 수정본이 필요하면 `KUBEFLOW_REF=release-26.10` 으로 설치하세요.

### 4. 외부 HTTPS 공개 ([4_expose_https.sh](4_expose_https.sh))
- Kubeflow 는 localhost 가 아닌 도메인에서는 HTTP 로그인을 지원하지 않으므로 HTTPS 가 필요합니다.
- `istio-ingressgateway` 를 LoadBalancer 로 바꾸고 Azure DNS 라벨을 붙입니다. 결과 주소는 `https://<DNS_LABEL>.<LOCATION>.cloudapp.azure.com` 입니다.
- `loadBalancerSourceRanges` 로 **현재 공인 IP 만 허용**합니다. 다른 IP 도 허용하려면 `ALLOWED_CIDR=x.x.x.x/24` 처럼 지정하세요.
- 인증서는 Kubeflow 에 포함된 자체 서명 ClusterIssuer 로 발급하므로 브라우저 경고가 뜹니다 (실습용).
  운영 환경에서는 본인 도메인과 Let's Encrypt 등 공인 인증서(cert-manager ClusterIssuer)를 사용하세요.
- `3_install_kubeflow.sh` 를 다시 실행하면 Service, Gateway, 비밀번호가 기본값으로 돌아갑니다. 그 경우 4, 5 단계를 다시 실행하세요.

## 비용 관리 / 정리

```bash
./9_cleanup.sh stop     # 사용하지 않을 때 일시 중지 (VM 비용 중단, 디스크 비용은 유지)
./9_cleanup.sh start    # 재시작
./9_cleanup.sh delete   # 리소스 그룹 전체 삭제
```

## 이후 섹션 참고 (26.10 변경 사항)
- **section4 / section5**: 26.10 기본 설치는 Notebooks v1 대신 **Workspaces (Notebooks v2)** 를 사용합니다. Notebooks v1 과 Tensorboard 는 선택 설치이며 27.03 에서 제거될 예정입니다.
- **section7**: KServe 컨트롤 플레인과 Models Web App 이 `kserve` 네임스페이스로 옮겨졌습니다.
- **section8**: Pipelines 2.18 기준입니다. KFP v1 지원은 27.03 에서 제거될 예정입니다.

## 참고
- [kubeflow/community-distribution](https://github.com/kubeflow/community-distribution)
- [Release 26.10.0](https://github.com/kubeflow/community-distribution/releases/tag/26.10.0)
- [Azure/kubeflow-aks (AKS 에서 26.10.0 검증)](https://github.com/Azure/kubeflow-aks)
