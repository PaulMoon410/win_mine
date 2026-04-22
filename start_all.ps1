param(
    [switch]$NoMonitor
)

. $PSScriptRoot\miner_common.ps1

if (-not $NoMonitor) {
    & "$PSScriptRoot\monitor_all.ps1"
    return
}

$plink = Get-PlinkPath
$password = Get-MinerPassword

foreach ($miner in Get-MinerConfigs) {
    Write-Host "Starting $($miner.Name)..." -ForegroundColor $miner.Color
    & $plink -batch -P 8022 -ssh -pw $password $miner.Device (New-MinerCommand -Miner $miner -Mode "Foreground")
}
