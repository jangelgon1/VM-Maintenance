#Requires -Modules Pode

# ============================================================
#  PUNTO DE ENTRADA — Servidor de mantenimiento VMware
#  - Carga config.ps1 (interruptor DEMO + AuthMode)
#  - Carga el núcleo (helpers, connection, demo-data, facade)
#  - Registra automáticamente todos los módulos de modules/
#  - Sirve la interfaz en views/index.html
# ============================================================

Import-Module Pode -ErrorAction Stop

# 1. Configuración global
. "$PSScriptRoot\config.ps1"

# 2. Núcleo
. "$PSScriptRoot\core\helpers.ps1"
. "$PSScriptRoot\core\connection.ps1"
. "$PSScriptRoot\core\demo-data.ps1"
. "$PSScriptRoot\core\facade.ps1"

# 3. (Opcional) Módulos de utilidades que no son rutas
#    Si en el futuro añades algo como core/logging.ps1, cárgalo aquí.

Start-PodeServer -Threads 4 {

    # --------------------------------------------------------
    #  Endpoint HTTP
    # --------------------------------------------------------
    Add-PodeEndpoint -Address * -Port $script:WebPort -Protocol Http

    # --------------------------------------------------------
    #  Registro automático de módulos de rutas
    #  Cada archivo en modules/*.ps1 se dota (dot-source) y
    #  registra sus propias Add-PodeRoute.
    # --------------------------------------------------------
    $modulesPath = Join-Path $PSScriptRoot "modules"
    if (Test-Path $modulesPath) {
        $moduleFiles = Get-ChildItem -Path $modulesPath -Filter *.ps1 | Sort-Object Name
        foreach ($file in $moduleFiles) {
            try {
                . $file.FullName
                Write-Host "   ✓ Módulo cargado: $($file.BaseName)" -ForegroundColor DarkGray
            } catch {
                Write-Host "   ✗ Error cargando $($file.Name): $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    } else {
        Write-Host "   ⚠ No se encontró la carpeta 'modules'. La API no tendrá rutas." -ForegroundColor Yellow
    }

    # --------------------------------------------------------
    #  Interfaz web
    # --------------------------------------------------------
    Add-PodeRoute -Method Get -Path '/' -ScriptBlock {
        Write-PodeViewResponse -Path 'index'
    }

    # --------------------------------------------------------
    #  Desconexión ordenada al detener el servidor
    # --------------------------------------------------------
    Register-EngineEvent -SourceIdentifier PowerShell.Exiting -Action {
        try {
            if (Get-Command Disconnect-VCenterIfConnected -ErrorAction SilentlyContinue) {
                Disconnect-VCenterIfConnected
            }
        } catch { }
    } | Out-Null

    # --------------------------------------------------------
    #  Mensajes de arranque
    # --------------------------------------------------------
    Write-Host ""
    Write-Host "======================================================" -ForegroundColor Cyan
    Write-Host "  Servidor de mantenimiento VMware" -ForegroundColor Cyan
    Write-Host "======================================================" -ForegroundColor Cyan

    if ($script:DEMO_MODE) {
        Write-Host "  Modo:      🟡 DEMO (sin conexión a vCenter)" -ForegroundColor Yellow
        Write-Host "  Datos:     simulados en memoria (web-01, db-01, app-01)" -ForegroundColor DarkGray
    } else {
        Write-Host "  Modo:      🟢 REAL" -ForegroundColor Green
        Write-Host "  vCenter:   $($script:VCenterServer)" -ForegroundColor DarkGray
        Write-Host "  AuthMode:  $($script:AuthMode)" -ForegroundColor DarkGray
        if ($script:AuthMode -eq "OIDC") {
            Write-Host "  IdP:       $($script:OIDC.TokenEndpointUrl)" -ForegroundColor DarkGray
        } else {
            Write-Host "  Secreto:   $($script:VCenterSecretName) (SecretStore)" -ForegroundColor DarkGray
        }
        Write-Host "  TLS:       $($script:VCTlsAction)" -ForegroundColor DarkGray
    }

    Write-Host "  URL:       http://localhost:$($script:WebPort)" -ForegroundColor Cyan
    Write-Host "======================================================" -ForegroundColor Cyan
    Write-Host ""
}
