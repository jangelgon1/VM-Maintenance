#Requires -Modules Pester

BeforeAll {
    $script:ModPath = Join-Path $PSScriptRoot '..\core\VMMaint.psm1'
    if (-not (Test-Path $script:ModPath)) {
        throw "No se encontró el módulo en $script:ModPath"
    }
    Import-Module $script:ModPath -Force -Global

    # Asegurar modo demo para toda la suite
    (Get-VMConfig).DEMO_MODE = $true

    # Limpiar estado de pruebas previas
    try { Clear-PowerCliLog } catch { }
}

Describe 'VMMaint - Configuración y modo demo' {

    It 'Use-Demo devuelve True en modo demo' {
        Use-Demo | Should -BeTrue
    }

    It 'Get-VMList devuelve las 3 VMs demo' {
        $vms = Get-VMList
        $vms.Count | Should -Be 3
        ($vms.Name | Sort-Object) -join ',' | Should -Be 'app-01,db-01,web-01'
    }

    It 'Get-VMDetail devuelve ficha ampliada con notas y snapshots' {
        $d = Get-VMDetail -Name 'web-01'
        $d.Name            | Should -Be 'web-01'
        $d.NumCpu          | Should -Be 4
        $d.MemoryGB        | Should -Be 8
        $d.Notes           | Should -Not -BeNullOrEmpty
        $d.Snapshots.Count | Should -BeGreaterOrEqual 1
        $d.Host            | Should -Not -BeNullOrEmpty
        $d.Cluster         | Should -Not -BeNullOrEmpty
        $d.Datastores      | Should -Not -BeNullOrEmpty
        $d.HardwareVersion | Should -Not -BeNullOrEmpty
        $d.Uptime          | Should -Not -BeNullOrEmpty
    }

    It 'Get-VMDetail lanza error si la VM no existe' {
        { Get-VMDetail -Name 'no-existe' } | Should -Throw
    }
}

Describe 'VMMaint - Energía' {

    It 'Invoke-PowerAction apaga y enciende una VM' {
        Invoke-PowerAction -Name 'web-01' -Action 'stop'
        (Get-VMDetail -Name 'web-01').PowerState | Should -Be 'PoweredOff'

        Invoke-PowerAction -Name 'web-01' -Action 'start'
        (Get-VMDetail -Name 'web-01').PowerState | Should -Be 'PoweredOn'
    }

    It 'Invoke-PowerAction lanza error al arrancar una VM ya encendida' {
        Invoke-PowerAction -Name 'web-01' -Action 'start'
        { Invoke-PowerAction -Name 'web-01' -Action 'start' } | Should -Throw '*ya está encendida*'
    }

    It 'Invoke-PowerAction lanza error al parar una VM ya apagada' {
        Invoke-PowerAction -Name 'web-01' -Action 'stop'
        { Invoke-PowerAction -Name 'web-01' -Action 'stop' } | Should -Throw '*ya está apagada*'
    }

    It 'Invoke-PowerAction lanza error al reiniciar una VM apagada' {
        Invoke-PowerAction -Name 'web-01' -Action 'stop'
        { Invoke-PowerAction -Name 'web-01' -Action 'restart' } | Should -Throw '*está apagada*'
    }
}

Describe 'VMMaint - Recursos' {

    It 'Set-VMResources cambia CPU/memoria cuando la VM está apagada' {
        Invoke-PowerAction -Name 'web-01' -Action 'stop'
        Set-VMResources -Name 'web-01' -NumCpu 6 -MemoryGB 12
        $d = Get-VMDetail -Name 'web-01'
        $d.NumCpu   | Should -Be 6
        $d.MemoryGB | Should -Be 12
    }

    It 'Set-VMResources lanza error si la VM está encendida' {
        Invoke-PowerAction -Name 'web-01' -Action 'start'
        { Set-VMResources -Name 'web-01' -NumCpu 8 -MemoryGB 16 } | Should -Throw '*apaga la VM*'
    }
}

Describe 'VMMaint - Snapshots' {

    It 'New-VMSnapshot crea el snapshot y Remove-VMSnapshot lo elimina' {
        $before = (Get-VMDetail -Name 'app-01').Snapshots.Count
        New-VMSnapshot -Name 'app-01' -SnapName 'test-snap' -Description 'creado por Pester' -Memory $false -Quiesce $false
        $after = (Get-VMDetail -Name 'app-01').Snapshots.Count
        $after | Should -Be ($before + 1)

        Remove-VMSnapshot -Name 'app-01' -SnapName 'test-snap'
        $final = (Get-VMDetail -Name 'app-01').Snapshots.Count
        $final | Should -Be $before
    }

    It 'New-VMSnapshot lanza error si el snapshot ya existe' {
        New-VMSnapshot -Name 'app-01' -SnapName 'dup' -Description '' -Memory $false -Quiesce $false
        { New-VMSnapshot -Name 'app-01' -SnapName 'dup' -Description '' -Memory $false -Quiesce $false } |
            Should -Throw '*Ya existe*'
        Remove-VMSnapshot -Name 'app-01' -SnapName 'dup'
    }

    It 'Restore-VMSnapshot funciona sobre un snapshot existente' {
        { Restore-VMSnapshot -Name 'web-01' -SnapName 'baseline' } | Should -Not -Throw
    }

    It 'Remove-VMSnapshot lanza error si el snapshot no existe' {
        { Remove-VMSnapshot -Name 'web-01' -SnapName 'no-existe' } | Should -Throw '*no encontrado*'
    }
}

