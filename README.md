# node-lab — 개인용 Zero-Trust 원격 GPU 노드

집 노트북의 GPU를 **포트포워딩 없이** 내 기기(휴대폰, 다른 노트북)에서만 쓰는 PoC입니다.
침해 사고에서 분석한 봇넷 구조(P2P 오버레이 + 가상화 + 원격 GPU)를 합법적인 개인 인프라로 다시 만들었습니다.
배경은 [`docs/`](docs/)에 있습니다.

```
휴대폰(LTE) ──Tailscale──▶ Windows `tailscale serve` (tailnet 전용 HTTPS) ──▶ 127.0.0.1:5000
                                                                              │ WSL2 mirrored
                                                                              ▼
                                                  WSL2 Ubuntu ▶ Docker ▶ FastAPI + PyTorch ▶ GPU
```

## 보안 원칙
- 공유기 인바운드는 0개입니다. 바깥에서는 Tailscale(WireGuard) tailnet 안에서만 접근합니다.
- 서버는 `127.0.0.1`에만 바인딩합니다. LAN에도 노출하지 않고, 외부 공개는 `tailscale serve`로만 합니다.
- API는 Bearer 토큰으로 보호합니다(`.token`, git 제외). 토큰은 노드마다 따로 씁니다.
- 컨테이너는 root가 아닌 사용자로 돌고, read-only 파일시스템, `cap_drop: ALL`, `no-new-privileges`를 적용합니다.
- `matrix_size` 같은 입력에는 상한을 둡니다. 호출 한 번으로 VRAM을 고갈시키지 못하게 하기 위해서입니다.

## API
| 메서드 | 경로 | 인증 | 설명 |
|---|---|---|---|
| GET | `/` | - | 헬스 체크 (`node` 포함) |
| GET | `/gpu-status` | Bearer | GPU 이름, 연산 능력, VRAM |
| POST | `/compute-sample?matrix_size=4096` | Bearer | fp32 행렬곱 벤치 (최대 8192) |

## 빠른 시작

### A. Windows에서 바로 실행 (가장 빠른 확인)
```powershell
uv sync
python -c "import secrets;print(secrets.token_urlsafe(32))" | Out-File -Encoding ascii -NoNewline .token
.\run.ps1
tailscale serve --bg 5000
```

### B. WSL2 + Docker (권장)
```powershell
# 관리자 PowerShell (최초 1회)
wsl --install -d Ubuntu-24.04
# %USERPROFILE%\.wslconfig
#   [wsl2]
#   networkingMode=mirrored
```
```bash
# Ubuntu
cd /mnt/<드라이브>/<경로>/node-lab && bash deploy.sh
```
`deploy.sh`는 Docker 엔진과 NVIDIA Container Toolkit을 설치하고(없을 때만), GPU 패스스루를 확인한 뒤 컨테이너를 빌드해 띄우고 API를 호출해 봅니다.

로그인할 때 자동으로 시작하게 하려면 PowerShell에서 실행합니다(관리자 권한 불필요).
```powershell
.\install-autostart.ps1      # 해제: .\install-autostart.ps1 -Uninstall
```
작업 스케줄러에 `node-lab WSL keepalive` 작업이 등록됩니다. 로그인하면 창 없이 WSL을 켜 두고, Docker가 컨테이너를 자동으로 올립니다.

컨테이너를 내릴 때는 토큰 변수가 필요합니다. compose 파일에서 이 변수가 필수이기 때문입니다.
```bash
GPU_API_TOKEN=x docker compose down
```

### 클라이언트 확인 (Termux 등)
```bash
T=<토큰>; H=https://<노드>.<tailnet>.ts.net
curl -H "Authorization: Bearer $T" $H/gpu-status
```
노드가 여러 대면 [`check-nodes.sh`](check-nodes.sh)를 쓰고, 새 노드를 붙일 때는 [`NODE-SETUP.md`](NODE-SETUP.md)를 따릅니다. Victus 작업 지시서는 [`HANDOFF-victus.md`](HANDOFF-victus.md)입니다.

