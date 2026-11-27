#!/bin/bash
# =====================================================================
# [UPDATED] NVIDIA Driver + CUDA Toolkit + cuDNN (Ubuntu 22.04 / 24.04)
#   - k8s 위의 컨테이너는 CUDA 를 이미지에 포함하므로, 호스트에는 "드라이버"만 필수.
#   - CUDA / cuDNN 은 호스트에서 직접 개발/테스트할 때만 필요 (선택).
# =====================================================================
set -e

sudo apt-get -y update

# 기존 드라이버 / CUDA 제거 (클린 설치 시)
sudo apt-get -y remove --purge '^nvidia-.*' 'cuda-.*' || true
sudo apt-get -y autoremove

# 1) NVIDIA 드라이버 - 권장 드라이버 자동 설치
sudo apt-get -y install ubuntu-drivers-common
ubuntu-drivers devices
sudo ubuntu-drivers install
# 특정 버전 지정 시: sudo apt-get -y install nvidia-driver-<버전>

# 2) (선택) CUDA Toolkit + cuDNN - NVIDIA 공식 저장소(cuda-keyring) 사용
DISTRO="ubuntu$(lsb_release -rs | tr -d .)"   # ex) ubuntu2404
ARCH="x86_64"
cd /tmp
wget -q https://developer.download.nvidia.com/compute/cuda/repos/${DISTRO}/${ARCH}/cuda-keyring_1.1-1_all.deb
sudo dpkg -i cuda-keyring_1.1-1_all.deb
sudo apt-get -y update
sudo apt-get -y install cuda-toolkit cudnn

grep -q "/usr/local/cuda/bin" ~/.bashrc || cat <<'RC' >> ~/.bashrc
export PATH=/usr/local/cuda/bin:$PATH
export LD_LIBRARY_PATH=/usr/local/cuda/lib64:$LD_LIBRARY_PATH
RC

echo "reboot 후 'nvidia-smi', 'nvcc -V' 로 확인하세요."
echo "reboot....."


# =====================================================================
# [OLD] Kubeflow 1.5 / k8s 1.21 기준 원본 (참고용, 주석 처리)
# =====================================================================
# #!/bin/bash
# sudo apt-get -y update
# sudo apt-get -y remove --purge '^nvidia-.*'
# sudo apt-get -y remove --purge 'cuda-.*'
# sudo apt-get -y install nvidia-cuda-tookit
# sudo apt-get -y install nvidia-cuda-toolkit
# nvcc -V
# whereis cuda
# mkdir ~/nvidia
# cd ~/nvidia
# CUDNN_TAR_FILE="cudnn-10.1-linux-x64-v7.6.5.32.tgz"
# wget https://developer.download.nvidia.com/compute/redist/cudnn/v7.6.5/${CUDNN_TAR_FILE}
# tar -xzvf ${CUDNN_TAR_FILE}
# 
# sudo cp cuda/include/cudnn.h /usr/lib/cuda/include/
# sudo cp cuda/lib64/libcudnn* /usr/lib/cuda/lib64/
# sudo chmod a+r /usr/lib/cuda/lib64/libcudnn*
# sudo chmod a+r /usr/lib/cuda/include/cudnn.h
# echo "export LD_LIBRARY_PATH=/usr/lib/cuda/lib64:$LD_LIBRARY_PATH" >> ~/.bashrc
# export "LD_LIBRARY_PATH=/usr/lib/cuda/include:$LD_LIBRARY_PATH" >> ~/.bashrc
# source ~/.bashrc
# ubuntu-drivers devices
# sudo apt install -y nvidia-driver-470
# echo "reboot....."
