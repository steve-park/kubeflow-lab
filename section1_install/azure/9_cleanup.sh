#!/bin/bash
# =====================================================================
# 정리
#   ./9_cleanup.sh stop    : 클러스터 일시 중지 (VM 비용 중단, 디스크/공인 IP 비용은 유지)
#   ./9_cleanup.sh start   : 클러스터 재시작
#   ./9_cleanup.sh delete  : 리소스 그룹 전체 삭제 (복구 불가)
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")"
source ./env.sh

case "${1:-}" in
  stop)
    az aks stop -g "$RESOURCE_GROUP" -n "$CLUSTER_NAME"
    ;;
  start)
    az aks start -g "$RESOURCE_GROUP" -n "$CLUSTER_NAME"
    az aks get-credentials -g "$RESOURCE_GROUP" -n "$CLUSTER_NAME" --overwrite-existing
    ;;
  delete)
    echo "리소스 그룹 '${RESOURCE_GROUP}' 의 모든 리소스(클러스터, 디스크, 공인 IP 등)가 삭제됩니다."
    az resource list -g "$RESOURCE_GROUP" --query "[].{name:name, type:type}" -o table || true
    read -r -p "계속하려면 리소스 그룹 이름을 입력하세요: " answer
    [ "$answer" = "$RESOURCE_GROUP" ] || { echo "취소했습니다."; exit 1; }
    az group delete -n "$RESOURCE_GROUP" --yes --no-wait
    kubectl config delete-context "$CLUSTER_NAME" 2>/dev/null || true
    echo "삭제 요청 완료 (백그라운드 진행). 확인: az group show -n ${RESOURCE_GROUP}"
    ;;
  *)
    echo "사용법: $0 {stop|start|delete}"; exit 1
    ;;
esac