## 겪은 함정
| 증상 | 원인 / 해결 |
|---|---|
| RTX 50 시리즈에서 GPU 연산 실패 | Blackwell(`sm_120`)은 **CUDA 12.8 이상** torch 빌드가 필요합니다. 원 가이드의 `cu124`로는 안 됩니다. `pyproject.toml`에서 cu128 인덱스를 지정했고, cu128은 RTX 40(`sm_89`)도 지원합니다. |
| `requirements.txt`의 `torch --index-url ...` 줄 | pip가 받아들이지 않는 형식입니다. uv의 `[tool.uv.sources]`로 대신했습니다. |
| 컨테이너는 떴는데 Windows `localhost:5000`이 안 열림 | WSL2 NAT 모드에서는 WSL 안 `127.0.0.1`에 연 포트가 Windows로 넘어오지 않습니다. `.wslconfig`에 `networkingMode=mirrored`를 넣으면 해결됩니다. |
| WSL을 다시 켠 뒤 컨테이너가 `Exited (128)`, `address already in use` | mirrored 모드에서는 Windows와 WSL이 포트를 함께 씁니다. A(`run.ps1`)와 B를 동시에 켜지 마세요. |
| `docker build`가 아주 느림 | `.venv`(약 3GB)가 빌드 컨텍스트에 들어가서입니다. `.dockerignore`로 제외합니다. |
| PowerShell 5.1에서 `.ps1`의 한글이 깨짐 | BOM 없는 UTF-8 파일이라서입니다. `.ps1` 파일은 UTF-8 BOM으로 저장합니다. |
| WSL 터미널을 닫으면 서버가 내려감 | WSL은 Windows가 켜질 때 자동으로 시작되지 않습니다. `install-autostart.ps1`을 실행하세요. `conhost --headless`로 `wsl --exec sleep infinity`를 붙잡아 두어 배포판이 유휴 종료되지 않습니다. |
| WSL을 끈 상태에서 시작하면 API 응답까지 1분 넘게 걸림 | 정상입니다. WSL 부팅, Docker 기동, 컨테이너 안의 torch import 순서로 진행되며, 실측 60~90초였습니다. |
| `docker compose down`이 `required variable GPU_API_TOKEN` 오류 | compose에서 토큰을 필수로 지정했기 때문입니다. `GPU_API_TOKEN=x docker compose down`으로 내립니다. |
| `setup-node.ps1`이 `.token`을 `[OK]`라고 했는데 파일이 비어 있음 | Windows의 `python`이 Microsoft Store 바로가기(`WindowsApps\python.exe`)뿐이면 토큰 생성이 실패하고 빈 파일만 남습니다. 스크립트를 실행하기 전에 PowerShell로 직접 만듭니다: `$b=New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); [IO.File]::WriteAllText("$PWD\.token", [Convert]::ToBase64String($b).TrimEnd('=').Replace('+','-').Replace('/','_'))` (2026-12-19 Victus). |
| `setup-node.ps1` 마지막 안내의 `cd` 경로가 빈칸 | `wsl wslpath -a "$PWD"`가 빈 값을 돌려줍니다. 경로는 직접 바꿔 씁니다. 예: `D:\labs\node-lab`이면 `/mnt/d/labs/node-lab`. |
| WSL 설치 후 "가상화가 활성화되지 않아 WSL2를 시작할 수 없음" | `wsl --install`이 가상 머신 플랫폼을 켰더라도 재부팅해야 적용됩니다. 재부팅 후 `wsl --install -d Ubuntu-24.04`를 다시 실행합니다. |
| 드라이버가 CUDA 12.8보다 낮음 (566.43 = CUDA 12.7) | Victus(RTX 4060)에서는 cu128 torch와 `nvidia/cuda:12.8.1` 검증 컨테이너가 모두 정상으로 동작했습니다. 드라이버를 올려야 한다면 nvlog 과다 기록 버그가 있는 621.14·621.24는 피합니다. |

## 검증 기록
- 2026-12-16, RTX 5060 Laptop(`sm_120`), 드라이버 610.91, torch 2.11.0+cu128
  - Windows에서 바로 실행: 휴대폰 LTE → Tailscale → `/gpu-status`, `/compute-sample` 성공
  - WSL2 + Docker: 같은 경로 성공. PC를 재부팅한 뒤에도 컨테이너가 자동으로 떴습니다(`restart: unless-stopped`).
  - 자동 시작: `wsl --shutdown` 후 작업 스케줄러 작업만으로 터미널 창 없이 API가 올라오고 유지되는 것을 확인했습니다.
