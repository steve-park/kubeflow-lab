#!/bin/bash
# =====================================================================
# [UPDATED] Kubeflow 설치 (kubeflow/community-distribution, 구 kubeflow/manifests)
#   - 기본 계정: user@example.com / 12341234  (운영 환경에서는 반드시 변경)
# =====================================================================
KUBEFLOW_VERSION="26.10.0"

if [ ! -d ~/kubeflow/manifests ]; then
  mkdir -p ~/kubeflow
  git clone -b ${KUBEFLOW_VERSION} https://github.com/kubeflow/community-distribution.git ~/kubeflow/manifests
fi
cd ~/kubeflow/manifests

# 전체 설치 (CRD 등록 순서 때문에 성공할 때까지 재시도)
while ! kustomize build example | kubectl apply --server-side --force-conflicts -f -; do
  echo "Retrying to apply resources"; sleep 20
done

# 모든 Pod 준비 확인
kubectl get pods -A

# (선택) HTTPS 적용 - 같은 폴더의 certificate.yaml / gateway.yaml
# cd - && kubectl apply -f certificate.yaml && kubectl apply -f gateway.yaml

# 접속 (HTTP: 80 / HTTPS 적용 시 443 사용)
while true; do kubectl port-forward --address="0.0.0.0" svc/istio-ingressgateway -n istio-system 8080:80; done
# while true; do kubectl port-forward --address="0.0.0.0" svc/istio-ingressgateway -n istio-system 8080:443; done


# =====================================================================
# [OLD] Kubeflow 1.5 / k8s 1.21 기준 원본 (참고용, 주석 처리)
# =====================================================================
# #!/bin/bash
# # kubectl delete deployments.apps training-operator -n kubeflow
# # kustomize build ~/kubeflow/manifests/apps/training-operator/upstream/overlays/kubeflow | kubectl apply -f -
# while true; do kubectl port-forward --address="0.0.0.0" svc/istio-ingressgateway -n istio-system 8080:443; done
