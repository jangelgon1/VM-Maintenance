# ============================================================
#  CONEXIÓN A vCenter
#  - Recupera credenciales de SecretStore (nunca del código)
#  - Soporta Basic (Credential) y OIDC (OAuth -> SAML)
#  - Evita fugas de contraseña en logs de PowerShell
# ============================================================

$script:VC = $null

# ------------------------------------------------------------
#  Utilidad: convertir texto plano a SecureString sin dejar
#  rastro en el log de Operacional de PowerShell.
#  (ConvertTo-SecureString -AsPlainText registra el valor)
# ------------------------------------------------------------
function ConvertTo-SecureStringSafe {
    param([Parameter(Mandatory)][string]$PlainText)
    $sec = New-Object System.Security.SecureString
    foreach ($ch in $PlainText.ToCharArray()) { $sec.AppendChar($ch) }
    $sec.MakeReadOnly()
    return $sec
}

# ------------------------------------------------------------
#  Carga de módulos de almacenamiento seguro (bajo demanda)
# ------------------------------------------------------------
function Ensure-SecretModule {
    if (-not (Get-Module -Name Microsoft.PowerShell.SecretManagement)) {
        Import-Module Microsoft.PowerShell.SecretManagement -ErrorAction Stop
    }
}

# ------------------------------------------------------------
#  Configuración TLS hacia vCenter
# ------------------------------------------------------------
function Set-VCTlsPolicy {
    if (-not (Get-Module -Name VMware.VimAutomation.Core)) {
        Import-Module VMware.VimAutomation.Core -ErrorAction Stop
    }
    Set-PowerCLIConfiguration -InvalidCertificateAction $script:VCTlsAction `
        -Confirm:$false -Scope Session | Out-Null
}

# ------------------------------------------------------------
#  Autenticación Basic: recupera PSCredential de SecretStore
# ------------------------------------------------------------
function Connect-VCenterBasic {
    Ensure-SecretModule

    $cred = Get-Secret -Name $script:VCenterSecretName -AsPSCredential -ErrorAction Stop
    if (-not $cred) {
        throw "No se encontró el secreto '$($script:VCenterSecretName)' en SecretStore. " +
              "Ejecuta Set-Secret -Name '$($script:VCenterSecretName)' -Secret (Get-Credential)"
    }

    Write-Host "🔐 Conectando a $($script:VCenterServer) (Basic, usuario: $($cred.UserName))" -ForegroundColor Cyan
    return Connect-VIServer -Server $script:VCenterServer -Credential $cred -Force
}

# ------------------------------------------------------------
#  Autenticación OIDC: OAuth -> SAML
# ------------------------------------------------------------
function Connect-VCenterOIDC {
    Ensure-SecretModule

    if (-not (Get-Command New-OAuthSecurityContext -ErrorAction SilentlyContinue)) {
        throw "New-OAuthSecurityContext no está disponible. Verifica la versión de PowerCLI (requiere 13.x+)."
    }

    $clientSecret = Get-Secret -Name $script:OIDC.ClientSecretName -AsPlainText -ErrorAction Stop
    if (-not $clientSecret) {
        throw "No se encontró el ClientSecret '$($script:OIDC.ClientSecretName)' en SecretStore."
    }

    Write-Host "🔐 Conectando a $($script:VCenterServer) (OIDC, IdP: $($script:OIDC.TokenEndpointUrl))" -ForegroundColor Cyan

    # 1. Contexto OAuth (la ventana interactiva se abrirá en el navegador)
    $oauth = New-OAuthSecurityContext `
        -TokenEndpointUrl        $script:OIDC.TokenEndpointUrl `
        -AuthorizationEndpointUrl $script:OIDC.AuthorizationEndpointUrl `
        -RedirectUrl             $script:OIDC.RedirectUrl `
        -ClientId                $script:OIDC.ClientId `
        -ClientSecret            $clientSecret

    # 2. Intercambio a SAML
    $saml = New-VISamlSecurityContext `
        -VCenterServer        $script:VCenterServer `
        -OAuthSecurityContext $oauth

    # 3. Conexión final
    return Connect-VIServer -Server $script:VCenterServer -SamlSecurityContext $saml
}

# ------------------------------------------------------------
#  Punto de entrada único (lo que llama la fachada)
# ------------------------------------------------------------
function Connect-VCenterIfNeeded {
    if ($script:VC -and $script:VC.IsConnected) { return $script:VC }

    Set-VCTlsPolicy

    switch ($script:AuthMode) {
        "OIDC"  { $script:VC = Connect-VCenterOIDC }
        "Basic" { $script:VC = Connect-VCenterBasic }
        default { throw "AuthMode no válido: '$($script:AuthMode)'. Usa 'Basic' o 'OIDC'." }
    }
    return $script:VC
}

# ------------------------------------------------------------
#  Desconexión ordenada (útil al parar el servidor)
# ------------------------------------------------------------
function Disconnect-VCenterIfConnected {
    if ($script:VC -and $script:VC.IsConnected) {
        try { Disconnect-VIServer -Server $script:VC -Confirm:$false | Out-Null }
        catch { }
        $script:VC = $null
    }
}
