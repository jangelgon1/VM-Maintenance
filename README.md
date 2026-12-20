# 🛠 VMware Maintenance Tool

[![PowerShell](https://img.shields.io/badge/PowerShell-7.4%2B-5391FE?logo=powershell&logoColor=white)](https://github.com/PowerShell/PowerShell)
[![Pode](https://img.shields.io/badge/Pode-Web%20Framework-4B8BBE)](https://github.com/Badgerati/Pode)
[![PowerCLI](https://img.shields.io/badge/PowerCLI-13.x-607078?logo=vmware&logoColor=white)](https://developer.broadcom.com/powercli)
[![vSphere](https://img.shields.io/badge/vSphere-8.0%2B-607078)](https://www.vmware.com/products/vsphere.html)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)

Aplicación web ligera para que un operador realice tareas básicas de mantenimiento sobre máquinas virtuales en **vSphere 8+** desde el navegador.

## ✨ Funcionalidades

- ⚡ **Energía**: arrancar, parar y reiniciar VMs
- ⚙️ **Recursos**: ampliar CPU y memoria (con aviso de hot-add)
- 📸 **Snapshots**: crear, listar y eliminar snapshots
- 📋 **Logs**: ver las últimas líneas de `vmware.log`
- 🕒 **Tareas**: historial reciente de operaciones en vCenter
- 🟡 **Modo demo**: probar toda la interfaz sin conexión a vCenter
- 🔐 **Seguridad**: credenciales en SecretStore, nunca en el código
- 🔑 **OIDC ready**: ruta de migración a proveedores OpenID Connect

## 🏗 Arquitectura

```text
vm-maintenance/
├── server.ps1              # Punto de entrada (Pode)
├── config.ps1              # DEMO_MODE + AuthMode + vCenter
├── core/
│   ├── helpers.ps1         # Utilidades (JSON, body parsing)
│   ├── connection.ps1      # Conexión vCenter (Basic / OIDC)
│   ├── demo-data.ps1       # Datos simulados en memoria
│   └── facade.ps1          # Fachada que unifica demo y real
├── modules/                # Rutas de la API (una por funcionalidad)
│   ├── vms.ps1
│   ├── power.ps1
│   ├── resources.ps1
│   ├── snapshots.ps1
│   ├── logs.ps1
│   └── tasks.ps1
├── views/
│   └── index.html          # Interfaz de operador
└── public/
    └── style.css
```

La **fachada** (`core/facade.ps1`) es la clave: los módulos de rutas solo llaman a funciones como `Get-VMList`, `Invoke-PowerAction`, `New-VMSnapshot`… y la fachada decide si usa PowerCLI o los datos demo. Añadir una función nueva = crear un archivo en `modules/` + añadir su función a la fachada.

## 🚀 Inicio rápido

### 1. Requisitos

- PowerShell **7.4+** (`pwsh`)
- Módulos:
  ```powershell
  Install-Module Pode -Scope CurrentUser -Force
  Install-Module VMware.PowerCLI -Scope CurrentUser -Force
  ```
- Para el modo real, además:
  ```powershell
  Install-Module Microsoft.PowerShell.SecretStore -Force
  Install-Module Microsoft.PowerShell.SecretManagement -Force
  ```

### 2. Probar en modo demo (sin vCenter)

Edita `config.ps1`:

```powershell
$script:DEMO_MODE = $true
```

Y arranca:

```powershell
pwsh -File .\server.ps1
```

Abre <http://localhost:8080> y verás el badge **🟡 MODO DEMO** con las VMs simuladas `web-01`, `db-01` y `app-01`.

### 3. Pasar a modo real

#### 3.1 Guardar las credenciales en SecretStore (una sola vez)

```powershell
Register-SecretVault -Name SecretStore `
    -ModuleName Microsoft.PowerShell.SecretStore -DefaultVault
Set-SecretStoreConfiguration -Authentication Password -Interaction None -Confirm:$false

Set-Secret -Name "vcenter-cred" `
    -Secret (Get-Credential -UserName "svc-vmapp@vsphere.local")
```

#### 3.2 Configurar `config.ps1`

```powershell
$script:DEMO_MODE        = $false
$script:AuthMode         = "Basic"
$script:VCenterServer    = "vcenter.ejemplo.local"
$script:VCenterSecretName = "vcenter-cred"
$script:VCTlsAction      = "Fail"   # "Ignore" solo en laboratorio
```

#### 3.3 Arrancar

```powershell
pwsh -File .\server.ps1
```

### 4. Autenticación OIDC (opcional)

Para entornos con MFA / proveedor de identidad externo:

```powershell
Set-Secret -Name "oidc-client-secret" -Secret (Read-Host "ClientSecret OIDC" -AsSecureString)
```

Y en `config.ps1`:

```powershell
$script:AuthMode = "OIDC"
$script:OIDC = @{
    TokenEndpointUrl         = "https://idp.ejemplo.local/oauth2/token"
    AuthorizationEndpointUrl = "https://idp.ejemplo.local/oauth2/authorize"
    RedirectUrl              = "http://localhost:8844/auth"
    ClientId                 = "powercli-native"
    ClientSecretName         = "oidc-client-secret"
}
```

Al arrancar, PowerCLI abrirá una ventana de navegador para completar el flujo OAuth y a continuación creará el contexto SAML.

## 📡 API

| Método | Ruta | Descripción |
|---|---|---|
| `GET` | `/api/mode` | Devuelve si está en modo demo |
| `GET` | `/api/vms` | Lista de VMs |
| `GET` | `/api/vms/:name` | Detalle de una VM (incluye snapshots) |
| `POST` | `/api/vms/:name/power` | `{ "action": "start\|stop\|restart" }` |
| `PATCH` | `/api/vms/:name/resources` | `{ "numCpu": 4, "memoryGB": 8 }` |
| `POST` | `/api/vms/:name/snapshots` | `{ "name": "...", "description": "...", "memory": false, "quiesce": false }` |
| `DELETE` | `/api/vms/:name/snapshots/:snap` | Elimina un snapshot |
| `GET` | `/api/vms/:name/logs?lines=50` | Últimas líneas de `vmware.log` |
| `GET` | `/api/tasks` | Tareas recientes de vCenter |

Todas las respuestas son JSON con la forma `{ "ok": true|false, ... }`.

## 🔒 Seguridad

- **Sin credenciales en el código**: `config.ps1` solo contiene nombres de secretos.
- **SecretStore**: contraseñas cifradas con DPAPI/Windows Credential Manager, aisladas por máquina y usuario.
- **Sin fugas en logs**: la conversión a `SecureString` se hace carácter por carácter para evitar `ConvertTo-SecureString -AsPlainText` en el registro de Operacional.
- **TLS estricto**: `VCTlsAction = "Fail"` en producción valida el certificado de vCenter.
- **Desconexión ordenada**: al detener el servidor se cierra la sesión de vCenter.

## 🧩 Añadir una función nueva

1. Añade la función a `core/facade.ps1` (rama demo + rama real).
2. Crea `modules/<nombre>.ps1` con sus `Add-PodeRoute`.
3. Añade el botón/panel en `views/index.html`.

`server.ps1` carga automáticamente todos los `.ps1` de `modules/`.

## 🗺 Roadmap

- [ ] Endpoint `/api/health` con estado de conexión
- [ ] Revertir a snapshot
- [ ] Sesiones SAML por usuario para OIDC en modo multiusuario
- [ ] Exportar logs a archivo
- [ ] Tests con Pester

## 🤝 Contribuir

Las contribuciones son bienvenidas. Consulta [CONTRIBUTING.md](CONTRIBUTING.md) y el [Código de Conducta](CODE_OF_CONDUCT.md).

## 📄 Licencia

Distribuido bajo licencia MIT. Ver [LICENSE](LICENSE).

## ⚠️ Aviso

Herramienta pensada para operadores con permisos sobre el inventario de vSphere. No es un producto oficial de Broadcom/VMware.
