# 새 GPU 노드 붙이기 (예: Victus 16, RTX 4060)

이미지는 torch cu128 빌드라서 RTX 40(sm_89)과 RTX 50(sm_120)에서 모두 동작한다. 노드마다 코드를 바꿀 필요는 없다.

## 1. 기존 노드(omen)에서 묶음 보내기
```powershell
.\pack-node.ps1 -Send <victus의 tailscale 기기명>   # Taildrop 으로 전송
```
Victus 에서 받은 zip 을 원하는 폴더에 풀기 (예: `D:\labs\node-lab`).

## 2. Victus (Windows)
1. NVIDIA 드라이버 최신 설치
2. Tailscale 설치, **같은 계정**으로 로그인
3. 관리자 PowerShell: `wsl --install -d Ubuntu-24.04` (Ubuntu 사용자 생성)
4. 압축 푼 폴더에서 `.\setup-node.ps1` → 모든 항목이 [OK] 가 될 때까지 반복
   - 노드마다 **자기 전용 `.token`** 을 만든다 (한 노드 토큰이 새도 다른 노드는 안전).

## 3. Victus (Ubuntu)
```bash
cd /mnt/<드라이브>/<경로>/node-lab && bash deploy.sh
```
그다음 Windows PowerShell 에서 `.\install-autostart.ps1` (로그인 시 자동 기동).

## 4. 클라이언트(Termux 등)
`~/.gpu-nodes` 에 setup-node.ps1 이 출력한 줄을 추가하고:
```bash
chmod 600 ~/.gpu-nodes
bash check-nodes.sh bench
```
