#!/bin/bash
# =====================================================================
# (선택) GPU 노드풀 추가 + NVIDIA device plugin
#   - AKS 가 GPU 노드에 NVIDIA 드라이버를 자동 설치 (로컬의 1~3 단계에 해당)
#   - device plugin 이 nvidia.com/gpu 리소스를 노출 (로컬의 GPU Operator 에 해당)
#   - 비싼 GPU 노드에 일반 Pod 가 올라가지 않도록 taint 를 건다:
#       nvidia.com/gpu=present:NoSchedule
#     GPU 를 쓰는 Pod / Workspace 에는 이 taint 에 대한 toleration 이 필요합니다.
#   - 사전에 구독의 GPU vCPU 쿼터(예: Standard NCASv3_T4 Family)를 확인하세요.
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")"
source ./env.sh

echo "== GPU 쿼터 확인 (${LOCATION})"
az vm list-usage -l "$LOCATION" --query "[?contains(name.value, 'NC')].{name:localName, used:currentValue, limit:limit}" -o table || true

if az aks nodepool show -g "$RESOURCE_GROUP" --cluster-name "$CLUSTER_NAME" -n "$GPU_POOL_NAME" -o none 2>/dev/null; then
  echo "== 노드풀 ${GPU_POOL_NAME} 가 이미 존재합니다. 생성을 건너뜁니다."
else
  echo "== GPU 노드풀 추가: ${GPU_POOL_NAME} (${GPU_VM_SIZE}, ${GPU_MIN_COUNT}~${GPU_MAX_COUNT}대)"
  az aks nodepool add \
    -g "$RESOURCE_GROUP" --cluster-name "$CLUSTER_NAME" -n "$GPU_POOL_NAME" \
    --node-vm-size "$GPU_VM_SIZE" \
    --os-sku Ubuntu \
    --node-count "$GPU_MIN_COUNT" \
    --enable-cluster-autoscaler --min-count "$GPU_MIN_COUNT" --max-count "$GPU_MAX_COUNT" \
    --node-taints "nvidia.com/gpu=present:NoSchedule" \
    --labels "nvidia.com/gpu.present=true" "accelerator=nvidia" \
    -o none
fi

echo "== NVIDIA k8s-device-plugin ${NVDP_VERSION}"
helm repo add nvdp https://nvidia.github.io/k8s-device-plugin >/dev/null 2>&1 || true
helm repo update nvdp
# chart 기본값: nvidia.com/gpu.present=true 라벨 노드에 배치, nvidia.com/gpu taint 허용
helm upgrade --install nvdp nvdp/nvidia-device-plugin \
  --version "$NVDP_VERSION" \
  -n nvidia-device-plugin --create-namespace \
  --wait

kubectl -n nvidia-device-plugin get ds,pods -o wide
echo
echo "GPU 노드 할당량 (min-count=0 이면 GPU Pod 를 띄우기 전까지 노드가 없을 수 있음):"
kubectl get nodes -l accelerator=nvidia \
  -o custom-columns='NAME:.metadata.name,GPU:.status.allocatable.nvidia\.com/gpu' || true
echo
echo "테스트: kubectl apply -f gpu-test.yaml && kubectl logs -f pod/gpu-test"
echo "        (노드가 0 대면 오토스케일로 GPU 노드가 생성되기까지 5분 이상 걸릴 수 있음)"
