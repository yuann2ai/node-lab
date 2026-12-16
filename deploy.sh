#!/usr/bin/env bash
# WSL2(Ubuntu) 안에서 실행: Docker 엔진 + NVIDIA Container Toolkit 설치(없을 때만) 후 GPU 워커 기동.
# 사용법: cd /mnt/d/labs/free-lab/gpu-server-poc && bash deploy.sh
set -euo pipefail
cd "$(dirname "$0")"

log() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }

# 0. 전제 확인
grep -qi microsoft /proc/version || { echo "WSL2 안에서 실행하세요."; exit 1; }
[ -d /run/systemd/system ] || { echo "systemd 가 꺼져 있습니다. /etc/wsl.conf 에 [boot] systemd=true 후 'wsl --shutdown'."; exit 1; }
command -v nvidia-smi >/dev/null || { echo "WSL 에서 nvidia-smi 가 안 보입니다. Windows NVIDIA 드라이버를 확인하세요."; exit 1; }
[ -f .token ] || { echo ".token 파일이 없습니다."; exit 1; }

# 1. Docker 엔진
if ! command -v docker >/dev/null; then
  log "Docker 엔진 설치"
  sudo apt-get update
  sudo apt-get install -y ca-certificates curl gnupg
  sudo install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  . /etc/os-release
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  sudo apt-get update
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  sudo usermod -aG docker "$USER"
fi

# 2. NVIDIA Container Toolkit
if ! command -v nvidia-ctk >/dev/null; then
  log "NVIDIA Container Toolkit 설치"
  curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey \
    | sudo gpg --dearmor --yes -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
  curl -fsSL https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list \
    | sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' \
    | sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list >/dev/null
  sudo apt-get update
  sudo apt-get install -y nvidia-container-toolkit
  sudo nvidia-ctk runtime configure --runtime=docker
  sudo systemctl restart docker
fi

# docker 그룹이 현재 셸에 이미 적용됐으면 sudo 없이, 아니면 sudo 로 실행한다.
if id -nG | grep -qw docker; then DOCKER="docker"; else DOCKER="sudo --preserve-env=GPU_API_TOKEN,NODE_NAME docker"; fi

# 3. 컨테이너 GPU 패스스루 검증
log "컨테이너 GPU 검증"
$DOCKER run --rm --gpus all nvidia/cuda:12.8.1-base-ubuntu24.04 nvidia-smi --query-gpu=name,driver_version --format=csv

# 4. 빌드 및 기동
log "GPU 워커 빌드/기동"
export GPU_API_TOKEN="$(tr -d '\r\n' < .token)"
export NODE_NAME="${NODE_NAME:-$(hostname)}"
$DOCKER compose up -d --build

# 5. 헬스 체크
log "API 확인"
for _ in $(seq 1 60); do curl -fs http://127.0.0.1:5000/ >/dev/null && break; sleep 2; done
curl -fs http://127.0.0.1:5000/ && echo
curl -fs -H "Authorization: Bearer ${GPU_API_TOKEN}" http://127.0.0.1:5000/gpu-status && echo
curl -fs -X POST -H "Authorization: Bearer ${GPU_API_TOKEN}" "http://127.0.0.1:5000/compute-sample?matrix_size=4096" && echo
log "완료. Windows 에서 http://localhost:5000/ 이 열리면 기존 'tailscale serve --bg 5000' 이 그대로 컨테이너로 연결됩니다."
