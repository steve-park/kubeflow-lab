#!/bin/bash
# =====================================================================
# [UPDATED] kubeadm / kubelet / kubectl 설치
#   - apt.kubernetes.io 저장소는 폐쇄됨 -> pkgs.k8s.io 사용
#   - Kubeflow 26.10 은 k8s 1.35 ~ 1.37 에서 테스트됨
# =====================================================================
set -e
K8S_VERSION="v1.36"   # minor 버전 (pkgs.k8s.io 저장소 단위)

# swap off
sudo swapoff -a
sudo sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab

# 커널 모듈 / 네트워크 설정
cat <<CONF | sudo tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
CONF
sudo modprobe overlay
sudo modprobe br_netfilter

cat <<CONF | sudo tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
# Kubeflow 권장 값
fs.inotify.max_user_instances = 2280
fs.inotify.max_user_watches   = 1255360
CONF
sudo sysctl --system

# 저장소 등록 및 설치
sudo apt-get update && sudo apt-get install -y apt-transport-https ca-certificates curl gpg
sudo mkdir -p -m 755 /etc/apt/keyrings
curl -fsSL https://pkgs.k8s.io/core:/stable:/${K8S_VERSION}/deb/Release.key \
  | sudo gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/${K8S_VERSION}/deb/ /" \
  | sudo tee /etc/apt/sources.list.d/kubernetes.list

sudo apt-get update
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl
sudo systemctl enable --now kubelet

kubeadm version
kubelet --version
kubectl version --client


# =====================================================================
# [OLD] Kubeflow 1.5 / k8s 1.21 기준 원본 (참고용, 주석 처리)
# =====================================================================
# #!/bin/bash
# sudo swapoff -a
# sudo sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab
# 
# sudo apt-get install -y iptables arptables ebtables
# sudo apt-get update && sudo apt-get install -y apt-transport-https curl
# curl -s https://packages.cloud.google.com/apt/doc/apt-key.gpg | sudo apt-key add -
# cat <<EOF | sudo tee /etc/apt/sources.list.d/kubernetes.list
# deb https://apt.kubernetes.io/ kubernetes-xenial main
# EOF
# 
# sudo apt-get update
# sudo apt-get install -y kubelet=1.21.10-00 kubeadm=1.21.10-00 kubectl=1.21.10-00 --allow-downgrades --allow-change-held-packages
# sudo apt-mark hold kubelet kubeadm kubectl
# kubeadm version
# kubelet --version
# kubectl version --client
