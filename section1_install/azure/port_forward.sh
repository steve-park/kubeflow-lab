#!/bin/bash
# =====================================================================
# 로컬 포트포워딩으로 Kubeflow 대시보드 접속
#   http://localhost:8080  (user@example.com / 12341234)
#   - localhost 는 HTTP 로도 로그인 가능. 외부 도메인으로 접속하려면 HTTPS 필요(4_expose_https.sh)
# =====================================================================
LOCAL_PORT="${LOCAL_PORT:-8080}"
echo "http://localhost:${LOCAL_PORT}  (Ctrl+C 로 종료)"
while true; do
  kubectl port-forward svc/istio-ingressgateway -n istio-system "${LOCAL_PORT}:80"
  echo "port-forward 재연결..."; sleep 2
done
