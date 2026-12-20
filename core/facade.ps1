# ============================================================
#  FACHADA: los módulos de rutas usan SIEMPRE estas funciones.
#  Según $script:DEMO_MODE, redirige a demo o a PowerCLI real.
# ============================================================

function Use-Demo { return [bool]$script:DEMO_MODE }

# ---------- Listar VMs ----------
function Get-VMList {
    if (Use-Demo) {
        return Demo-ListVMs
    } else {
        Connect-VCenterIfNeeded | Out-Null
        return Get-VM | Select-Object Name, PowerState, NumCpu, MemoryGB,
            @{N='GuestOS';E={$_.Guest.OSFullName}},
            @{N='IP';E={$_.Guest.IPAddress -join ', '}} | Sort-Object Name
    }
}

# ---------- Detalle de una VM ----------
function Get-VMDetail {
    param([string]$Name)
    if (Use-Demo) {
        $d = Demo-GetVM $Name
        return [pscustomobject]@{
            Name       = $d.Name
            PowerState = $d.PowerState
            NumCpu     = $d.NumCpu
            MemoryGB   = $d.MemoryGB
            GuestOS    = $d.GuestOS
            IP         = $d.IP
            Snapshots  = @($d.Snapshots)
        }
    } else {
        Connect-VCenterIfNeeded | Out-Null
        $vm = Get-VM -Name $Name -ErrorAction Stop
        $snaps = Get-Snapshot -VM $vm -ErrorAction SilentlyContinue |
            Select-Object Name, Description, Created, SizeGB
        return [pscustomobject]@{
            Name       = $vm.Name
            PowerState = $vm.PowerState.ToString()
            NumCpu     = $vm.NumCpu
            MemoryGB   = $vm.MemoryGB
            GuestOS    = $vm.Guest.OSFullName
            IP         = ($vm.Guest.IPAddress -join ', ')
            Snapshots  = @($snaps)
        }
    }
}

# ---------- Energía ----------
function Invoke-PowerAction {
    param([string]$Name, [string]$Action)
    if (Use-Demo) {
        Demo-PowerVM -Name $Name -Action $Action
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    switch ($Action) {
        'start'   { Start-VM   -VM $vm -Confirm:$false | Out-Null }
        'stop'    { Stop-VM    -VM $vm -Confirm:$false | Out-Null }
        'restart' { Restart-VM -VM $vm -Confirm:$false | Out-Null }
        default   { throw "Acción no válida: $Action" }
    }
}

# ---------- Recursos ----------
function Set-VMResources {
    param([string]$Name, [Nullable[int]]$NumCpu, [Nullable[int]]$MemoryGB)
    if (Use-Demo) {
        Demo-SetResources -Name $Name -NumCpu $NumCpu -MemoryGB $MemoryGB
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    $params = @{ VM = $vm; Confirm = $false }
    if ($NumCpu)   { $params['NumCpu']   = $NumCpu }
    if ($MemoryGB) { $params['MemoryGB'] = $MemoryGB }
    Set-VM @params | Out-Null
}

# ---------- Snapshots ----------
function New-VMSnapshot {
    param([string]$Name, [string]$SnapName, [string]$Description, [bool]$Memory, [bool]$Quiesce)
    if (Use-Demo) {
        Demo-NewSnapshot -Name $Name -SnapName $SnapName -Description $Description
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    New-Snapshot -VM $vm -Name $SnapName -Description $Description `
        -Memory:$Memory -Quiesce:$Quiesce -Confirm:$false | Out-Null
}

function Remove-VMSnapshot {
    param([string]$Name, [string]$SnapName)
    if (Use-Demo) {
        Demo-RemoveSnapshot -Name $Name -SnapName $SnapName
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm   = Get-VM -Name $Name -ErrorAction Stop
    $snap = Get-Snapshot -VM $vm -Name $SnapName -ErrorAction Stop
    Remove-Snapshot -Snapshot $snap -RemoveChildren -Confirm:$false | Out-Null
}

# ---------- Logs ----------
function Get-VMLogs {
    param([string]$Name, [int]$Lines = 50)
    if (Use-Demo) {
        return Demo-GetLogs -Name $Name -Lines $Lines
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    $vmxPath = $vm.ExtensionData.Config.Files.VmPathName
    if ($vmxPath -match '^\[(.+?)\]\s+(.+)/([^/]+)\.vmx$') {
        $logDatastorePath = "[$($Matches[1])] $($Matches[2])/vmware.log"
        $tmp = Join-Path $env:TEMP "vmware-$Name.log"
        Copy-DatastoreItem -Item $logDatastorePath -Destination $tmp -Force -ErrorAction Stop
        $content = Get-Content -Path $tmp -Tail $Lines -ErrorAction Stop
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        return $content
    } else {
        throw "No se pudo resolver la ruta del datastore"
    }
}

# ---------- Tareas ----------
function Get-VMTasks {
    param([int]$Limit = 30)
    if (Use-Demo) {
        return Demo-GetTasks | Select-Object -First $Limit
    }
    Connect-VCenterIfNeeded | Out-Null
    return Get-Task -Status Success, Error -ErrorAction SilentlyContinue |
        Sort-Object StartTime -Descending |
        Select-Object -First $Limit Name, Description, StartTime, Status,
            @{N='Target';E={$_.Object.Name}}
}

# ---------- Restore ----------
function Restore-VMSnapshot {
    param([string]$Name, [string]$SnapName)
    if (Use-Demo) {
        # simulación
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm   = Get-VM -Name $Name -ErrorAction Stop
    $snap = Get-Snapshot -VM $vm -Name $SnapName -ErrorAction Stop
    Set-VM -VM $vm -Snapshot $snap -Confirm:$false | Out-Null
}
