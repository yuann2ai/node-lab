# Private Zero-Trust Remote GPU Server Architecture

이 문서는 해킹 사고에서 분석된 봇넷 C2 아키텍처(P2P 오버레이 네트워크 + 컨테이너 가상화 + 원격 GPU 연산 서빙)를 역설계하여, 안전한 **개인용 제로트러스트 원격 GPU 컴퓨팅 인프라**로 재구현하기 위한 가이드입니다.

---

## 1. 아키텍처 개요

### 공격자의 구조 (악성)
- **외부 접근:** 공유기 포트포워딩 노출, 암호 없는 로컬 관리자 계정 악용
- **네트워크 터널:** Radmin VPN / Netbird 무단 사설망 (`QuocAnYt-v`)
- **GPU 제어:** VMware DHCP 브릿지 및 숨김 백도어 프로세스
- **작업 내용:** 불법 채굴, 프록시 중계, 자원 무단 착취

### 재구성할 표준 구조 (합법 / Zero-Trust)
- **외부 접근:** 공유기 인바운드 포트 100% 차단, 강력한 비밀번호 및 SSH 키 인증
- **네트워크 터널:** **Tailscale (WireGuard 기반)** 1:1 암호화 사설 P2P 오버레이
- **GPU 가상화:** **Windows 11 WSL2 + NVIDIA Container Toolkit (Docker)**
- **작업 서빙:** **FastAPI + PyTorch/Ollama** 기반의 로컬 GPU 추론 및 개발 백엔드

---

## 2. 사전 요구사항 (Host: Windows 11)

1. 최신 NVIDIA GeForce 드라이버 설치 (DCH 정식 서명 버전)
2. WSL2(Windows Subsystem for Linux 2) 활성화
3. Tailscale 계정 및 클라이언트 설치 (호스트 PC 및 모바일/서브 노트북)

---

## 3. 단계별 환경 세팅 (WSL2 & Docker)

### 3.1 WSL2 설치 및 리눅스 환경 구성 (PowerShell 관리자 권한)
```cmd
wsl --install -d Ubuntu-24.04
```

### 3.2 WSL2 내부 Docker 엔진 및 NVIDIA Container Toolkit 설치
WSL2(Ubuntu) 터미널로 진입하여 실행합니다:

```bash
# 1. 패키지 저장소 업데이트 및 필수 도구 설치
sudo apt-get update && sudo apt-get install -y ca-certificates curl gnupg lsb-release

# 2. Docker 정식 저장소 추가 및 설치
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# 3. NVIDIA Container Toolkit 설치 (GPU 패스스루 필수 패키지)
curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey | sudo gpg --dearmor -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
curl -s -L https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list | \
  sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' | \
  sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list

sudo apt-get update
sudo apt-get install -y nvidia-container-toolkit
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker

# 4. GPU 인식 검증
docker run --rm --gpus all nvidia/cuda:12.4.1-base-ubuntu22.04 nvidia-smi
```

---

## 4. GPU 서빙 서비스 구성

### 4.1 프로젝트 디렉터리 구조
```text
my-gpu-server/
├── docker-compose.yml
├── app/
│   ├── main.py
│   └── requirements.txt
└── .env
```

### 4.2 `app/requirements.txt`
```text
fastapi==0.115.0
uvicorn[standard]==0.31.0
torch --index-url https://download.pytorch.org/whl/cu124
pydantic==2.9.2
```

### 4.3 `app/main.py` (GPU 상태 확인 및 AI 연산 API)
```python
from fastapi import FastAPI
import torch

app = FastAPI(title="Private Remote GPU Server")

@app.get("/")
def health_check():
    return {"status": "online", "mode": "Zero-Trust Private Worker"}

@app.get("/gpu-status")
def gpu_status():
    is_available = torch.cuda.is_available()
    device_name = torch.cuda.get_device_name(0) if is_available else "None"
    memory_allocated = (
        f"{torch.cuda.memory_allocated(0) / 1024**2:.2f} MB"
        if is_available else "0 MB"
    )
    return {
        "cuda_available": is_available,
        "device_name": device_name,
        "device_count": torch.cuda.device_count(),
        "current_device": torch.cuda.current_device() if is_available else None,
        "memory_allocated": memory_allocated,
    }

@app.post("/compute-sample")
def compute_tensor(matrix_size: int = 5000):
    if not torch.cuda.is_available():
        return {"error": "GPU unavailable"}
    
    # GPU 텐서 연산 벤치마크
    x = torch.randn(matrix_size, matrix_size, device="cuda")
    y = torch.matmul(x, x)
    return {
        "operation": "Matrix Multiplication",
        "matrix_size": f"{matrix_size}x{matrix_size}",
        "result_shape": list(y.shape),
        "status": "success"
    }
```

### 4.4 `docker-compose.yml` (NVIDIA 런타임 바인딩)
```yaml
services:
  gpu-worker:
    build:
      context: .
      dockerfile_inline: |
        FROM python:3.11-slim
        WORKDIR /app
        COPY app/requirements.txt .
        RUN pip install --no-cache-dir -r requirements.txt
        COPY app/ ./
        CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "5000"]
    container_name: private_gpu_worker
    restart: unless-stopped
    ports:
      - "5000:5000"
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]
```

---

## 5. Tailscale 기반 Zero-Trust 원격 접근 설정

1. **Host PC에 Tailscale 설치 및 로그인:**
   - 윈도우용 Tailscale 클라이언트를 켜고 로그인합니다.
   - 호스트에 고유한 사설 IP(예: `100.85.24.12`)가 부여됩니다.

2. **외부 클라이언트 기기 접속:**
   - 스마트폰이나 서브 노트북에 Tailscale 앱을 깔고 **동일한 계정**으로 로그인합니다.
   - 외부 브라우저 또는 curl을 통해 접속합니다:
     ```bash
     curl http://100.85.24.12:5000/gpu-status
     ```

3. **결과 검증:**
   - 공유기에 포트포워딩을 전혀 설정하지 않았음에도, 외부 카페 와이파이에서 집 노트북의 RTX GPU 연산 API가 실시간 응답합니다.

---

## 6. Antigravity Agent용 프롬프트 가이드

Antigravity IDE에서 이 문서를 열어둔 채, 오른쪽 에이전트 패널에 다음과 같이 지시하면 전체 인프라를 자동으로 구축할 수 있습니다:

> **Agent Prompt:**
> `"현재 워크스페이스의 antigravity_private_gpu_server.md 문서를 참고해서, app/main.py, requirements.txt, docker-compose.yml 파일을 생성하고, WSL2 환경에서 GPU 컨테이너를 가동할 수 있는 자동화 쉘 스크립트(deploy.sh)를 작성해 줘."`