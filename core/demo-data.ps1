$script:DemoVMs = @{
    'web-01' = @{
        Name       = 'web-01'
        PowerState = 'PoweredOn'
        NumCpu     = 4
        MemoryGB   = 8
        GuestOS    = 'Ubuntu Linux (64-bit)'
        IP         = '10.0.0.11'
        Snapshots  = @(
            @{ Name = 'baseline';     Description = 'Estado inicial';   Created = (Get-Date).AddDays(-10); SizeGB = 1.2 }
            @{ Name = 'before-patch'; Description = 'Antes de parchear'; Created = (Get-Date).AddDays(-2);  SizeGB = 0.8 }
        )
        Logs = @(
            '2026-12-18T09:00:01Z info vmware.log: Log for vmware.log',
            '2026-12-18T09:00:02Z info cpu0:0 starting vCPU',
            '2026-12-18T09:00:03Z info mem: 8192 MB assigned',
            '2026-12-18T09:01:10Z info ethernet0: link up'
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
        Logs = @('2026-12-17T22:15:00Z info vmware.log: power off')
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
        Logs = @('2026-12-19T08:00:00Z info vmware.log: app started')
    }
}

$script:DemoTasks = @(
    @{ Name = 'StartVM'; Description = 'Start web-01'; StartTime = (Get-Date).AddMinutes(-30); Status = 'Success'; Target = 'web-01' }
    @{ Name = 'CreateSnapshot'; Description = 'Snapshot pre-upgrade'; StartTime = (Get-Date).AddHours(-5); Status = 'Success'; Target = 'app-01' }
)

function Demo-ListVMs {
    $list = $script:DemoVMs.Values | Sort-Object Name | ForEach-Object {
        [pscustomobject]@{
            Name       = $_.Name
            PowerState = $_.PowerState
            NumCpu     = $_.NumCpu
            MemoryGB   = $_.MemoryGB
            GuestOS    = $_.GuestOS
            IP         = $_.IP
        }
    }
    return @($list)
}

function Demo-GetVM {
    param([string]$Name)
    if (-not $script:DemoVMs.ContainsKey($Name)) { throw "VM '$Name' no encontrada" }
    return $script:DemoVMs[$Name]
}

function Demo-PowerVM {
    param([string]$Name, [string]$Action)
    $vm = Demo-GetVM -Name $Name
    switch ($Action) {
        'start'   { $vm.PowerState = 'PoweredOn' }
        'stop'    { $vm.PowerState = 'PoweredOff' }
        'restart' { $vm.PowerState = 'PoweredOn' }
        default   { throw "Acción no válida: $Action" }
    }
}

function Demo-SetResources {
    param([string]$Name, [Nullable[int]]$NumCpu, [Nullable[int]]$MemoryGB)
    $vm = Demo-GetVM -Name $Name
    if ($vm.PowerState -eq 'PoweredOn') {
        throw "En modo demo, apaga la VM antes de cambiar recursos"
    }
    if ($NumCpu)   { $vm.NumCpu   = $NumCpu }
    if ($MemoryGB) { $vm.MemoryGB = $MemoryGB }
}

function Demo-NewSnapshot {
    param([string]$Name, [string]$SnapName, [string]$Description)
    $vm = Demo-GetVM -Name $Name
    $vm.Snapshots += @{ Name = $SnapName; Description = $Description; Created = (Get-Date); SizeGB = 0.5 }
}

function Demo-RemoveSnapshot {
    param([string]$Name, [string]$SnapName)
    $vm = Demo-GetVM -Name $Name
    $found = $false
    foreach ($s in $vm.Snapshots) { if ($s.Name -eq $SnapName) { $found = $true; break } }
    if (-not $found) { throw "Snapshot '$SnapName' no encontrado" }
    $vm.Snapshots = @($vm.Snapshots | Where-Object { $_.Name -ne $SnapName })
}

function Demo-RestoreSnapshot {
    param([string]$Name, [string]$SnapName)
    $vm = Demo-GetVM -Name $Name
    $found = $false
    foreach ($s in $vm.Snapshots) { if ($s.Name -eq $SnapName) { $found = $true; break } }
    if (-not $found) { throw "Snapshot '$SnapName' no encontrado" }
}

function Demo-GetLogs {
    param([string]$Name, [int]$Lines = 50)
    $vm = Demo-GetVM -Name $Name
    return @($vm.Logs | Select-Object -Last $Lines)
}

function Demo-GetTasks {
    return @($script:DemoTasks)
}