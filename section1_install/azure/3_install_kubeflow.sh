#!/bin/bash
# =====================================================================
# Kubeflow 26.10 설치 (kubeflow/community-distribution)
#   - 로컬 설치(../kubeflow.sh)와 같은 방식: kustomize build example | kubectl apply
#   - 기본 계정: user@example.com / 12341234  -> 5_change_password.sh 로 변경 권장
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")"
source ./env.sh

echo "== 대상 클러스터: $(kubectl config current-context)"
kubectl get nodes

if [ ! -d "$KUBEFLOW_DIR" ]; then
  mkdir -p "$(dirname "$KUBEFLOW_DIR")"
  git clone --depth 1 -b "$KUBEFLOW_REF" https://github.com/kubeflow/community-distribution.git "$KUBEFLOW_DIR"
fi
cd "$KUBEFLOW_DIR"
echo "== manifests: $KUBEFLOW_DIR ($(git describe --tags --always 2>/dev/null || echo "$KUBEFLOW_REF"))"

# 전체 설치 (CRD / webhook 준비 순서 때문에 성공할 때까지 재시도)
try=0
until kustomize build example | kubectl apply --server-side --force-conflicts -f -; do
  try=$((try + 1))
  if [ "$try" -ge 30 ]; then echo "30회 재시도 후에도 실패했습니다."; exit 1; fi
  echo "Retrying to apply resources ($try/30)"; sleep 20
done

# Pod 준비 대기 (Job 으로 완료된 Pod 는 제외)
echo "== Pod 준비 대기 (최대 약 20분)"
for ns in cert-manager istio-system auth oauth2-proxy knative-serving kserve kubeflow kubeflow-user-example-com; do
  if kubectl get ns "$ns" >/dev/null 2>&1; then
    echo "-- $ns"
    kubectl wait pods --all -n "$ns" \
      --field-selector=status.phase!=Succeeded \
      --for=condition=Ready --timeout=1200s || echo "   $ns 에 아직 준비되지 않은 Pod 가 있습니다. 'kubectl get pods -n $ns' 로 확인하세요."
  fi
done

kubectl get pods -A | grep -vE 'Running|Completed' || echo "모든 Pod 가 Running/Completed 상태입니다."
echo
echo "접속 방법"
echo "  1) 로컬 포트포워딩(가장 간단):  ./port_forward.sh  ->  http://localhost:8080"
echo "  2) 외부 HTTPS 공개:            ./4_expose_https.sh"
