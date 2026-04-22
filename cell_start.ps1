param(
    [int]$StartDelaySeconds = 30,
    [switch]$Sequential
)

. $PSScriptRoot\miner_common.ps1

$Plink = Get-PlinkPath
$Password = Get-MinerPassword

$miners = foreach ($miner in Get-MinerConfigs) {
    [PSCustomObject]@{
        Name   = $miner.Name
        Color  = $miner.Color
        Device = $miner.Device
        Start  = New-MinerCommand -Miner $miner -Mode "Background"
        Tail   = New-MinerCommand -Miner $miner -Mode "Tail"
    }
}

$jobs = @()

function Drain-JobOutput {
    param(
        [Parameter(Mandatory)]
        [array]$JobEntries
    )

    foreach ($j in $JobEntries) {
        $lines = Receive-Job -Job $j.Job -ErrorAction SilentlyContinue
        foreach ($line in $lines) {
            if ($null -ne $line -and $line.Trim() -ne "") {
                Write-Host "[$($j.Name)] $line" -ForegroundColor $j.Color
            }
        }
    }
}

Write-Host ""
Write-Host "Starting miners..." -ForegroundColor White

if ($Sequential) {
    for ($i = 0; $i -lt $miners.Count; $i++) {
        $m = $miners[$i]
        Write-Host "Starting $($m.Device)" -ForegroundColor $m.Color

        $startLines = & $Plink -batch -P 8022 -ssh -pw $Password $m.Device $m.Start
        foreach ($line in $startLines) {
            if ($null -ne $line -and $line.Trim() -ne "") {
                Write-Host "[$($m.Name)] $line" -ForegroundColor $m.Color
            }
        }

        $job = Start-Job -ScriptBlock {
            param($Plink, $Password, $Device, $TailCmd)
            & $Plink -batch -P 8022 -ssh -pw $Password $Device $TailCmd
        } -ArgumentList $Plink, $Password, $m.Device, $m.Tail

        $jobs += [PSCustomObject]@{
            Name  = $m.Name
            Color = $m.Color
            Job   = $job
        }

        if ($i -lt ($miners.Count - 1) -and $StartDelaySeconds -gt 0) {
            Write-Host "Waiting $StartDelaySeconds seconds before next miner..." -ForegroundColor DarkGray
            for ($s = 0; $s -lt $StartDelaySeconds; $s++) {
                Drain-JobOutput -JobEntries $jobs
                Start-Sleep -Seconds 1
            }
        }
    }
}
else {
    Write-Host "Launching all miners concurrently..." -ForegroundColor White

    $startJobs = @()
    foreach ($m in $miners) {
        Write-Host "Queueing $($m.Device)" -ForegroundColor $m.Color
        $startJob = Start-Job -ScriptBlock {
            param($Plink, $Password, $Device, $StartCmd)
            & $Plink -batch -P 8022 -ssh -pw $Password $Device $StartCmd
        } -ArgumentList $Plink, $Password, $m.Device, $m.Start

        $startJobs += [PSCustomObject]@{
            Name  = $m.Name
            Color = $m.Color
            Job   = $startJob
        }
    }

    foreach ($sj in $startJobs) {
        Wait-Job -Job $sj.Job -Timeout 20 | Out-Null
        $startLines = Receive-Job -Job $sj.Job -ErrorAction SilentlyContinue
        foreach ($line in $startLines) {
            if ($null -ne $line -and $line.Trim() -ne "") {
                Write-Host "[$($sj.Name)] $line" -ForegroundColor $sj.Color
            }
        }
        Remove-Job $sj.Job -Force -ErrorAction SilentlyContinue | Out-Null
    }

    foreach ($m in $miners) {
        $job = Start-Job -ScriptBlock {
            param($Plink, $Password, $Device, $TailCmd)
            & $Plink -batch -P 8022 -ssh -pw $Password $Device $TailCmd
        } -ArgumentList $Plink, $Password, $m.Device, $m.Tail

        $jobs += [PSCustomObject]@{
            Name  = $m.Name
            Color = $m.Color
            Job   = $job
        }
    }
}

Write-Host ""
Write-Host "Monitoring all miner logs. Press Ctrl+C to stop." -ForegroundColor White
Write-Host ""

try {
    while ($true) {
        Drain-JobOutput -JobEntries $jobs
        Start-Sleep -Milliseconds 500
    }
}
finally {
    foreach ($j in $jobs) {
        Stop-Job $j.Job -ErrorAction SilentlyContinue | Out-Null
        Remove-Job $j.Job -Force -ErrorAction SilentlyContinue | Out-Null
    }
}
