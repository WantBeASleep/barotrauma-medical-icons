param([Parameter(Mandatory=$true)][string]$Runtime)
$ErrorActionPreference='Stop'
$info=[Diagnostics.ProcessStartInfo]::new()
$info.FileName=Join-Path $Runtime 'Barotrauma.exe'
$info.WorkingDirectory=$Runtime
$info.UseShellExecute=$false
$info.WindowStyle=[Diagnostics.ProcessWindowStyle]::Hidden
$info.Environment['DOTNET_STARTUP_HOOKS']=Join-Path $Runtime 'DevTools/MedicalIconsDevHook.dll'
$info.Environment['DOTNET_TieredCompilation']='0'
$info.Environment['SteamAppId']='602960'
$process=[Diagnostics.Process]::Start($info)
@{pid=$process.Id;started=$process.StartTime.ToUniversalTime().ToString('O');executable=$info.FileName} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Runtime 'dev-process.json') -Encoding utf8
Write-Output "Запущен собственный dev-процесс PID $($process.Id)."
