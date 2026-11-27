#!/bin/bash
# =====================================================================
# [UPDATED] NVIDIA Container Toolkit (nvidia-docker2 는 deprecated)
#   - Docker 와 containerd(k8s) 모두에 nvidia 런타임을 기본값으로 등록
# =====================================================================
set -e

curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey \
  | sudo gpg --dearmor --yes -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
curl -s -L https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list \
  | sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' \
  | sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list
sudo apt-get -y update
sudo apt-get -y install nvidia-container-toolkit

# Docker 기본 설정 (로그 / 데이터 경로) - nvidia-ctk 가 이 파일에 runtime 을 병합함
sudo bash -c 'cat <<JSON > /etc/docker/daemon.json
{
    "exec-opts": ["native.cgroupdriver=systemd"],
    "log-driver": "json-file",
    "log-opts": {
        "max-size": "100m"
    },
    "data-root": "/mnt/storage/docker_data",
    "storage-driver": "overlay2"
}
JSON'

# Docker: nvidia 런타임 등록 + 기본 런타임 지정
sudo nvidia-ctk runtime configure --runtime=docker --set-as-default
sudo systemctl restart docker

# containerd(k8s): nvidia 런타임 등록 + 기본 런타임 지정
sudo nvidia-ctk runtime configure --runtime=containerd --set-as-default
sudo systemctl restart containerd

# 테스트
sudo docker run --rm --gpus all ubuntu nvidia-smi


# =====================================================================
# [OLD] Kubeflow 1.5 / k8s 1.21 기준 원본 (참고용, 주석 처리)
# =====================================================================
# #!/bin/bash
# distribution=$(. /etc/os-release;echo $ID$VERSION_ID)
# curl -s -L https://nvidia.github.io/nvidia-docker/gpgkey | sudo apt-key add -
# curl -s -L https://nvidia.github.io/nvidia-docker/$distribution/nvidia-docker.list | sudo tee /etc/apt/sources.list.d/nvidia-docker.list
# sudo apt-get -y update
# sudo apt-get -y install nvidia-docker2
# sudo systemctl restart docker
# sudo docker run --runtime nvidia nvidia/cuda:10.1-base /usr/bin/nvidia-smi
# 
# sudo bash -c 'cat <<EOF > /etc/docker/daemon.json
# {
#     "exec-opts": ["native.cgroupdriver=systemd"],
#     "log-driver": "json-file",
#     "log-opts": {
#         "max-size": "100m"
#     },
#     "data-root": "/mnt/storage/docker_data",
#     "storage-driver": "overlay2",
#     "default-runtime" : "nvidia",
#     "runtimes" : {
#         "nvidia" : {
#             "path": "/usr/bin/nvidia-container-runtime",
#             "runtimeArgs" : []
#         }
#     }
# }
# EOF'
# sudo systemctl restart docker
