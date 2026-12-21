# ============================================================
#  Módulo principal: configuración + demo + fachada (PowerCLI)
# ============================================================

$script:Config = @{
    DEMO_MODE         = $true
    VCenterServer     = "vcenter.ejemplo.local"
    AuthMode          = "Basic"
    VCenterSecretName = "vcenter-cred"
    OIDC              = @{
        TokenEndpointUrl         = "https://idp.ejemplo.local/oauth2/token"
        AuthorizationEndpointUrl = "https://idp.ejemplo.local/oauth2/authorize"
        RedirectUrl              = "http://localhost:8844/auth"
        ClientId                 = "powercli-native"
        ClientSecretName         = "oidc-client-secret"
    }
    WebPort           = 8090
    VCTlsAction       = "Ignore"
    SHOW_POWERCLI_LOG = $true
    AUDIT_ENABLED     = $true
    AUDIT_DIR         = "logs"
}

$script:VC = $null
$script:PowerCliLog = New-Object System.Collections.ArrayList
$script:PowerCliLogMax = 200

function Get-VMConfig { return $script:Config }
function Use-Demo { return [bool]$script:Config.DEMO_MODE }

# ============================================================
#  AUDITORÍA Y LOG POWERCLI
# ============================================================
function Get-AuditPath {
    $base = Split-Path -Parent $PSScriptRoot
    $dir  = Join-Path $base $script:Config.AUDIT_DIR
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    return (Join-Path $dir "audit-$((Get-Date).ToString('yyyy-MM-dd')).jsonl")
}

function Add-AuditEntry {
    param(
        [string]$VmName = '',
        [string]$Action = '',
        [string]$Command = '',
        [string]$Result = 'OK',
        [string]$Note = '',
        [string]$Reason = ''
    )
    if (-not $script:Config.AUDIT_ENABLED) { return }
    try {
        $entry = [ordered]@{
            Timestamp = (Get-Date).ToString('o')
            User      = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
            Mode      = if ($script:Config.DEMO_MODE) { 'DEMO' } else { 'REAL' }
            Vm        = $VmName
            Action    = $Action
            Command   = $Command
            Result    = $Result
            Note      = $Note
            Reason    = $Reason
        } | ConvertTo-Json -Compress -Depth 4
        Add-Content -Path (Get-AuditPath) -Value $entry -Encoding UTF8
    } catch { }
}

function Add-PowerCliLog {
    param(
        [string]$Command,
        [string]$Result = 'OK',
        [string]$Note   = '',
        [string]$VmName = '',
        [string]$Action = '',
        [string]$Reason = ''
    )
    if (-not $script:Config.SHOW_POWERCLI_LOG -and -not $script:Config.AUDIT_ENABLED) { return }

    if ($script:Config.SHOW_POWERCLI_LOG) {
        $entry = [pscustomobject]@{
            Timestamp = (Get-Date).ToString('o')
            Command   = $Command
            Mode      = if ($script:Config.DEMO_MODE) { 'DEMO' } else { 'REAL' }
            Result    = $Result
            Note      = $Note
        }
        [void]$script:PowerCliLog.Insert(0, $entry)
        if ($script:PowerCliLog.Count -gt $script:PowerCliLogMax) {
            $script:PowerCliLog.RemoveRange($script:PowerCliLogMax, $script:PowerCliLog.Count - $script:PowerCliLogMax)
        }
    }

    Add-AuditEntry -VmName $VmName -Action $Action -Command $Command -Result $Result -Note $Note -Reason $Reason
}

function Get-PowerCliLog {
    param([int]$Limit = 100)
    if (-not $script:Config.SHOW_POWERCLI_LOG) { return @() }
    return @($script:PowerCliLog | Select-Object -First $Limit)
}
function Clear-PowerCliLog { $script:PowerCliLog.Clear() }
function Test-PowerCliLogEnabled { return [bool]$script:Config.SHOW_POWERCLI_LOG }

