# HANDOFF: Victus 16을 두 번째 GPU 노드로 붙이기

> 이 문서는 Victus 앞에 있는 **사람**과 Victus의 **에이전트**(Claude Code 등)가 함께 보는 작업 지시서입니다.
> 🧑 표시는 사람만 할 수 있는 단계입니다(관리자 권한 창, 로그인, 비밀번호 입력).
> 🤖 표시는 에이전트가 실행하고 결과를 확인해도 되는 단계입니다.
> 사용자와는 한국어로 소통합니다.

## 0. 배경

- 이 저장소는 개인용 Zero-Trust 원격 GPU 노드입니다. 전체 구조는 [README.md](README.md)를 보세요.
- **노드 1 (완료)**: `DESKTOP-6CNQT0Q` (Ryzen AI 9 365, RTX 5060 Laptop, `sm_120`)
  - WSL2 Ubuntu-24.04 → Docker → FastAPI + torch 2.11 cu128
  - `tailscale serve`로 tailnet 안에서만 노출, 작업 스케줄러로 로그인 시 자동 시작
  - 2026-12-16 휴대폰 LTE에서 접속 확인
- **노드 2 (이번 작업)**: Victus 16 (Ryzen 7 7840HS, RTX 4060 Laptop, `sm_89`, 16코어 / 32GB)
  - 이 노트북은 과거에 침해됐다가 OS를 클린 재설치했습니다. 침해 내용은 [docs/incident_forensic_report_timeline.md](docs/incident_forensic_report_timeline.md)에 있습니다.
  - cu128 빌드는 `sm_89`도 지원하므로 **코드는 그대로 씁니다. 수정하지 마세요.**

## 1. 사전 점검: 침해 흔적이 남아 있지 않은지 🤖

클린 재설치를 했더라도, 원격 접속 경로를 새로 열기 전에 한 번 확인합니다.

```powershell
Get-Service | Where-Object { $_.Name -match 'Radmin|NetBird|RustDesk|TightVNC|Mesh|sshd' } | Select Name,Status,StartType
Get-LocalUser | Select Name,Enabled
Get-NetAdapter | Select Name,InterfaceDescription,Status
```

- **통과 조건**
  - 위 서비스가 하나도 없습니다.
  - 로컬 사용자에 `qann`, `ANN`, 정체를 알 수 없는 관리자 계정이 없습니다.
  - Radmin VPN이나 정체를 알 수 없는 가상 어댑터가 없습니다.
- **하나라도 걸리면** 즉시 중단하고 사용자에게 보고합니다. 이 상태로 Tailscale에 붙이면 tailnet 전체가 위험해집니다.

## 2. 기본 설치 🧑

1. NVIDIA 드라이버를 최신 버전으로 설치합니다(GeForce 공식 사이트 또는 NVIDIA App).
2. Tailscale을 설치하고, **노드 1과 같은 계정**으로 로그인합니다.
3. 관리자 PowerShell에서 아래를 실행합니다.
   ```powershell
   wsl --install -d Ubuntu-24.04
   ```
   Ubuntu 사용자 이름과 비밀번호를 만듭니다. 재부팅하라고 하면 재부팅합니다.
4. Git이 없으면 설치합니다(`winget install Git.Git`).

## 3. WSL 네트워크 설정 🤖

`%USERPROFILE%\.wslconfig` 파일이 이미 있으면 내용을 먼저 보고 사용자에게 알립니다. 없으면 만듭니다.

```powershell
"[wsl2]`r`nnetworkingMode=mirrored`r`n" | Out-File -Encoding ascii "$env:USERPROFILE\.wslconfig"
wsl --shutdown
```

이 설정이 필요한 이유는 기본 NAT 모드에서 WSL 안의 `127.0.0.1` 포트가 Windows의 `localhost`로 넘어오지 않기 때문입니다.

**검증:** Ubuntu에서 `nvidia-smi`를 실행해 RTX 4060이 보여야 합니다.

## 4. 코드 받기와 노드 점검 🤖

```powershell
cd D:\labs          # D 드라이브가 없으면 C:\labs 등 원하는 위치로
git clone https://github.com/yuann2ai/node-lab
cd node-lab
.\setup-node.ps1
```

- 모든 항목이 `[OK]`가 될 때까지 `[TODO]` 안내를 따라 고칩니다. 사람이 해야 하는 항목이면 🧑에게 요청합니다.
- 이 스크립트는 **Victus 전용 `.token`** 을 만들고 `tailscale serve --bg 5000`을 연결합니다.
- 마지막에 `<이름> https://<주소>.ts.net <토큰>` 형식의 줄을 출력합니다. **토큰 값은 채팅이나 로그에 남기지 마세요.** 사람에게 화면에서 직접 확인하라고 안내합니다.

