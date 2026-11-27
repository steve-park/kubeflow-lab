#!/bin/bash
# =====================================================================
# (선택) Azure Load Balancer + HTTPS 로 Kubeflow 외부 공개
#   - Kubeflow 는 localhost 가 아닌 도메인에서는 HTTP 로그인을 지원하지 않으므로 HTTPS 필수
#   - istio-ingressgateway 를 LoadBalancer 로 바꾸고 Azure DNS 라벨 부여
#       -> https://<DNS_LABEL>.<LOCATION>.cloudapp.azure.com
#   - 인증서: Kubeflow 에 포함된 ClusterIssuer 'kubeflow-self-signing-issuer' (자체 서명)
#       -> 브라우저 경고가 뜹니다. 실습용. 운영 환경은 본인 도메인 + 공인 인증서 사용.
#   - 기본 계정 비밀번호가 공개되어 있으므로 ALLOWED_CIDR 로 접근 IP 를 제한하고
#     5_change_password.sh 로 비밀번호를 꼭 바꾸세요.
#   - 주의: 3_install_kubeflow.sh 를 다시 실행하면 Service / Gateway 가 기본값으로 돌아갑니다.
#           그 경우 이 스크립트를 다시 실행하세요.
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")"
source ./env.sh

if [ -z "$DNS_LABEL" ]; then
  DNS_LABEL="${CLUSTER_NAME}-$(az account show --query id -o tsv | cut -c1-6)"
fi
DNS_LABEL="$(echo "$DNS_LABEL" | tr '[:upper:]' '[:lower:]')"
FQDN="${DNS_LABEL}.${LOCATION}.cloudapp.azure.com"

if [ -z "$ALLOWED_CIDR" ]; then
  MY_IP="$(curl -fsS https://api.ipify.org)"
  ALLOWED_CIDR="${MY_IP}/32"
fi
echo "== FQDN: https://${FQDN}"
echo "== 허용 CIDR: ${ALLOWED_CIDR}  (모두 허용하려면 ALLOWED_CIDR=0.0.0.0/0 - 비권장)"

kubectl get clusterissuer kubeflow-self-signing-issuer >/dev/null \
  || { echo "ClusterIssuer 'kubeflow-self-signing-issuer' 가 없습니다. Kubeflow 설치를 먼저 확인하세요."; exit 1; }

# 1) 인증서 (cert-manager 가 istio-system 에 Secret 생성)
cat <<YAML | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: kubeflow-ingressgateway-certs
  namespace: istio-system
spec:
  commonName: ${FQDN}
  dnsNames:
  - ${FQDN}
  issuerRef:
    kind: ClusterIssuer
    name: kubeflow-self-signing-issuer
  secretName: kubeflow-ingressgateway-certs
YAML
kubectl wait certificate/kubeflow-ingressgateway-certs -n istio-system --for=condition=Ready --timeout=120s

# 2) Gateway: HTTP -> HTTPS 리다이렉트 + 443 TLS (../gateway.yaml 과 동일 구성)
cat <<'YAML' | kubectl apply -f -
apiVersion: networking.istio.io/v1
kind: Gateway
metadata:
  name: kubeflow-gateway
  namespace: kubeflow
spec:
  selector:
    istio: ingressgateway
  servers:
  - hosts:
    - "*"
    port:
      name: http
      number: 80
      protocol: HTTP
    tls:
      httpsRedirect: true
  - hosts:
    - "*"
    port:
      name: https
      number: 443
      protocol: HTTPS
    tls:
      mode: SIMPLE
      credentialName: kubeflow-ingressgateway-certs
YAML

# 3) istio-ingressgateway -> Azure LoadBalancer + DNS 라벨 + 접근 IP 제한
kubectl -n istio-system annotate svc istio-ingressgateway --overwrite \
  "service.beta.kubernetes.io/azure-dns-label-name=${DNS_LABEL}" \
  "service.beta.kubernetes.io/port_80_health-probe_protocol=tcp" \
  "service.beta.kubernetes.io/port_443_health-probe_protocol=tcp"
kubectl -n istio-system patch svc istio-ingressgateway --type merge -p "{
  \"spec\": {
    \"type\": \"LoadBalancer\",
    \"loadBalancerSourceRanges\": [\"${ALLOWED_CIDR}\"]
  }
}"

echo "== 공인 IP 할당 대기"
for _ in $(seq 1 60); do
  IP="$(kubectl -n istio-system get svc istio-ingressgateway -o jsonpath='{.status.loadBalancer.ingress[0].ip}')"
  [ -n "$IP" ] && break
  sleep 5
done
[ -n "${IP:-}" ] || { echo "공인 IP 를 받지 못했습니다. 'kubectl -n istio-system describe svc istio-ingressgateway' 확인"; exit 1; }

echo
echo "완료: https://${FQDN}   (IP ${IP})"
echo "  - 자체 서명 인증서라 브라우저 경고가 표시됩니다. (실습용)"
echo "  - DNS 전파에 1~2분 걸릴 수 있습니다."
echo "  - 되돌리기: kubectl -n istio-system patch svc istio-ingressgateway --type merge -p '{\"spec\":{\"type\":\"ClusterIP\",\"loadBalancerSourceRanges\":null}}'"