function Get-AuditLog {
    param(
        [string]$Date = ((Get-Date).ToString('yyyy-MM-dd')),
        [string]$Vm   = '',
        [int]$Limit   = 200
    )
    if (-not $script:Config.AUDIT_ENABLED) { return @() }
    $base = Split-Path -Parent $PSScriptRoot
    $dir  = Join-Path $base $script:Config.AUDIT_DIR
    $file = Join-Path $dir "audit-$Date.jsonl"
    if (-not (Test-Path $file)) { return @() }
    $lines = Get-Content -Path $file -ErrorAction Stop | Select-Object -Last $Limit
    $entries = foreach ($line in $lines) {
        if (-not $line.Trim()) { continue }
        try { $line | ConvertFrom-Json } catch { }
    }
    if ($Vm) { $entries = $entries | Where-Object { $_.Vm -eq $Vm } }
    return @($entries | Sort-Object Timestamp -Descending)
}

# ============================================================
#  DATOS DEMO
# ============================================================
$script:DemoVMs = @{
    'web-01' = @{
        Name='web-01'; PowerState='PoweredOn'; NumCpu=4; MemoryGB=8
        GuestOS='Ubuntu Linux (64-bit)'; IP='10.0.0.11'
        Notes='Servidor web frontal (Nginx + PHP).'
        Snapshots=@(
            @{ Name='baseline'; Description='Estado inicial'; Created=(Get-Date).AddDays(-10); SizeGB=1.2 }
            @{ Name='before-patch'; Description='Antes de parchear'; Created=(Get-Date).AddDays(-2); SizeGB=0.8 }
        )
        Logs=@(
            '2026-12-18T09:00:01Z info vmware.log: Log for vmware.log',
            '2026-12-18T09:00:02Z info cpu0:0 starting vCPU',
            '2026-12-18T09:00:03Z info mem: 8192 MB assigned',
            '2026-12-18T09:01:10Z info ethernet0: link up',
            '2026-12-18T09:01:11Z info guest: VMware Tools started'
        )
    }
    'db-01' = @{
        Name='db-01'; PowerState='PoweredOff'; NumCpu=8; MemoryGB=32
        GuestOS='Windows Server 2022 (64-bit)'; IP='10.0.0.21'
        Notes='Base de datos SQL de producción.'
        Snapshots=@()
        Logs=@(
            '2026-12-17T22:15:00Z info vmware.log: Log for vmware.log',
            '2026-12-17T22:15:01Z info guest: power off initiated'
        )
    }
    'app-01' = @{
        Name='app-01'; PowerState='PoweredOn'; NumCpu=2; MemoryGB=4
        GuestOS='Debian 12 (64-bit)'; IP='10.0.0.31'
        Notes='API interna de facturación.'
        Snapshots=@(
            @{ Name='pre-upgrade'; Description=''; Created=(Get-Date).AddHours(-5); SizeGB=0.4 }
        )
        Logs=@(
            '2026-12-19T08:00:00Z info vmware.log: Log for vmware.log',
            '2026-12-19T08:00:05Z info app: service starting'
        )
    }
}

$script:DemoTasks = @(
    @{ Name='StartVM';        Description='Start web-01';         StartTime=(Get-Date).AddMinutes(-30); Status='Success'; Target='web-01' }
    @{ Name='CreateSnapshot'; Description='Snapshot pre-upgrade'; StartTime=(Get-Date).AddHours(-5);   Status='Success'; Target='app-01' }
    @{ Name='StopVM';         Description='Stop db-01';          StartTime=(Get-Date).AddHours(-2);    Status='Success'; Target='db-01' }
)

