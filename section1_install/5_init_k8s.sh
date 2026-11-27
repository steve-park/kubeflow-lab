#!/bin/bash
# =====================================================================
# [UPDATED] 클러스터 초기화 + CNI(Cilium) + GPU Operator + StorageClass + kustomize
# =====================================================================
set -e
POD_CIDR="10.217.0.0/16"
KUSTOMIZE_VERSION="v5.8.1"   # Kubeflow 26.10 CI 기준

# init k8s
sudo kubeadm init --pod-network-cidr=${POD_CIDR}

mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config

kubectl cluster-info

# 단일 노드: control-plane 에도 Pod 스케줄링 허용 (master -> control-plane 으로 이름 변경됨)
kubectl taint nodes --all node-role.kubernetes.io/control-plane- || true

# helm
if ! command -v helm >/dev/null; then
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

# CNI - Cilium (cilium CLI 사용)
if ! command -v cilium >/dev/null; then
  CILIUM_CLI_VERSION=$(curl -s https://raw.githubusercontent.com/cilium/cilium-cli/main/stable.txt)
  curl -L --fail --remote-name-all https://github.com/cilium/cilium-cli/releases/download/${CILIUM_CLI_VERSION}/cilium-linux-amd64.tar.gz
  sudo tar xzvf cilium-linux-amd64.tar.gz -C /usr/local/bin
  rm cilium-linux-amd64.tar.gz
fi
cilium install --set ipam.operator.clusterPoolIPv4PodCIDRList=${POD_CIDR}
cilium status --wait

# GPU - NVIDIA GPU Operator (device plugin, GPU feature discovery 등 포함)
#   드라이버 / container toolkit 은 호스트에 이미 설치했으므로 비활성화
helm repo add nvidia https://helm.ngc.nvidia.com/nvidia && helm repo update
helm upgrade --install gpu-operator nvidia/gpu-operator \
  -n gpu-operator --create-namespace \
  --set driver.enabled=false \
  --set toolkit.enabled=false

#test GPU
kubectl -n gpu-operator get pods
kubectl get nodes -o jsonpath='{.items[*].status.allocatable.nvidia\.com/gpu}'; echo

# default storageclass
kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/master/deploy/local-path-storage.yaml
kubectl patch storageclass local-path -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
kubectl get sc

# install kustomize
if ! command -v kustomize >/dev/null; then
  echo "kustomize"
  curl -L -o kustomize.tar.gz "https://github.com/kubernetes-sigs/kustomize/releases/download/kustomize%2F${KUSTOMIZE_VERSION}/kustomize_${KUSTOMIZE_VERSION}_linux_amd64.tar.gz"
  tar -xzf kustomize.tar.gz && rm kustomize.tar.gz
  sudo install -m 0755 kustomize /usr/local/bin/kustomize && rm kustomize
fi
kustomize version

# autocomplete k8s
shellname=`echo $SHELL | rev | cut -d '/' -f1 | rev`
shellconf=`echo ~/.\${shellname}rc`

if ! grep -q "kubectl completion" $shellconf; then
  echo 'install autocomplete k8s'
  sudo apt-get install bash-completion -y
  echo 'source <(kubectl completion '$shellname')' >>$shellconf
  echo 'alias k=kubectl' >>$shellconf
  echo 'complete -o default -F __start_kubectl k' >>$shellconf
fi
$SHELL


# =====================================================================
# [OLD] Kubeflow 1.5 / k8s 1.21 기준 원본 (참고용, 주석 처리)
# =====================================================================
# #!/bin/bash
# # init k8s
# sudo kubeadm init --pod-network-cidr=10.217.0.0/16
# 
# mkdir -p $HOME/.kube
# sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
# sudo chown $(id -u):$(id -g) $HOME/.kube/config
# 
# 
# kubectl cluster-info
# 
# # CNI
# kubectl create -f https://raw.githubusercontent.com/cilium/cilium/v1.6/install/kubernetes/quick-install.yaml
# kubectl get pods -n kube-system --selector=k8s-app=cilium
# 
# kubectl taint nodes --all node-role.kubernetes.io/master-
# kubectl apply -f https://raw.githubusercontent.com/NVIDIA/k8s-device-plugin/1.0.0-beta6/nvidia-device-plugin.yml
# 
# 
# #test GPU
# kubectl -n kube-system get pod -l name=nvidia-device-plugin-ds
# kubectl -n kube-system logs  -l name=nvidia-device-plugin-ds
# 
# # default storageclass
# kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/master/deploy/local-path-storage.yaml
# kubectl get storageclass
# kubectl patch storageclass local-path -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
# kubectl get sc
# 
# # install kusomize 
# # 
# if [ ! -f /usr/local/bin/kusomize ]
#   then
#     echo "kustomize"
#     wget https://github.com/kubernetes-sigs/kustomize/releases/download/v3.2.0/kustomize_3.2.0_linux_amd64
#     mv ./kustomize_3.2.0_linux_amd64 kustomize
#     sudo chmod 777 kustomize
#     sudo mv kustomize /usr/local/bin/kustomize
# fi
# 
# 
# # autocomplete k8s
# shellname=`echo $SHELL | rev | cut -d '/' -f1 | rev`
# shellconf=`echo ~/.\${shellname}rc`
# grep -n "kubectl completion" $shellconf
# 
# if [ $? = 1 ]
#   then
#     echo 'install autocomplete k8s'
#     sudo apt-get install bash-completion -y
#     echo 'source <(kubectl completion '$shellname')' >>$shellconf
#     echo 'alias k=kubectl' >>$shellconf
#     echo 'complete -F __start_kubectl k' >>$shellconf
# fi
# $SHELL
