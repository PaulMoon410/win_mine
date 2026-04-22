$Script:PlinkPath = "C:\Program Files\PuTTY\plink.exe"
$Script:MinerPassword = "CHANGE_ME"
$Script:MinerExecutable = "./cpuminer"
$Script:MinerPool = "stratum+tcp://yescrypt.na.mine.zpool.ca:6233"
$Script:MinerWallet = "CHANGE_ME_WALLET"
$Script:MinerPasswordArg = "c=RVN"

function Get-PlinkPath {
    return $Script:PlinkPath
}

function Get-MinerPassword {
    return $Script:MinerPassword
}

function Get-MinerConfigs {
    return @(
        [PSCustomObject]@{
            Name      = "157"
            Color     = "Cyan"
            Device    = "u0_a312@192.168.1.157"
            WorkDir   = "~/cpuminer-multi"
            ExtraArgs = '-t $(nproc)'
        },
        [PSCustomObject]@{
            Name      = "188"
            Color     = "Green"
            Device    = "u0_a171@192.168.1.188"
            WorkDir   = "~/cpuminer-opt"
            ExtraArgs = ""
        },
        [PSCustomObject]@{
            Name      = "189"
            Color     = "Yellow"
            Device    = "u0_a451@192.168.1.189"
            WorkDir   = "~/cpuminer-opt"
            ExtraArgs = ""
        }
    )
}

function Get-MinerByName {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return Get-MinerConfigs | Where-Object { $_.Name -eq $Name } | Select-Object -First 1
}

function Get-MinerRunArgs {
    param(
        [Parameter(Mandatory)]
        [psobject]$Miner
    )

    $parts = @(
        "-a yescrypt"
        "-o $Script:MinerPool"
        "-u $Script:MinerWallet"
        "-p $Script:MinerPasswordArg"
    )

    if ($Miner.ExtraArgs) {
        $parts += $Miner.ExtraArgs
    }

    return ($parts -join " ")
}

function New-MinerCommand {
    param(
        [Parameter(Mandatory)]
        [psobject]$Miner,

        [Parameter(Mandatory)]
        [ValidateSet("Foreground", "Background", "Tail", "Check", "Restart", "Probe", "Kill")]
        [string]$Mode
    )

    $runCommand = "$Script:MinerExecutable $(Get-MinerRunArgs -Miner $Miner)"
    $clearProcesses = "pkill -x cpuminer >/dev/null 2>&1; sleep 1; pgrep -x cpuminer >/dev/null 2>&1 && pkill -9 -x cpuminer >/dev/null 2>&1; sleep 1"
    $listProcesses = "pgrep -a -x cpuminer || echo '(no cpuminer process)'"

    switch ($Mode) {
        "Foreground" {
            return "cd $($Miner.WorkDir) && $clearProcesses; $runCommand"
        }
        "Background" {
            return "cd $($Miner.WorkDir) || { echo 'ERROR: directory $($Miner.WorkDir) not found'; exit 1; }; $clearProcesses; nohup $runCommand > miner.log 2>&1 & sleep 1; echo '--- start result ---'; $listProcesses; pgrep -x cpuminer >/dev/null 2>&1 && echo 'OK: miner running' || echo 'FAIL: miner did not start'"
        }
        "Tail" {
            return "cd $($Miner.WorkDir) || { echo `"ERROR: directory $($Miner.WorkDir) not found`"; exit 1; }; touch miner.log && tail -n 20 -f miner.log"
        }
        "Check" {
            return "cd $($Miner.WorkDir) || { echo 'ERROR: directory $($Miner.WorkDir) not found'; exit 1; }; echo 'PWD:'; pwd; echo 'FILES:'; ls; echo 'PROCESS:'; $listProcesses; echo 'LOG:'; tail -20 miner.log 2>/dev/null || echo '(no miner.log yet)'"
        }
        "Restart" {
            return "cd $($Miner.WorkDir) || exit 1; $clearProcesses; nohup $runCommand > miner.log 2>&1 & sleep 3; $listProcesses"
        }
        "Probe" {
            return "cd $($Miner.WorkDir) || { echo 'ERROR: directory $($Miner.WorkDir) not found'; exit 1; }; echo '--- probe run (up to 12s) ---'; if command -v timeout >/dev/null 2>&1; then timeout 12s $runCommand; rc=$?; if [ $rc -eq 124 ]; then echo 'Probe timed out after 12s (process stayed alive during probe).'; fi; else $runCommand; fi"
        }
        "Kill" {
            return "$clearProcesses; $listProcesses"
        }
    }
}