Describe 'VMMaint - Notas, logs y tareas' {

    It 'Set-VMNotes actualiza las notas' {
        Set-VMNotes -Name 'db-01' -Notes 'Notas actualizadas por Pester'
        (Get-VMDetail -Name 'db-01').Notes | Should -Be 'Notas actualizadas por Pester'
    }

    It 'Get-VMLogs devuelve líneas del log' {
        $logs = Get-VMLogs -Name 'web-01' -Lines 10
        $logs.Count | Should -BeGreaterThan 0
    }

    It 'Get-VMTasks devuelve tareas recientes' {
        $tasks = Get-VMTasks
        $tasks.Count | Should -BeGreaterThan 0
    }
}

Describe 'VMMaint - PowerCLI log y auditoría' {

    It 'Test-PowerCliLogEnabled refleja la configuración' {
        Test-PowerCliLogEnabled | Should -BeTrue
    }

    It 'Get-PowerCliLog registra el comando al apagar una VM' {
        Clear-PowerCliLog
        Invoke-PowerAction -Name 'web-01' -Action 'stop' -Reason 'prueba pester'
        $log = Get-PowerCliLog -Limit 5
        $log.Count       | Should -BeGreaterThan 0
        $log[0].Command  | Should -Match 'Stop-VM'
        $log[0].Result   | Should -Be 'OK'
        $log[0].Mode     | Should -Be 'DEMO'
    }

    It 'Get-PowerCliLog registra errores con Result=ERROR' {
        Clear-PowerCliLog
        try { Invoke-PowerAction -Name 'web-01' -Action 'stop' } catch { }
        $log = Get-PowerCliLog -Limit 5
        $log[0].Result | Should -Be 'ERROR'
        $log[0].Note   | Should -Match 'apagada'
    }

    It 'Clear-PowerCliLog vacía el registro' {
        Clear-PowerCliLog
        (Get-PowerCliLog).Count | Should -Be 0
    }

    It 'Get-AuditLog devuelve las entradas del día actual' {
        $hoy = (Get-Date).ToString('yyyy-MM-dd')
        $entries = Get-AuditLog -Date $hoy -Limit 50
        $entries.Count | Should -BeGreaterThan 0
    }

    It 'Add-AuditEntry con Reason guarda el motivo' {
        Add-AuditEntry -VmName 'app-01' -Action 'test-action' -Command 'Get-VM' -Result 'OK' -Reason 'motivo-pester'
        $hoy = (Get-Date).ToString('yyyy-MM-dd')
        $entries = Get-AuditLog -Date $hoy -Vm 'app-01' -Limit 50
        ($entries | Where-Object { $_.Reason -eq 'motivo-pester' }).Count | Should -BeGreaterThan 0
    }
}

Describe 'VMMaint - Sesiones y vCenters' {

    It 'New-VMSession en modo demo crea sesión sin vCenter' {
        $s = New-VMSession -User 'tester' -Password 'x' -VCenter 'vcenter-demo.ejemplo.local'
        $s                     | Should -Not -BeNullOrEmpty
        $s.SessionId           | Should -Not -BeNullOrEmpty
        (Get-VMSession -SessionId $s.SessionId).User | Should -Be 'tester'
        Remove-VMSession -SessionId $s.SessionId
        (Get-VMSession -SessionId $s.SessionId) | Should -BeNullOrEmpty
    }

    It 'Get-VMSession devuelve null para un SessionId inexistente' {
        Get-VMSession -SessionId 'no-existe' | Should -BeNullOrEmpty
    }

    It 'Remove-VMSession no falla con SessionId inexistente' {
        { Remove-VMSession -SessionId 'no-existe' } | Should -Not -Throw
    }

    It 'Add-KnownVCenter persiste el vCenter en el desplegable' {
        Add-KnownVCenter -Server 'vc-test.local'
        Get-KnownVCenters | Should -Contain 'vc-test.local'
    }

    It 'Get-KnownVCenters incluye el vCenter demo' {
        Get-KnownVCenters | Should -Contain 'vcenter-demo.ejemplo.local'
    }
}