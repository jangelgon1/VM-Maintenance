function Use-Demo { return [bool]$global:VMConfig.DEMO_MODE }

function Get-VMList {
    if (Use-Demo) { return ,@(Demo-ListVMs) }
    Connect-VCenterIfNeeded | Out-Null
    $list = Get-VM | Select-Object Name, PowerState, NumCpu, MemoryGB,
        @{N='GuestOS';E={$_.Guest.OSFullName}},
        @{N='IP';E={$_.Guest.IPAddress -join ', '}} | Sort-Object Name
    return ,@($list)
}

function Get-VMDetail {
    param([string]$Name)
    if (Use-Demo) {
        $d = Demo-GetVM -Name $Name
        return [pscustomobject]@{
            Name       = $d.Name
            PowerState = $d.PowerState
            NumCpu     = $d.NumCpu
            MemoryGB   = $d.MemoryGB
            GuestOS    = $d.GuestOS
            IP         = $d.IP
            Snapshots  = @($d.Snapshots)
        }
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    $snaps = @(Get-Snapshot -VM $vm -ErrorAction SilentlyContinue | Select-Object Name, Description, Created, SizeGB)
    return [pscustomobject]@{
        Name       = $vm.Name
        PowerState = $vm.PowerState.ToString()
        NumCpu     = $vm.NumCpu
        MemoryGB   = $vm.MemoryGB
        GuestOS    = $vm.Guest.OSFullName
        IP         = ($vm.Guest.IPAddress -join ', ')
        Snapshots  = $snaps
    }
}

function Invoke-PowerAction {
    param([string]$Name, [string]$Action)
    if (Use-Demo) { Demo-PowerVM -Name $Name -Action $Action; return }

    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    $state = $vm.PowerState.ToString()

    switch ($Action) {
        'start' {
            if ($state -eq 'PoweredOn') { throw "La VM $Name ya está encendida." }
            Start-VM -VM $vm -Confirm:$false | Out-Null
        }
        'stop' {
            if ($state -eq 'PoweredOff') { throw "La VM $Name ya está apagada." }
            Stop-VM -VM $vm -Confirm:$false | Out-Null
        }
        'restart' {
            if ($state -eq 'PoweredOff') { throw "No se puede reiniciar $Name porque está apagada." }
            Restart-VM -VM $vm -Confirm:$false | Out-Null
        }
        default { throw "Acción no válida: $Action" }
    }
}

function Set-VMResources {
    param([string]$Name, [Nullable[int]]$NumCpu, [Nullable[int]]$MemoryGB)
    if (Use-Demo) { Demo-SetResources -Name $Name -NumCpu $NumCpu -MemoryGB $MemoryGB; return }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    $params = @{ VM = $vm; Confirm = $false }
    if ($NumCpu)   { $params['NumCpu']   = $NumCpu }
    if ($MemoryGB) { $params['MemoryGB'] = $MemoryGB }
    Set-VM @params | Out-Null
}

function New-VMSnapshot {
    param([string]$Name, [string]$SnapName, [string]$Description, [bool]$Memory, [bool]$Quiesce)
    if (Use-Demo) { Demo-NewSnapshot -Name $Name -SnapName $SnapName -Description $Description; return }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    New-Snapshot -VM $vm -Name $SnapName -Description $Description `
        -Memory:$Memory -Quiesce:$Quiesce -Confirm:$false | Out-Null
}

function Remove-VMSnapshot {
    param([string]$Name, [string]$SnapName)
    if (Use-Demo) { Demo-RemoveSnapshot -Name $Name -SnapName $SnapName; return }
    Connect-VCenterIfNeeded | Out-Null
    $vm   = Get-VM -Name $Name -ErrorAction Stop
    $snap = Get-Snapshot -VM $vm -Name $SnapName -ErrorAction Stop
    Remove-Snapshot -Snapshot $snap -RemoveChildren -Confirm:$false | Out-Null
}

function Restore-VMSnapshot {
    param([string]$Name, [string]$SnapName)
    if (Use-Demo) { Demo-RestoreSnapshot -Name $Name -SnapName $SnapName; return }
    Connect-VCenterIfNeeded | Out-Null
    $vm   = Get-VM -Name $Name -ErrorAction Stop
    $snap = Get-Snapshot -VM $vm -Name $SnapName -ErrorAction Stop
    Set-VM -VM $vm -Snapshot $snap -Confirm:$false | Out-Null
}

function Get-VMLogs {
    param([string]$Name, [int]$Lines = 50)
    if (Use-Demo) { return ,@(Demo-GetLogs -Name $Name -Lines $Lines) }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    $vmxPath = $vm.ExtensionData.Config.Files.VmPathName
    if ($vmxPath -match '^\[(.+?)\]\s+(.+)/([^/]+)\.vmx$') {
        $logPath = "[$($Matches[1])] $($Matches[2])/vmware.log"
        $tmp = Join-Path $env:TEMP "vmware-$Name.log"
        Copy-DatastoreItem -Item $logPath -Destination $tmp -Force -ErrorAction Stop
        $content = @(Get-Content -Path $tmp -Tail $Lines -ErrorAction Stop)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        return $content
    }
    throw "No se pudo resolver la ruta del datastore"
}

function Get-VMTasks {
    param([int]$Limit = 30)
    if (Use-Demo) { return ,@(Demo-GetTasks | Select-Object -First $Limit) }
    Connect-VCenterIfNeeded | Out-Null
    return ,@(Get-Task -Status Success, Error -ErrorAction SilentlyContinue |
        Sort-Object StartTime -Descending |
        Select-Object -First $Limit Name, Description, StartTime, Status, @{N='Target';E={$_.Object.Name}})
}