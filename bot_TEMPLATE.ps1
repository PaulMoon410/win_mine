. $PSScriptRoot\miner_common.ps1

$plink    = Get-PlinkPath
$password = Get-MinerPassword
$miner    = Get-MinerByName -Name "157"

if (-not $miner) {
    Write-Host "Miner config not found. Update -Name in bot script or Get-MinerConfigs in miner_common.ps1." -ForegroundColor Red
    exit 1
}

Write-Host "Starting $($miner.Name) on $($miner.Device)..." -ForegroundColor $miner.Color
$startOutput = & $plink -batch -P 8022 -ssh -pw $password $miner.Device (New-MinerCommand -Miner $miner -Mode "Restart")

foreach ($line in @($startOutput)) {
    if ($line -and $line.Trim() -ne "") {
        Write-Host $line -ForegroundColor $miner.Color
    }
}

$isRunning = $false
foreach ($line in @($startOutput)) {
    if ($line -match "cpuminer") {
        $isRunning = $true
        break
    }
}

if (-not $isRunning) {
    Write-Host "Miner did not stay running. Showing diagnostics..." -ForegroundColor Red
    & $plink -batch -P 8022 -ssh -pw $password $miner.Device (New-MinerCommand -Miner $miner -Mode "Check")
    Write-Host "Running startup probe to capture failure output..." -ForegroundColor Yellow
    & $plink -batch -P 8022 -ssh -pw $password $miner.Device (New-MinerCommand -Miner $miner -Mode "Probe")
    Write-Host "Falling back to direct foreground run..." -ForegroundColor Yellow
    & $plink -batch -P 8022 -ssh -pw $password $miner.Device (New-MinerCommand -Miner $miner -Mode "Foreground")
    return
}

Write-Host "Miner running. Tailing log (Ctrl+C to stop)..." -ForegroundColor $miner.Color
& $plink -batch -P 8022 -ssh -pw $password $miner.Device (New-MinerCommand -Miner $miner -Mode "Tail")
