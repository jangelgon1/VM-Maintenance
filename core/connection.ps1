$script:VC = $null

function ConvertTo-SecureStringSafe {
    param([Parameter(Mandatory)][string]$PlainText)
    $sec = New-Object System.Security.SecureString
    foreach ($ch in $PlainText.ToCharArray()) { $sec.AppendChar($ch) }
    $sec.MakeReadOnly()
    return $sec
}

function Ensure-SecretModule {
    if (-not (Get-Module -Name Microsoft.PowerShell.SecretManagement)) {
        Import-Module Microsoft.PowerShell.SecretManagement -ErrorAction Stop
    }
}

function Set-VCTlsPolicy {
    if (-not (Get-Module -Name VMware.VimAutomation.Core)) {
        Import-Module VMware.VimAutomation.Core -ErrorAction Stop
    }
    Set-PowerCLIConfiguration -InvalidCertificateAction $global:VMConfig.VCTlsAction `
        -Confirm:$false -Scope Session | Out-Null
}

function Connect-VCenterBasic {
    Ensure-SecretModule
    $cred = Get-Secret -Name $global:VMConfig.VCenterSecretName -AsPSCredential -ErrorAction Stop
    if (-not $cred) {
        throw "No se encontró el secreto '$($global:VMConfig.VCenterSecretName)' en SecretStore."
    }
    return Connect-VIServer -Server $global:VMConfig.VCenterServer -Credential $cred -Force
}

function Connect-VCenterOIDC {
    Ensure-SecretModule
    $clientSecret = Get-Secret -Name $global:VMConfig.OIDC.ClientSecretName -AsPlainText -ErrorAction Stop
    $oauth = New-OAuthSecurityContext `
        -TokenEndpointUrl         $global:VMConfig.OIDC.TokenEndpointUrl `
        -AuthorizationEndpointUrl $global:VMConfig.OIDC.AuthorizationEndpointUrl `
        -RedirectUrl              $global:VMConfig.OIDC.RedirectUrl `
        -ClientId                 $global:VMConfig.OIDC.ClientId `
        -ClientSecret             $clientSecret
    $saml = New-VISamlSecurityContext `
        -VCenterServer        $global:VMConfig.VCenterServer `
        -OAuthSecurityContext $oauth
    return Connect-VIServer -Server $global:VMConfig.VCenterServer -SamlSecurityContext $saml
}

function Connect-VCenterIfNeeded {
    if ($script:VC -and $script:VC.IsConnected) { return $script:VC }
    Set-VCTlsPolicy
    switch ($global:VMConfig.AuthMode) {
        "OIDC"  { $script:VC = Connect-VCenterOIDC }
        "Basic" { $script:VC = Connect-VCenterBasic }
        default { throw "AuthMode no válido: '$($global:VMConfig.AuthMode)'." }
    }
    return $script:VC
}

function Disconnect-VCenterIfConnected {
    if ($script:VC -and $script:VC.IsConnected) {
        try { Disconnect-VIServer -Server $script:VC -Confirm:$false | Out-Null } catch { }
        $script:VC = $null
    }
}