#!/bin/bash
# =====================================================================
# AKS + Kubeflow 26.10 공통 설정
#   - 모든 스크립트가 이 파일을 source 합니다.
#   - 값은 환경변수로 덮어쓸 수 있습니다. 예) LOCATION=japaneast ./1_create_aks.sh
# =====================================================================

# --- Azure 리소스 ---
: "${SUBSCRIPTION_ID:=}"                    # 비워두면 현재 'az account' 의 기본 구독 사용
: "${RESOURCE_GROUP:=rg-kubeflow-lab}"
: "${LOCATION:=koreacentral}"
: "${CLUSTER_NAME:=aks-kubeflow-lab}"

# --- 클러스터 ---
: "${K8S_VERSION:=1.36}"                    # Kubeflow 26.10 은 k8s 1.35 ~ 1.37 에서 테스트됨
: "${SYSTEM_VM_SIZE:=Standard_D8s_v5}"      # 8 vCPU / 32GB (Kubeflow 권장: 전체 8코어, 16GB 이상)
: "${SYSTEM_NODE_COUNT:=2}"
: "${SYSTEM_MIN_COUNT:=2}"
: "${SYSTEM_MAX_COUNT:=4}"
: "${OS_DISK_SIZE_GB:=128}"

# --- GPU 노드풀 (선택: 2_add_gpu_nodepool.sh) ---
: "${GPU_POOL_NAME:=gpu}"
: "${GPU_VM_SIZE:=Standard_NC4as_T4_v3}"    # T4 1장. 구독의 GPU 쿼터를 먼저 확인하세요.
: "${GPU_MIN_COUNT:=0}"                     # 0 이면 GPU Pod 가 없을 때 노드가 0 대로 줄어 비용 절감
: "${GPU_MAX_COUNT:=1}"
: "${NVDP_VERSION:=0.17.1}"                 # NVIDIA k8s-device-plugin Helm chart 버전

# --- Kubeflow ---
: "${KUBEFLOW_REF:=26.10.0}"                # 태그. 대시보드 버전 표시 버그 수정본이 필요하면 release-26.10
: "${KUBEFLOW_DIR:=$HOME/kubeflow/manifests-${KUBEFLOW_REF}}"
: "${KUSTOMIZE_VERSION:=v5.8.1}"            # Kubeflow 26.10 CI 기준

# --- 외부 노출 (4_expose_https.sh) ---
: "${DNS_LABEL:=}"                          # 비워두면 <CLUSTER_NAME>-<구독ID 앞 6자리> 로 자동 생성
: "${ALLOWED_CIDR:=}"                       # 비워두면 현재 공인 IP/32 만 허용

export SUBSCRIPTION_ID RESOURCE_GROUP LOCATION CLUSTER_NAME K8S_VERSION \
  SYSTEM_VM_SIZE SYSTEM_NODE_COUNT SYSTEM_MIN_COUNT SYSTEM_MAX_COUNT OS_DISK_SIZE_GB \
  GPU_POOL_NAME GPU_VM_SIZE GPU_MIN_COUNT GPU_MAX_COUNT NVDP_VERSION \
  KUBEFLOW_REF KUBEFLOW_DIR KUSTOMIZE_VERSION DNS_LABEL ALLOWED_CIDR

if [ -n "$SUBSCRIPTION_ID" ] && command -v az >/dev/null; then
  az account set --subscription "$SUBSCRIPTION_ID"
fi
