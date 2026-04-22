. $PSScriptRoot\miner_common.ps1

$Password = Get-MinerPassword
$Plink = Get-PlinkPath

$checks = foreach ($miner in Get-MinerConfigs) {
    [PSCustomObject]@{
        Device = $miner.Device
        Cmd    = New-MinerCommand -Miner $miner -Mode "Check"
    }
}

foreach ($check in $checks) {
    Write-Host "=============================="
    Write-Host "Checking $($check.Device)"
    & $Plink -batch -P 8022 -ssh -pw $Password $check.Device $check.Cmd
}
