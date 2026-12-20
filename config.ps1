# ============================================================
#  CONFIGURACIÓN GLOBAL
# ============================================================

# >>> INTERRUPTOR MODO DEMO <<<
#   $true  = modo demo (sin vCenter, datos simulados en memoria)
#   $false = modo real (conecta a vCenter con PowerCLI)
$script:DEMO_MODE = $true

# --- Configuración vCenter (solo se usa si DEMO_MODE = $false) ---
$script:VCenterServer = "vcenter.ejemplo.local"

# --- Modo de autenticación ---
#   "Basic" = usuario/contraseña recuperados de SecretStore
#   "OIDC"  = flujo OAuth -> SAML contra un proveedor OpenID Connect
$script:AuthMode = "Basic"

# --- Basic: nombre del secreto en SecretStore (NO la contraseña) ---
$script:VCenterSecretName = "vcenter-cred"

# --- OIDC: configuración del proveedor de identidad ---
$script:OIDC = @{
    TokenEndpointUrl        = "https://idp.ejemplo.local/oauth2/token"
    AuthorizationEndpointUrl = "https://idp.ejemplo.local/oauth2/authorize"
    RedirectUrl             = "http://localhost:8844/auth"
    ClientId                = "powercli-native"
    ClientSecretName        = "oidc-client-secret"   # Nombre en SecretStore, NO el secreto
}

# --- Configuración del servidor web ---
$script:WebPort = 8080

# --- Comportamiento TLS hacia vCenter ---
#   "Ignore"  = laboratorio (no valida certificado)
#   "Fail"    = producción (valida certificado; requiere CA confiable en el host)
$script:VCTlsAction = "Ignore"