function Demo-ListVMs {
    $list = $script:DemoVMs.Values | Sort-Object Name | ForEach-Object {
        [pscustomobject]@{
            Name=$_.Name; PowerState=$_.PowerState; NumCpu=$_.NumCpu
            MemoryGB=$_.MemoryGB; GuestOS=$_.GuestOS; IP=$_.IP; Notes=$_.Notes
        }
    }
    return @($list)
}
function Demo-GetVM { param([string]$Name)
    if (-not $script:DemoVMs.ContainsKey($Name)) { throw "VM '$Name' no encontrada" }
    return $script:DemoVMs[$Name]
}
function Demo-PowerVM { param([string]$Name,[string]$Action)
    $vm = Demo-GetVM -Name $Name
    switch ($Action) {
        'start'   { if ($vm.PowerState -eq 'PoweredOn')  { throw "La VM $Name ya está encendida." } }
        'stop'    { if ($vm.PowerState -eq 'PoweredOff') { throw "La VM $Name ya está apagada." } }
        'restart' { if ($vm.PowerState -eq 'PoweredOff') { throw "No se puede reiniciar $Name porque está apagada." } }
        default   { throw "Acción no válida: $Action" }
    }
    switch ($Action) {
        'start'   { $vm.PowerState='PoweredOn' }
        'stop'    { $vm.PowerState='PoweredOff' }
        'restart' { $vm.PowerState='PoweredOn' }
    }
}
function Demo-SetResources { param([string]$Name,$NumCpu,$MemoryGB)
    $vm = Demo-GetVM -Name $Name
    if ($vm.PowerState -eq 'PoweredOn') { throw "En modo demo, apaga la VM antes de cambiar CPU/memoria." }
    if ($null -ne $NumCpu   -and [int]$NumCpu   -gt 0) { $vm.NumCpu   = [int]$NumCpu }
    if ($null -ne $MemoryGB -and [int]$MemoryGB -gt 0) { $vm.MemoryGB = [int]$MemoryGB }
}
function Demo-NewSnapshot { param([string]$Name,[string]$SnapName,[string]$Description)
    $vm = Demo-GetVM -Name $Name
    foreach ($s in $vm.Snapshots) {
        if ($s.Name -eq $SnapName) { throw "Ya existe un snapshot '$SnapName' en $Name" }
    }
    $vm.Snapshots = @($vm.Snapshots) + @{
        Name=$SnapName; Description=$Description; Created=(Get-Date)
        SizeGB=[math]::Round((Get-Random -Minimum 0.2 -Maximum 2.0),1)
    }
}
function Demo-RemoveSnapshot { param([string]$Name,[string]$SnapName)
    $vm = Demo-GetVM -Name $Name
    $found = $false
    foreach ($s in $vm.Snapshots) { if ($s.Name -eq $SnapName) { $found=$true; break } }
    if (-not $found) { throw "Snapshot '$SnapName' no encontrado en $Name" }
    $vm.Snapshots = @($vm.Snapshots | Where-Object { $_.Name -ne $SnapName })
}
function Demo-RestoreSnapshot { param([string]$Name,[string]$SnapName)
    $vm = Demo-GetVM -Name $Name
    $found = $false
    foreach ($s in $vm.Snapshots) { if ($s.Name -eq $SnapName) { $found=$true; break } }
    if (-not $found) { throw "Snapshot '$SnapName' no encontrado en $Name" }
}
function Demo-SetNotes { param([string]$Name,[string]$Notes)
    $vm = Demo-GetVM -Name $Name
    $vm.Notes = $Notes
}
function Demo-GetLogs { param([string]$Name,[int]$Lines=50)
    $vm = Demo-GetVM -Name $Name
    return @($vm.Logs | Select-Object -Last $Lines)
}
function Demo-GetTasks { return @($script:DemoTasks) }

