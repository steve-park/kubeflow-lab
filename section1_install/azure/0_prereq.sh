#!/bin/bash
# =====================================================================
# 로컬(작업 PC) 사전 준비: az / kubectl / helm / kustomize / git 확인 및 설치
#   - macOS(Intel/Apple Silicon), Linux(amd64/arm64) 지원
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")"
source ./env.sh

OS="$(uname -s | tr '[:upper:]' '[:lower:]')"          # darwin / linux
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64|amd64) ARCH=amd64 ;;
  arm64|aarch64) ARCH=arm64 ;;
  *) echo "지원하지 않는 아키텍처: $ARCH"; exit 1 ;;
esac

missing=0
need() {
  if command -v "$1" >/dev/null; then
    echo "[OK]   $1 -> $(command -v "$1")"
  else
    echo "[MISS] $1 : $2"; missing=1
  fi
}

# 1) Azure CLI
need az "macOS: brew install azure-cli / Linux: curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash"
need git "git 을 설치하세요."

# 2) kubectl (az 가 있으면 az aks install-cli 로 설치)
if ! command -v kubectl >/dev/null && command -v az >/dev/null; then
  echo "kubectl 설치 (az aks install-cli)"
  sudo az aks install-cli
fi
need kubectl "az aks install-cli 로 설치하세요."

# 3) helm (GPU 노드풀 사용 시 필요)
need helm "macOS: brew install helm / Linux: https://helm.sh/docs/intro/install/"

# 4) kustomize - Kubeflow 테스트 버전으로 설치
current_kustomize="$(kustomize version 2>/dev/null || true)"
if [ "$current_kustomize" != "$KUSTOMIZE_VERSION" ]; then
  echo "kustomize ${KUSTOMIZE_VERSION} 설치 (현재: ${current_kustomize:-없음})"
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/kustomize.tar.gz" \
    "https://github.com/kubernetes-sigs/kustomize/releases/download/kustomize%2F${KUSTOMIZE_VERSION}/kustomize_${KUSTOMIZE_VERSION}_${OS}_${ARCH}.tar.gz"
  tar -xzf "$tmp/kustomize.tar.gz" -C "$tmp"
  sudo install -m 0755 "$tmp/kustomize" /usr/local/bin/kustomize
  rm -rf "$tmp"
fi
need kustomize "설치 실패"

echo
if command -v az >/dev/null; then
  az version --query '"azure-cli"' -o tsv | sed 's/^/az: /'
  # 로그인 확인
  if ! az account show >/dev/null 2>&1; then
    echo "Azure 로그인이 필요합니다 -> az login"
    az login
  fi
  az account show --query '{subscription:name, id:id, tenant:tenantId}' -o table
fi
kubectl version --client 2>/dev/null | head -1 || true
kustomize version || true
helm version --short 2>/dev/null || true

if [ "$missing" = 1 ]; then
  echo; echo "누락된 도구를 설치한 뒤 다시 실행하세요."; exit 1
fi
echo; echo "사전 준비 완료."
