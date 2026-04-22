. $PSScriptRoot\miner_common.ps1

$Password = Get-MinerPassword
$Plink = Get-PlinkPath

$miners = foreach ($miner in Get-MinerConfigs) {
    [PSCustomObject]@{
        Device = $miner.Device
        Cmd    = New-MinerCommand -Miner $miner -Mode "Kill"
    }
}

foreach ($miner in $miners) {
    Write-Host "=============================="
    Write-Host "Stopping miner on $($miner.Device)"
    & $Plink -batch -P 8022 -ssh -pw $Password $miner.Device $miner.Cmd
}