# ============================================================
#  CONEXIÓN REAL A VCenter
# ============================================================
function Set-VCTlsPolicy {
    if (-not (Get-Module -Name VMware.VimAutomation.Core)) {
        Import-Module VMware.VimAutomation.Core -ErrorAction Stop
    }
    Set-PowerCLIConfiguration -InvalidCertificateAction $script:Config.VCTlsAction `
        -Confirm:$false -Scope Session | Out-Null
}
function Ensure-SecretModule {
    if (-not (Get-Module -Name Microsoft.PowerShell.SecretManagement)) {
        Import-Module Microsoft.PowerShell.SecretManagement -ErrorAction Stop
    }
}
function Connect-VCenterIfNeeded {
    if ($script:VC -and $script:VC.IsConnected) { return $script:VC }
    Set-VCTlsPolicy
    if ($script:Config.AuthMode -eq 'OIDC') {
        Ensure-SecretModule
        $clientSecret = Get-Secret -Name $script:Config.OIDC.ClientSecretName -AsPlainText -ErrorAction Stop
        $oauth = New-OAuthSecurityContext `
            -TokenEndpointUrl         $script:Config.OIDC.TokenEndpointUrl `
            -AuthorizationEndpointUrl $script:Config.OIDC.AuthorizationEndpointUrl `
            -RedirectUrl              $script:Config.OIDC.RedirectUrl `
            -ClientId                 $script:Config.OIDC.ClientId `
            -ClientSecret             $clientSecret
        $saml = New-VISamlSecurityContext `
            -VCenterServer        $script:Config.VCenterServer `
            -OAuthSecurityContext $oauth
        $script:VC = Connect-VIServer -Server $script:Config.VCenterServer -SamlSecurityContext $saml
    } else {
        Ensure-SecretModule
        $cred = Get-Secret -Name $script:Config.VCenterSecretName -AsPSCredential -ErrorAction Stop
        $script:VC = Connect-VIServer -Server $script:Config.VCenterServer -Credential $cred -Force
    }
    return $script:VC
}
function Disconnect-VCenterIfConnected {
    if ($script:VC -and $script:VC.IsConnected) {
        try { Disconnect-VIServer -Server $script:VC -Confirm:$false | Out-Null } catch { }
        $script:VC = $null
    }
}

# ============================================================
#  FACHADA
# ============================================================
function Get-VMList {
    if (Use-Demo) { return @(Demo-ListVMs) }
    Connect-VCenterIfNeeded | Out-Null
    $list = Get-VM | Select-Object Name, PowerState, NumCpu, MemoryGB,
        @{N='GuestOS';E={$_.Guest.OSFullName}},
        @{N='IP';E={$_.Guest.IPAddress -join ', '}},
        @{N='Notes';E={$_.Notes}} | Sort-Object Name
    return @($list)
}