## 5. 배포 🤖 + 🧑

Ubuntu에서 실행합니다. 경로는 4단계에서 clone한 위치에 맞춥니다.

```bash
cd /mnt/d/labs/node-lab && bash deploy.sh
```

- 처음 실행하면 Docker 엔진과 NVIDIA Container Toolkit을 설치하면서 **sudo 비밀번호**를 묻습니다. 🧑이 직접 입력합니다.
- 이미지 빌드에 10~15분 걸립니다. torch를 포함해 약 3GB를 내려받기 때문입니다.
- **통과 조건:** 마지막 API 확인 단계에서 아래 세 응답이 모두 나와야 합니다.
  - `{"status":"online",...,"node":"<Victus 호스트명>"}`
  - `/gpu-status` 응답에 `"device_name":"NVIDIA GeForce RTX 4060 Laptop GPU"`, `"capability":"8.9"`
  - `/compute-sample` 응답에 `"tflops":...`

## 6. 자동 시작 등록 🤖

```powershell
.\install-autostart.ps1
```

**검증:** 자동 시작만으로 서버가 올라오는지 확인합니다. 열려 있는 Ubuntu 창은 닫힙니다.

```powershell
wsl --shutdown; Start-ScheduledTask -TaskName "node-lab WSL keepalive"
# 60~90초 뒤
curl.exe -s http://localhost:5000/
```

## 7. 마무리 🧑

1. https://login.tailscale.com/admin/machines 에서 Victus 기기의 `⋯` 메뉴를 열고 **Disable key expiry**를 선택합니다. 기본값으로 두면 인증 키가 180일 뒤 만료됩니다.
2. 휴대폰 Termux에서 4단계에서 출력된 줄을 노드 목록에 추가합니다.
   ```bash
   echo "victus https://<victus주소>.ts.net <victus토큰>" >> ~/.gpu-nodes
   gpu bench
   ```
   노드 두 개(`omen`, `victus`)가 모두 응답하면 완료입니다.

## 하지 말아야 할 것

- `run.ps1`(Windows에서 바로 실행하는 서버)과 컨테이너를 동시에 띄우지 마세요. mirrored 모드에서는 5000번 포트가 충돌합니다.
- 공유기 포트포워딩, `0.0.0.0` 바인딩, `tailscale funnel`처럼 공개 인터넷에 노출하는 설정은 쓰지 마세요.
- 노드 1의 토큰을 Victus에 복사하지 마세요. 토큰은 노드마다 따로 씁니다.
- Radmin, NetBird, RustDesk 같은 원격 도구를 설치하지 마세요. 원격 접근은 Tailscale만 씁니다.

## 막혔을 때

| 증상 | 조치 |
|---|---|
| WSL에서 `nvidia-smi`가 안 보임 | Windows NVIDIA 드라이버를 다시 설치한 뒤 `wsl --shutdown` |
| `deploy.sh`가 "systemd 가 꺼져 있습니다" | `/etc/wsl.conf`에 `[boot]` 아래 `systemd=true`를 넣고 `wsl --shutdown` |
| 컨테이너가 `Exited (128)`, `address already in use` | 5000번 포트를 쓰는 Windows 프로세스를 찾아 정리(`netstat -ano \| findstr :5000`)한 뒤 `docker start private_gpu_worker` |
| `docker compose down`이 `required variable GPU_API_TOKEN` 오류 | `GPU_API_TOKEN=x docker compose down` |
| `.ps1` 실행이 정책 때문에 막힘 | `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` |

그 밖의 함정은 [README.md](README.md)의 "겪은 함정" 표를 보세요.

## 완료 보고 형식

사용자(또는 노드 1의 팀장 세션)에게 아래 형식으로 보고합니다. **토큰은 빼고 씁니다.**

```
Victus 노드 결과
- 1 사전 점검: 통과 / (걸린 항목)
- 호스트명 / Tailscale 주소: ...
- /gpu-status: device_name=..., capability=..., memory_total_mb=...
- /compute-sample 4096: elapsed_ms=..., tflops=...
- 자동 시작 검증: 통과 / 실패 (내용)
- key expiry 해제: 예 / 아니오
- 특이사항: (README 함정 표에 없던 새 문제)
```

새로 겪은 함정은 README의 "겪은 함정" 표에 추가해 PR이나 커밋으로 남깁니다. 커밋과 push는 사용자가 요청할 때만 합니다.
