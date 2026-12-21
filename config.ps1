# ============================================================
#  CONFIGURACIÓN GLOBAL
# ============================================================

$script:DEMO_MODE = $true                     # true = demo, false = vCenter real
$script:VCenterServer = "vcenter.ejemplo.local"
$script:AuthMode = "Basic"                    # "Basic" | "OIDC"
$script:VCenterSecretName = "vcenter-cred"
$script:OIDC = @{
    TokenEndpointUrl         = "https://idp.ejemplo.local/oauth2/token"
    AuthorizationEndpointUrl = "https://idp.ejemplo.local/oauth2/authorize"
    RedirectUrl              = "http://localhost:8844/auth"
    ClientId                 = "powercli-native"
    ClientSecretName         = "oidc-client-secret"
}
$script:WebPort = 8080
$script:VCTlsAction = "Ignore"

# Exportar a global para que Pode lo vea en sus hilos
$global:VMConfig = @{
    DEMO_MODE         = $script:DEMO_MODE
    VCenterServer     = $script:VCenterServer
    AuthMode          = $script:AuthMode
    VCenterSecretName = $script:VCenterSecretName
    OIDC              = $script:OIDC
    WebPort           = $script:WebPort
    VCTlsAction       = $script:VCTlsAction
}