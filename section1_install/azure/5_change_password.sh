#!/bin/bash
# =====================================================================
# 기본 사용자(user@example.com) 비밀번호 변경
#   - 공식 README 방식: bcrypt 해시를 auth/dex-passwords Secret 의 DEX_USER_PASSWORD 에 저장
#   - 해시 생성: htpasswd(macOS 기본 포함) 또는 python3 + passlib/bcrypt
# =====================================================================
set -euo pipefail

read -r -s -p "새 비밀번호: " PW1; echo
read -r -s -p "비밀번호 확인: " PW2; echo
[ "$PW1" = "$PW2" ] || { echo "비밀번호가 일치하지 않습니다."; exit 1; }
[ "${#PW1}" -ge 8 ] || { echo "8자 이상으로 지정하세요."; exit 1; }

if command -v htpasswd >/dev/null; then
  HASH="$(htpasswd -nbBC 12 "" "$PW1" | tr -d ':\n')"
elif python3 -c 'import passlib' 2>/dev/null; then
  HASH="$(PW="$PW1" python3 -c 'import os; from passlib.hash import bcrypt; print(bcrypt.using(rounds=12, ident="2y").hash(os.environ["PW"]))')"
elif python3 -c 'import bcrypt' 2>/dev/null; then
  HASH="$(PW="$PW1" python3 -c 'import os, bcrypt; print(bcrypt.hashpw(os.environ["PW"].encode(), bcrypt.gensalt(12)).decode())')"
else
  echo "htpasswd 또는 python3 passlib/bcrypt 가 필요합니다. (pip install passlib bcrypt)"; exit 1
fi
unset PW1 PW2

kubectl create secret generic dex-passwords -n auth \
  --from-literal=DEX_USER_PASSWORD="$HASH" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n auth rollout restart deployment dex
kubectl -n auth rollout status deployment dex --timeout=180s

echo "비밀번호가 변경되었습니다. (계정: user@example.com)"
echo "주의: 3_install_kubeflow.sh 를 다시 실행하면 기본 비밀번호로 돌아가므로 이 스크립트를 다시 실행하세요."
