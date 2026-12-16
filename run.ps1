# GPU 워커 실행 (로컬 전용 바인딩). 외부 노출은 tailscale serve 로만 한다.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
if (-not $env:GPU_API_TOKEN -and (Test-Path .token)) { $env:GPU_API_TOKEN = (Get-Content .token -Raw).Trim() }
uv run uvicorn app.main:app --host 127.0.0.1 --port 5000
