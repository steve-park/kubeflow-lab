#!/bin/bash
# =====================================================================
# AKS 클러스터 생성
#   - Azure CNI Overlay (Istio CNI 와 충돌 없음. Azure CNI powered by Cilium 은 Istio 용 추가 설정이 필요해 사용하지 않음)
#   - 시스템 노드풀: Standard_D8s_v5 x 2 (오토스케일 2~4)
#   - 노드 sysctl: fs.inotify.max_user_watches 상향 (Kubeflow 권장)
#   - 기본 StorageClass: AKS 제공 'default' (Azure Disk, managed-csi) 를 그대로 사용
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")"
source ./env.sh

echo "== 사용 가능한 Kubernetes 버전 (${LOCATION})"
az aks get-versions -l "$LOCATION" --query "values[].{version:version, support:capabilities.supportPlan[0]}" -o table || true
if ! az aks get-versions -l "$LOCATION" --query "values[].version" -o tsv | grep -qx "$K8S_VERSION"; then
  echo "경고: K8S_VERSION=${K8S_VERSION} 이 ${LOCATION} 에서 지원되지 않을 수 있습니다. 위 목록을 확인하세요."
fi

echo "== 리소스 그룹: ${RESOURCE_GROUP} (${LOCATION})"
az group create -n "$RESOURCE_GROUP" -l "$LOCATION" -o none

# 노드 커널 파라미터 (AKS custom node configuration)
LINUX_OS_CONFIG="$(mktemp)"
cat > "$LINUX_OS_CONFIG" <<'JSON'
{
  "sysctls": {
    "fsInotifyMaxUserWatches": 1255360
  }
}
JSON

if az aks show -g "$RESOURCE_GROUP" -n "$CLUSTER_NAME" -o none 2>/dev/null; then
  echo "== 클러스터 ${CLUSTER_NAME} 가 이미 존재합니다. 생성을 건너뜁니다."
else
  echo "== AKS 생성: ${CLUSTER_NAME} (k8s ${K8S_VERSION}) - 약 5~10분 소요"
  az aks create \
    -g "$RESOURCE_GROUP" -n "$CLUSTER_NAME" -l "$LOCATION" \
    --kubernetes-version "$K8S_VERSION" \
    --tier free \
    --nodepool-name system \
    --node-vm-size "$SYSTEM_VM_SIZE" \
    --node-count "$SYSTEM_NODE_COUNT" \
    --enable-cluster-autoscaler --min-count "$SYSTEM_MIN_COUNT" --max-count "$SYSTEM_MAX_COUNT" \
    --node-osdisk-size "$OS_DISK_SIZE_GB" \
    --os-sku Ubuntu \
    --linux-os-config "$LINUX_OS_CONFIG" \
    --network-plugin azure --network-plugin-mode overlay \
    --pod-cidr 192.168.0.0/16 \
    --enable-managed-identity \
    --generate-ssh-keys \
    -o none
fi
rm -f "$LINUX_OS_CONFIG"

echo "== kubeconfig 가져오기"
az aks get-credentials -g "$RESOURCE_GROUP" -n "$CLUSTER_NAME" --overwrite-existing

kubectl get nodes -o wide
kubectl get storageclass
echo
echo "다음 단계: (GPU 필요 시) ./2_add_gpu_nodepool.sh  ->  ./3_install_kubeflow.sh"
