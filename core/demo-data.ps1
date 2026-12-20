# ============================================================
#  DATOS SIMULADOS EN MEMORIA PARA MODO DEMO
# ============================================================

$script:DemoVMs = @{
    'web-01' = @{
        Name       = 'web-01'
        PowerState = 'PoweredOn'
        NumCpu     = 4
        MemoryGB   = 8
        GuestOS    = 'Ubuntu Linux (64-bit)'
        IP         = '10.0.0.11'
        Snapshots  = @(
            @{ Name = 'baseline'; Description = 'Estado inicial'; Created = (Get-Date).AddDays(-10); SizeGB = 1.2 }
            @{ Name = 'before-patch'; Description = 'Antes de parchear'; Created = (Get-Date).AddDays(-2); SizeGB = 0.8 }
        )
        Logs       = @(
            '2026-12-18T09:00:01Z info vmware.log: Log for vmware.log',
            '2026-12-18T09:00:02Z info cpu0:0 starting vCPU',
            '2026-12-18T09:00:03Z info mem: 8192 MB assigned',
            '2026-12-18T09:01:10Z info ethernet0: link up',
            '2026-12-18T09:01:11Z info guest: VMware Tools started'
        )
    }
    'db-01' = @{
        Name       = 'db-01'
        PowerState = 'PoweredOff'
        NumCpu     = 8
        MemoryGB   = 32
        GuestOS    = 'Windows Server 2022 (64-bit)'
        IP         = '10.0.0.21'
        Snapshots  = @()
        Logs       = @(
            '2026-12-17T22:15:00Z info vmware.log: Log for vmware.log',
            '2026-12-17T22:15:01Z info guest: power off initiated'
        )
    }
    'app-01' = @{
        Name       = 'app-01'
        PowerState = 'PoweredOn'
        NumCpu     = 2
        MemoryGB   = 4
        GuestOS    = 'Debian 12 (64-bit)'
        IP         = '10.0.0.31'
        Snapshots  = @(
            @{ Name = 'pre-upgrade'; Description = ''; Created = (Get-Date).AddHours(-5); SizeGB = 0.4 }
        )
        Logs       = @(
            '2026-12-19T08:00:00Z info vmware.log: Log for vmware.log',
            '2026-12-19T08:00:05Z info app: service starting'
        )
    }
}

$script:DemoTasks = @(
    @{ Name = 'StartVM';    Description = 'Start web-01';   StartTime = (Get-Date).AddMinutes(-30); Status = 'Success'; Target = 'web-01' }
    @{ Name = 'CreateSnapshot'; Description = 'Snapshot pre-upgrade'; StartTime = (Get-Date).AddHours(-5); Status = 'Success'; Target = 'app-01' }
    @{ Name = 'StopVM';     Description = 'Stop db-01';     StartTime = (Get-Date).AddHours(-2); Status = 'Success'; Target = 'db-01' }
)

# --- Funciones que simulan los cmdlets de PowerCLI ---

function Demo-ListVMs {
    $script:DemoVMs.Values | Sort-Object Name | ForEach-Object {
        [pscustomobject]@{
            Name       = $_.Name
            PowerState = $_.PowerState
            NumCpu     = $_.NumCpu
            MemoryGB   = $_.MemoryGB
            GuestOS    = $_.GuestOS
            IP         = $_.IP
        }
    }
}

function Demo-GetVM {
    param([string]$Name)
    if (-not $script:DemoVMs.ContainsKey($Name)) {
        throw "VM '$Name' no encontrada"
    }
    $script:DemoVMs[$Name]
}

function Demo-PowerVM {
    param([string]$Name, [string]$Action)
    $vm = Demo-GetVM $Name
    switch ($Action) {
        'start'   { $vm.PowerState = 'PoweredOn';  $taskName = 'StartVM' }
        'stop'    { $vm.PowerState = 'PoweredOff'; $taskName = 'StopVM' }
        'restart' { $vm.PowerState = 'PoweredOn';  $taskName = 'RestartVM' }
        default   { throw "Acción no válida: $Action" }
    }
    $script:DemoTasks = @(
        [pscustomobject]@{ Name = $taskName; Description = "$Action $Name"; StartTime = (Get-Date); Status = 'Success'; Target = $Name }
    ) + $script:DemoTasks
}

function Demo-SetResources {
    param([string]$Name, [int]$NumCpu, [int]$MemoryGB)
    $vm = Demo-GetVM $Name
    if ($vm.PowerState -eq 'PoweredOn') {
        throw "No se pueden cambiar recursos en caliente en modo demo (la VM está encendida)"
    }
    if ($NumCpu)   { $vm.NumCpu   = $NumCpu }
    if ($MemoryGB) { $vm.MemoryGB = $MemoryGB }
}

function Demo-NewSnapshot {
    param([string]$Name, [string]$SnapName, [string]$Description)
    $vm = Demo-GetVM $Name
    $vm.Snapshots += @{
        Name        = $SnapName
        Description = $Description
        Created     = (Get-Date)
        SizeGB      = [math]::Round((Get-Random -Minimum 0.2 -Maximum 2.0), 1)
    }
    $script:DemoTasks = @(
        [pscustomobject]@{ Name = 'CreateSnapshot'; Description = "Snapshot $SnapName"; StartTime = (Get-Date); Status = 'Success'; Target = $Name }
    ) + $script:DemoTasks
}

function Demo-RemoveSnapshot {
    param([string]$Name, [string]$SnapName)
    $vm = Demo-GetVM $Name
    $idx = -1
    for ($i = 0; $i -lt $vm.Snapshots.Count; $i++) {
        if ($vm.Snapshots[$i].Name -eq $SnapName) { $idx = $i; break }
    }
    if ($idx -lt 0) { throw "Snapshot '$SnapName' no encontrado" }
    $vm.Snapshots = @($vm.Snapshots | Where-Object { $_.Name -ne $SnapName })
    $script:DemoTasks = @(
        [pscustomobject]@{ Name = 'RemoveSnapshot'; Description = "Eliminado $SnapName"; StartTime = (Get-Date); Status = 'Success'; Target = $Name }
    ) + $script:DemoTasks
}

function Demo-GetLogs {
    param([string]$Name, [int]$Lines = 50)
    $vm = Demo-GetVM $Name
    return $vm.Logs | Select-Object -Last $Lines
}

function Demo-GetTasks {
    return $script:DemoTasks
}
