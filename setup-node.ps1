# 새 GPU 노드(Windows) 사전 점검 + tailscale serve 연결. 관리자 권한 없이 실행 가능한 부분만 한다.
# 사용: 압축을 푼 폴더에서 .\setup-node.ps1
$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot
$ts = "C:\Program Files\Tailscale\tailscale.exe"
$ok = $true
function Check($name, $cond, $hint) {
    if ($cond) { Write-Host "[OK]   $name" -ForegroundColor Green }
    else { Write-Host "[TODO] $name -> $hint" -ForegroundColor Yellow; $script:ok = $false }
}

$gpu = (nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>$null)
Check "NVIDIA 드라이버 ($gpu)" ([bool]$gpu) "NVIDIA 공식 드라이버 설치"

$tsOk = (Test-Path $ts) -and ((& $ts status 2>&1 | Out-String) -notmatch "stopped|Logged out|NeedsLogin")
Check "Tailscale 로그인" $tsOk "Tailscale 설치 후 'tailscale up' (기존 노드와 같은 계정)"

$env:WSL_UTF8 = 1
$distros = (wsl -l -q 2>$null | Out-String)
Check "WSL2 + Ubuntu" ($distros -match "Ubuntu") "관리자 PowerShell: wsl --install -d Ubuntu-24.04"

if (-not (Test-Path .token)) {
    python -c "import secrets;print(secrets.token_urlsafe(32))" | Out-File -Encoding ascii -NoNewline .token
    Write-Host "[NEW]  이 노드 전용 .token 생성" -ForegroundColor Cyan
}
Check ".token" (Test-Path .token) "python 이 없으면 아무 32자 이상 임의 문자열로 .token 작성"

if ($tsOk) {
    & $ts serve --bg 5000 | Out-Null
    $dns = ((& $ts status --json | ConvertFrom-Json).Self.DNSName).TrimEnd(".")
    Write-Host "[OK]   tailscale serve -> https://$dns" -ForegroundColor Green
}

if ($ok) {
    Write-Host "`n다음: Ubuntu 에서  cd $((wsl wslpath -a "$PWD" 2>$null)) && bash deploy.sh"
    Write-Host "클라이언트 nodes 파일에 추가할 줄:"
    Write-Host "  $env:COMPUTERNAME https://$dns $(Get-Content .token -Raw)"
}
