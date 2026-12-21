#Requires -Modules Pode

Import-Module Pode -ErrorAction Stop

$BaseDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$global:VMMaintBaseDir = $BaseDir

Import-Module (Join-Path $BaseDir 'core\VMMaint.psm1') -Force -Global

$cfg = Get-VMConfig
Write-Host "DEMO_MODE = $($cfg.DEMO_MODE)" -ForegroundColor Yellow
Write-Host "AuthMode  = $($cfg.AuthMode)" -ForegroundColor Yellow

Start-PodeServer -Threads 1 {

    $cfg = Get-VMConfig

    Add-PodeEndpoint -Address localhost -Port $cfg.WebPort -Protocol Http
    Add-PodeStaticRoute -Path '/public' -Source (Join-Path $global:VMMaintBaseDir 'public')

    $modules = Get-ChildItem -Path (Join-Path $global:VMMaintBaseDir 'modules') -Filter *.ps1 |
        Sort-Object Name
    foreach ($m in $modules) {
        . $m.FullName
        Write-Host "   ✓ Módulo: $($m.BaseName)" -ForegroundColor DarkGray
    }

    try { Load-KnownVCenters } catch { }

    Add-PodeRoute -Method Get -Path '/' -ScriptBlock {
        $WebEvent.Response.Headers['Location'] = '/public/index.html'
        $WebEvent.Response.StatusCode = 302
        $WebEvent.Response.Send()
    }

    Add-PodeRoute -Method Get -Path '/api/health' -ScriptBlock {
        $c = Get-VMConfig
        Write-PodeJsonResponse -StatusCode 200 -Value @{
            ok        = $true
            demo      = [bool]$c.DEMO_MODE
            auth      = $c.AuthMode
            connected = $true
        }
    }

    Register-EngineEvent -SourceIdentifier PowerShell.Exiting -Action {
        try { Disconnect-VCenterIfConnected } catch { }
    } | Out-Null
}