# 다른 노드(예: Victus)로 옮길 배포 묶음을 만든다. .venv / .token 은 빼고 묶는다.
# 사용: .\pack-node.ps1            -> node-lab.zip 생성
#       .\pack-node.ps1 -Send victus -> 만든 뒤 Taildrop 으로 해당 tailnet 기기에 전송
param([string]$Send)
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$files = "app", "pyproject.toml", "uv.lock", "Dockerfile", "docker-compose.yml", ".dockerignore", ".gitignore",
         "deploy.sh", "run.ps1", "install-autostart.ps1", ".gitattributes", "README.md", "setup-node.ps1", "check-nodes.sh", "NODE-SETUP.md"
$zip = Join-Path $PSScriptRoot "node-lab.zip"
Remove-Item $zip -ErrorAction SilentlyContinue
Compress-Archive -Path ($files | Where-Object { Test-Path $_ }) -DestinationPath $zip
Get-Item $zip | Select-Object Name, Length
if ($Send) { & "C:\Program Files\Tailscale\tailscale.exe" file cp $zip "${Send}:" ; "sent to $Send" }
