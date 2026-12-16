# 로그인 시 WSL 배포판을 숨김 상태로 켜 두는 작업 스케줄러 작업을 등록한다.
# WSL 이 살아 있으면 Docker(systemd) 가 컨테이너(restart: unless-stopped)를 자동으로 올린다.
# 사용: .\install-autostart.ps1              (등록 + 즉시 시작)
#       .\install-autostart.ps1 -Uninstall   (해제)
param([string]$Distro = "Ubuntu-24.04", [switch]$Uninstall)
$ErrorActionPreference = "Stop"
$name = "node-lab WSL keepalive"
if ($Uninstall) {
    Stop-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $name -Confirm:$false
    "removed: $name"; return
}
$user = "$env:USERDOMAIN\$env:USERNAME"
$action = New-ScheduledTaskAction -Execute "$env:WINDIR\System32\conhost.exe" `
    -Argument "--headless wsl.exe -d $Distro --exec sleep infinity"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew `
    -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings `
    -Principal $principal -Force `
    -Description "Keeps WSL $Distro running so the node-lab GPU worker container stays up ($PSScriptRoot)" | Out-Null
Start-ScheduledTask -TaskName $name
"registered + started: $name  (콜드 스타트 후 API 응답까지 1~2분 걸릴 수 있음)"