function Get-VMDetail {
    param([string]$Name)
    if (Use-Demo) {
        $d = Demo-GetVM -Name $Name
        return [pscustomobject]@{
            Name=$d.Name; PowerState=$d.PowerState; NumCpu=$d.NumCpu
            MemoryGB=$d.MemoryGB; GuestOS=$d.GuestOS; IP=$d.IP
            Notes=$d.Notes; Snapshots=@($d.Snapshots)
            Host='esxi-demo-01.ejemplo.local'; Cluster='CL-DEMO'
            Datastores=@('DS-DEMO-01'); ToolsStatus='toolsOk'
            HardwareVersion='vmx-19'; Uptime='3d 4h 12m'
        }
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    $snaps = @(Get-Snapshot -VM $vm -ErrorAction SilentlyContinue |
        Select-Object Name, Description, Created, SizeGB)
    $ds = @(); try { $ds = @($vm | Get-Datastore -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) } catch { }
    $tools = ''; try { $tools = $vm.Guest.ToolsStatus.ToString() } catch { }
    $uptime = ''
    try {
        if ($vm.PowerState -eq 'PoweredOn' -and $vm.ExtensionData.Runtime.BootTime) {
            $span = (Get-Date) - $vm.ExtensionData.Runtime.BootTime
            $uptime = "{0}d {1}h {2}m" -f $span.Days, $span.Hours, $span.Minutes
        }
    } catch { }
    return [pscustomobject]@{
        Name=$vm.Name; PowerState=$vm.PowerState.ToString(); NumCpu=$vm.NumCpu
        MemoryGB=$vm.MemoryGB; GuestOS=$vm.Guest.OSFullName
        IP=($vm.Guest.IPAddress -join ', '); Notes=$vm.Notes; Snapshots=$snaps
        Host=$vm.VMHost.Name
        Cluster=if ($vm.VMHost.Parent) { $vm.VMHost.Parent.Name } else { '' }
        Datastores=$ds; ToolsStatus=$tools
        HardwareVersion="$($vm.HardwareVersion)"; Uptime=$uptime
    }
}

function Invoke-PowerAction {
    param([string]$Name, [string]$Action, [string]$Reason = '')
    $cmd = switch ($Action) {
        'start'   { "Start-VM -VM `"$Name`" -Confirm:`$false" }
        'stop'    { "Stop-VM -VM `"$Name`" -Confirm:`$false" }
        'restart' { "Restart-VM -VM `"$Name`" -Confirm:`$false" }
        default   { "Acción desconocida: $Action" }
    }
    if (Use-Demo) {
        try {
            Demo-PowerVM -Name $Name -Action $Action
            Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action $Action -Reason $Reason
        } catch {
            Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action $Action -Reason $Reason
            throw
        }
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    $state = $vm.PowerState.ToString()
    try {
        switch ($Action) {
            'start' {
                if ($state -eq 'PoweredOn')  { throw "La VM $Name ya está encendida." }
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
        Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action $Action -Reason $Reason
    } catch {
        Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action $Action -Reason $Reason
        throw
    }
}

function Set-VMResources {
    param([string]$Name, $NumCpu, $MemoryGB, [string]$Reason = '')
    $parts = @()
    if ($null -ne $NumCpu   -and [int]$NumCpu   -gt 0) { $parts += "-NumCpu $NumCpu" }
    if ($null -ne $MemoryGB -and [int]$MemoryGB -gt 0) { $parts += "-MemoryGB $MemoryGB" }
    $cmd = "Set-VM -VM `"$Name`" $($parts -join ' ') -Confirm:`$false"
    if (Use-Demo) {
        try {
            Demo-SetResources -Name $Name -NumCpu $NumCpu -MemoryGB $MemoryGB
            Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'set-resources' -Reason $Reason
        } catch {
            Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'set-resources' -Reason $Reason
            throw
        }
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    $params = @{ VM = $vm; Confirm = $false }
    if ($null -ne $NumCpu   -and [int]$NumCpu   -gt 0) { $params['NumCpu']   = [int]$NumCpu }
    if ($null -ne $MemoryGB -and [int]$MemoryGB -gt 0) { $params['MemoryGB'] = [int]$MemoryGB }
    try {
        Set-VM @params | Out-Null
        Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'set-resources' -Reason $Reason
    } catch {
        Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'set-resources' -Reason $Reason
        throw
    }
}

function New-VMSnapshot {
    param([string]$Name, [string]$SnapName, [string]$Description, [bool]$Memory, [bool]$Quiesce, [string]$Reason = '')
    $cmd = "New-Snapshot -VM `"$Name`" -Name `"$SnapName`" -Description `"$Description`" -Memory:`$$Memory -Quiesce:`$$Quiesce -Confirm:`$false"
    if (Use-Demo) {
        try {
            Demo-NewSnapshot -Name $Name -SnapName $SnapName -Description $Description
            Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'create-snapshot' -Reason $Reason
        } catch {
            Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'create-snapshot' -Reason $Reason
            throw
        }
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm = Get-VM -Name $Name -ErrorAction Stop
    try {
        New-Snapshot -VM $vm -Name $SnapName -Description $Description `
            -Memory:$Memory -Quiesce:$Quiesce -Confirm:$false | Out-Null
        Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'create-snapshot' -Reason $Reason
    } catch {
        Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'create-snapshot' -Reason $Reason
        throw
    }
}

function Remove-VMSnapshot {
    param([string]$Name, [string]$SnapName, [string]$Reason = '')
    $cmd = "Get-Snapshot -VM `"$Name`" -Name `"$SnapName`" | Remove-Snapshot -RemoveChildren -Confirm:`$false"
    if (Use-Demo) {
        try {
            Demo-RemoveSnapshot -Name $Name -SnapName $SnapName
            Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'remove-snapshot' -Reason $Reason
        } catch {
            Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'remove-snapshot' -Reason $Reason
            throw
        }
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm   = Get-VM -Name $Name -ErrorAction Stop
    $snap = Get-Snapshot -VM $vm -Name $SnapName -ErrorAction Stop
    try {
        Remove-Snapshot -Snapshot $snap -RemoveChildren -Confirm:$false | Out-Null
        Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'remove-snapshot' -Reason $Reason
    } catch {
        Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'remove-snapshot' -Reason $Reason
        throw
    }
}

function Restore-VMSnapshot {
    param([string]$Name, [string]$SnapName, [string]$Reason = '')
    $cmd = "Set-VM -VM `"$Name`" -Snapshot (Get-Snapshot -VM `"$Name`" -Name `"$SnapName`") -Confirm:`$false"
    if (Use-Demo) {
        try {
            Demo-RestoreSnapshot -Name $Name -SnapName $SnapName
            Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'restore-snapshot' -Reason $Reason
        } catch {
            Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'restore-snapshot' -Reason $Reason
            throw
        }
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    $vm   = Get-VM -Name $Name -ErrorAction Stop
    $snap = Get-Snapshot -VM $vm -Name $SnapName -ErrorAction Stop
    try {
        Set-VM -VM $vm -Snapshot $snap -Confirm:$false | Out-Null
        Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'restore-snapshot' -Reason $Reason
    } catch {
        Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'restore-snapshot' -Reason $Reason
        throw
    }
}

function Set-VMNotes {
    param([string]$Name, [string]$Notes, [string]$Reason = '')
    $cmd = "Set-VM -VM `"$Name`" -Notes `"$Notes`" -Confirm:`$false"
    if (Use-Demo) {
        try {
            Demo-SetNotes -Name $Name -Notes $Notes
            Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'set-notes' -Reason $Reason
        } catch {
            Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'set-notes' -Reason $Reason
            throw
        }
        return
    }
    Connect-VCenterIfNeeded | Out-Null
    try {
        Set-VM -VM (Get-VM -Name $Name -ErrorAction Stop) -Notes $Notes -Confirm:$false | Out-Null
        Add-PowerCliLog -Command $cmd -Result 'OK' -VmName $Name -Action 'set-notes' -Reason $Reason
    } catch {
        Add-PowerCliLog -Command $cmd -Result 'ERROR' -Note $_.Exception.Message -VmName $Name -Action 'set-notes' -Reason $Reason
        throw
    }
}

function Get-VMLogs {
    param([string]$Name, [int]$Lines = 50)
    if (Use-Demo) { return @(Demo-GetLogs -Name $Name -Lines $Lines) }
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
    if (Use-Demo) { return @(Demo-GetTasks | Select-Object -First $Limit) }
    Connect-VCenterIfNeeded | Out-Null
    return @(Get-Task -Status Success, Error -ErrorAction SilentlyContinue |
        Sort-Object StartTime -Descending |
        Select-Object -First $Limit Name, Description, StartTime, Status,
            @{N='Target';E={$_.Object.Name}})
}

# ============================================================
#  SESIONES Y VCENTERS CONOCIDOS
# ============================================================
$script:Sessions      = @{}
$script:KnownVCenters = New-Object System.Collections.ArrayList
$script:SessionTimeoutMin = 30

function Get-SessionStorePath {
    $base = Split-Path -Parent $PSScriptRoot
    $dir  = Join-Path $base $script:Config.AUDIT_DIR
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    return (Join-Path $dir 'vcenters.json')
}

function Load-KnownVCenters {
    $script:KnownVCenters.Clear()
    $path = Get-SessionStorePath
    if (Test-Path $path) {
        try {
            $raw = Get-Content -Path $path -Raw -ErrorAction Stop
            $arr = $raw | ConvertFrom-Json
            if ($arr) {
                foreach ($v in @($arr)) { if ($v) { [void]$script:KnownVCenters.Add([string]$v) } }
            }
        } catch { }
    }
    if ($script:Config.DEMO_MODE -and -not ($script:KnownVCenters -contains 'vcenter-demo.ejemplo.local')) {
        [void]$script:KnownVCenters.Add('vcenter-demo.ejemplo.local')
    }
}

function Save-KnownVCenters {
    try {
        ($script:KnownVCenters | ConvertTo-Json) | Set-Content -Path (Get-SessionStorePath) -Encoding UTF8
    } catch { }
}

function Add-KnownVCenter {
    param([string]$Server)
    $Server = ([string]$Server).Trim()
    if (-not $Server) { return }
    if (-not ($script:KnownVCenters -contains $Server)) {
        [void]$script:KnownVCenters.Add($Server)
        Save-KnownVCenters
    }
}

function Get-KnownVCenters { return @($script:KnownVCenters) }

function Remove-ExpiredSessions {
    $limit = (Get-Date).AddMinutes(-$script:SessionTimeoutMin)
    $expired = @()
    foreach ($k in $script:Sessions.Keys) {
        if ($script:Sessions[$k].LastSeen -lt $limit) { $expired += $k }
    }
    foreach ($k in $expired) { $script:Sessions.Remove($k) | Out-Null }
}

function New-VMSession {
    param([string]$User, [string]$Password, [string]$VCenter)
    Remove-ExpiredSessions
    $sid = [guid]::NewGuid().ToString('N')
    $script:Sessions[$sid] = [pscustomobject]@{
        SessionId = $sid
        User      = $User
        VCenter   = $VCenter
        VC        = $null
        Created   = Get-Date
        LastSeen  = Get-Date
    }
    Add-KnownVCenter -Server $VCenter
    return $script:Sessions[$sid]
}

function Get-VMSession {
    param([string]$SessionId)
    if (-not $SessionId) { return $null }
    Remove-ExpiredSessions
    if (-not $script:Sessions.ContainsKey($SessionId)) { return $null }
    $s = $script:Sessions[$SessionId]
    $s.LastSeen = Get-Date
    return $s
}

function Remove-VMSession {
    param([string]$SessionId)
    if (-not $SessionId) { return }
    if ($script:Sessions.ContainsKey($SessionId)) {
        $script:Sessions.Remove($SessionId) | Out-Null
    }
}

Export-ModuleMember -Function @(
    'Get-VMConfig','Use-Demo',
    'Get-VMList','Get-VMDetail',
    'Invoke-PowerAction','Set-VMResources',
    'New-VMSnapshot','Remove-VMSnapshot','Restore-VMSnapshot',
    'Set-VMNotes','Get-VMLogs','Get-VMTasks',
    'Disconnect-VCenterIfConnected',
    'Get-PowerCliLog','Clear-PowerCliLog','Test-PowerCliLogEnabled',
    'Get-AuditLog',
    'Load-KnownVCenters','Add-KnownVCenter','Get-KnownVCenters',
    'New-VMSession','Get-VMSession','Remove-VMSession'
)

# ============================================================
#  SESIONES Y VCENTERS CONOCIDOS (estado en disco)
# ============================================================
$script:SessionTimeoutMin = 30

function Get-LogsDir {
    $base = Split-Path -Parent $PSScriptRoot
    $dir  = Join-Path $base $script:Config.AUDIT_DIR
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    return $dir
}

function Get-SessionStorePath { return (Join-Path (Get-LogsDir) 'vcenters.json') }
function Get-SessionsFilePath { return (Join-Path (Get-LogsDir) 'sessions.json') }

function Load-KnownVCenters {
    $path = Get-SessionStorePath
    $list = @()
    if (Test-Path $path) {
        try {
            $raw = Get-Content -Path $path -Raw -ErrorAction Stop
            $arr = $raw | ConvertFrom-Json
            if ($arr) { $list = @($arr | ForEach-Object { [string]$_ } | Where-Object { $_ }) }
        } catch { }
    }
    if ($script:Config.DEMO_MODE -and -not ($list -contains 'vcenter-demo.ejemplo.local')) {
        $list += 'vcenter-demo.ejemplo.local'
        try { ($list | ConvertTo-Json) | Set-Content -Path $path -Encoding UTF8 } catch { }
    }
}

function Save-KnownVCenters {
    param([string[]]$List)
    try { ($List | ConvertTo-Json) | Set-Content -Path (Get-SessionStorePath) -Encoding UTF8 } catch { }
}

function Get-KnownVCenters {
    $path = Get-SessionStorePath
    $list = @()
    if (Test-Path $path) {
        try {
            $raw = Get-Content -Path $path -Raw -ErrorAction Stop
            $arr = $raw | ConvertFrom-Json
            if ($arr) { $list = @($arr | ForEach-Object { [string]$_ } | Where-Object { $_ }) }
        } catch { }
    }
    if ($script:Config.DEMO_MODE -and -not ($list -contains 'vcenter-demo.ejemplo.local')) {
        $list += 'vcenter-demo.ejemplo.local'
        Save-KnownVCenters -List $list
    }
    return @($list)
}

function Add-KnownVCenter {
    param([string]$Server)
    $Server = ([string]$Server).Trim()
    if (-not $Server) { return }
    $list = @(Get-KnownVCenters)
    if (-not ($list -contains $Server)) {
        $list += $Server
        Save-KnownVCenters -List $list
    }
}

function Read-SessionsFile {
    $path = Get-SessionsFilePath
    $map = @{}
    if (Test-Path $path) {
        try {
            $raw = Get-Content -Path $path -Raw -ErrorAction Stop
            if ($raw.Trim()) {
                $obj = $raw | ConvertFrom-Json
                foreach ($p in $obj.PSObject.Properties) {
                    $map[$p.Name] = $p.Value
                }
            }
        } catch { }
    }
    return $map
}

function Write-SessionsFile {
    param([hashtable]$Map)
    try {
        ($Map | ConvertTo-Json -Depth 5) | Set-Content -Path (Get-SessionsFilePath) -Encoding UTF8
    } catch { }
}

function Remove-ExpiredSessions {
    $map = Read-SessionsFile
    $limit = (Get-Date).AddMinutes(-$script:SessionTimeoutMin)
    $changed = $false
    foreach ($k in @($map.Keys)) {
        $last = $map[$k].LastSeen
        if ($last -is [string]) { try { $last = [datetime]$last } catch { } }
        if ($last -lt $limit) { $map.Remove($k) | Out-Null; $changed = $true }
    }
    if ($changed) { Write-SessionsFile -Map $map }
}

function New-VMSession {
    param([string]$User, [string]$Password, [string]$VCenter)
    Remove-ExpiredSessions
    $sid = [guid]::NewGuid().ToString('N')
    $map = Read-SessionsFile
    $map[$sid] = [pscustomobject]@{
        SessionId = $sid
        User      = $User
        VCenter   = $VCenter
        Created   = (Get-Date).ToString('o')
        LastSeen  = (Get-Date).ToString('o')
    }
    Write-SessionsFile -Map $map
    Add-KnownVCenter -Server $VCenter
    return $map[$sid]
}

function Get-VMSession {
    param([string]$SessionId)
    if (-not $SessionId) { return $null }
    Remove-ExpiredSessions
    $map = Read-SessionsFile
    if (-not $map.ContainsKey($SessionId)) { return $null }
    $s = $map[$SessionId]
    $s.LastSeen = (Get-Date).ToString('o')
    $map[$SessionId] = $s
    Write-SessionsFile -Map $map
    return $s
}

function Remove-VMSession {
    param([string]$SessionId)
    if (-not $SessionId) { return }
    $map = Read-SessionsFile
    if ($map.ContainsKey($SessionId)) {
        $map.Remove($SessionId) | Out-Null
        Write-SessionsFile -Map $map
    }
}