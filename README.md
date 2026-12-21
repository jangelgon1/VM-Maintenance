# 🛠 VMware Maintenance Tool

[![PowerShell](https://img.shields.io/badge/PowerShell-7.4%2B-5391FE?logo=powershell&logoColor=white)](https://github.com/PowerShell/PowerShell)
[![Pode](https://img.shields.io/badge/Pode-Web%20Framework-4B8BBE)](https://github.com/Badgerati/Pode)
[![PowerCLI](https://img.shields.io/badge/PowerCLI-13.x-607078?logo=vmware&logoColor=white)](https://developer.broadcom.com/powercli)
[![vSphere](https://img.shields.io/badge/vSphere-8.0%2B-607078)](https://www.vmware.com/products/vsphere.html)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)

Aplicación web ligera para que un operador realice tareas básicas de mantenimiento sobre máquinas virtuales en **vSphere 8+** desde el navegador.

## ✨ Funcionalidades

- 🔐 **Login por operador** con usuario, contraseña y vCenter (desplegable con memoria de servidores)
- ⚡ **Energía**: arrancar, parar y reiniciar VMs (con validación de estado)
- ⚙️ **Recursos**: ampliar CPU y memoria (con aviso de hot-add)
- 📸 **Snapshots**: crear, listar, eliminar y restaurar
- 📝 **Notas** de la VM editables
- 📋 **Logs**: últimas líneas de `vmware.log`
- 🕒 **Tareas recientes** de vCenter
- 🧾 **Ventana PowerCLI**: muestra los comandos lanzados (desactivable)
- 📚 **Auditoría**: histórico diario en JSONL con usuario y motivo
- 🟡 **Modo demo**: probar toda la interfaz sin conexión a vCenter
- 🌗 **Tema claro/oscuro** persistente

## 🏗 Arquitectura

```text
vm-maintenance/
├── server.ps1              # Punto de entrada (Pode) y rutas raíz
├── core/
│   └── VMMaint.psm1        # Configuración, demo, fachada, sesiones, auditoría
├── modules/                # Rutas de la API (una por funcionalidad)
│   ├── audit.ps1           # GET /api/audit
│   ├── logs.ps1            # GET /api/vms/:name/logs
│   ├── power.ps1           # POST /api/vms/:name/power
│   ├── powercli-log.ps1    # GET/DELETE /api/powercli-log
│   ├── resources.ps1       # PATCH /api/vms/:name/resources
│   ├── session.ps1         # /api/session, /api/vcenters
│   ├── snapshots.ps1       # snapshots + restore
│   ├── tasks.ps1           # GET /api/tasks
│   └── vms.ps1             # /api/mode, /api/vms, /api/vms/:name, /notes
├── public/
│   ├── index.html          # Interfaz de operador (login + app)
│   └── style.css           # Estilos (temas claro/oscuro)
├── logs/                   # Auditoría, vcenters.json, sessions.json (no en git)
└── tests/
    └── VMMaint.Tests.ps1   # Suite Pester
```

La **fachada** (`core\VMMaint.psm1`) unifica el modo demo y el real. Los módulos de rutas solo llaman a funciones de la fachada (`Get-VMList`, `Invoke-PowerAction`, `New-VMSnapshot`, etc.), y la fachada decide internamente si usa PowerCLI o los datos demo. Las sesiones y la lista de vCenters se persisten en `logs/` para sobrevivir entre reinicios.

## 🚀 Inicio rápido

### 1. Requisitos

- PowerShell **7.4+** (`pwsh`)
- Módulos:
  ```powershell
  Install-Module Pode -Scope CurrentUser -Force
  Install-Module VMware.PowerCLI -Scope CurrentUser -Force
  ```
- Para ejecutar los tests:
  ```powershell
  Install-Module Pester -Scope CurrentUser -Force
  ```

### 2. Probar en modo demo (sin vCenter)

En `core\VMMaint.psm1`, deja:

```powershell
DEMO_MODE = $true
```

Arranca:

```powershell
.\server.ps1
```

Abre <http://localhost:8090/>. Verás la pantalla de login:

- **vCenter**: `vcenter-demo.ejemplo.local` (precargado en modo demo)
- **Usuario**: cualquiera (ej. `demo`)
- **Contraseña**: cualquiera (ej. `demo`)

Al pulsar **Entrar** se carga la interfaz con las VMs simuladas `web-01`, `db-01` y `app-01`.

> Nota: `server.ps1` escucha en `localhost` para no requerir privilegios de administrador. Si necesitas exponerlo en red (`-Address *`), ejecuta la consola como administrador.

### 3. Pasar a modo real (vCenter)

En `core\VMMaint.psm1`:

```powershell
DEMO_MODE   = $false
VCTlsAction = "Fail"    # "Ignore" solo en laboratorio
```

Arranca `.\server.ps1`. En la pantalla de login:

1. Añade tu vCenter con el campo de texto y el botón **Añadir** (se guarda en `logs\vcenters.json` para próximos accesos).
2. Introduce tu usuario y contraseña de vSphere.
3. Pulsa **Entrar**.

> **Estado actual**: el login en modo real aún no valida contra vCenter (Paso 1: puerta de acceso y lista de vCenters). La conexión real por operador (`Connect-VIServer` con las credenciales introducidas y `SessionId` en la fachada) está planificada como **Paso 2** en el roadmap.

### 4. Cómo se guardan las cosas

| Archivo | Contenido | Se sube a git |
|---|---|---|
| `logs\vcenters.json` | Lista de vCenter usados (solo hostnames) | ❌ |
| `logs\sessions.json` | Sesiones activas (usuario, vCenter, timestamps) | ❌ |
| `logs\audit-YYYY-MM-DD.jsonl` | Auditoría diaria de operaciones | ❌ |

Las contraseñas **nunca** se guardan en disco.

## 📡 API

| Método | Ruta | Descripción |
|---|---|---|
| `POST` | `/api/session` | Login `{ user, password, vcenter }` → cookie `vmmaint_sid` |
| `POST` | `/api/session/logout` | Cerrar sesión |
| `GET` | `/api/session` | Estado de la sesión actual |
| `GET` | `/api/vcenters` | Lista de vCenter conocidos |
| `POST` | `/api/vcenters` | Añadir vCenter `{ vcenter }` |
| `GET` | `/api/mode` | Indica si está en modo demo |
| `GET` | `/api/vms` | Lista de VMs |
| `GET` | `/api/vms/:name` | Detalle de una VM (incluye snapshots, host, clúster, datastores…) |
| `POST` | `/api/vms/:name/power` | `{ action: "start\|stop\|restart", reason }` |
| `PATCH` | `/api/vms/:name/resources` | `{ numCpu, memoryGB, reason }` |
| `PATCH` | `/api/vms/:name/notes` | `{ notes, reason }` |
| `POST` | `/api/vms/:name/snapshots` | `{ name, description, memory, quiesce, reason }` |
| `DELETE` | `/api/vms/:name/snapshots/:snap` | Elimina un snapshot |
| `POST` | `/api/vms/:name/snapshots/:snap/restore` | Restaura la VM al snapshot |
| `GET` | `/api/vms/:name/logs?lines=50` | Últimas líneas de `vmware.log` |
| `GET` | `/api/tasks` | Tareas recientes de vCenter |
| `GET` | `/api/powercli-log?limit=100` | Comandos PowerCLI registrados |
| `DELETE` | `/api/powercli-log` | Limpia el registro |
| `GET` | `/api/audit?date=YYYY-MM-DD&vm=&limit=200` | Auditoría del día |
| `GET` | `/api/health` | Estado básico (público) |

Todas las respuestas son JSON con la forma `{ "ok": true|false, ... }`.

## 🔒 Seguridad

- **Contraseñas nunca en disco**: solo viven en la sesión de PowerCLI mientras el operador está conectado.
- **Cookie de sesión `HttpOnly`** (`vmmaint_sid`), caducidad por inactividad (30 min).
- **Lista de vCenter** en `logs\vcenters.json` (solo hostnames, sin credenciales).
- **TLS estricto** con `VCTlsAction = "Fail"` y CA de vCenter importada en el host.
- **Auditoría diaria** con usuario, operación, comando y motivo opcional.
- **Sin fugas en logs**: la conversión a `SecureString` se hace carácter por carácter.

## 🧩 Añadir una función nueva

1. Añade la función a `core\VMMaint.psm1` (ramas demo + real) y expórtala en `Export-ModuleMember`.
2. Crea `modules\<nombre>.ps1` con sus `Add-PodeRoute` llamando a esa función.
3. Añade el botón/panel en `public\index.html`.
4. Añade tests en `tests\VMMaint.Tests.ps1`.

`server.ps1` carga automáticamente todos los `.ps1` de `modules\`.

## 🧪 Tests

```powershell
Invoke-Pester -Path .\tests\VMMaint.Tests.ps1 -Output Detailed
```

Los tests cubren el modo demo (no requieren vCenter): listado, detalle, energía con validación de estado, recursos, snapshots, notas, logs, tareas, auditoría, PowerCLI log, sesiones y vCenters.

## 🗺 Roadmap

- [x] Interfaz web para energía, recursos, snapshots, logs, tareas y notas
- [x] Modo demo aislado con interruptor `DEMO_MODE`
- [x] Ventana PowerCLI y auditoría diaria JSONL
- [x] Login por operador con vCenter desplegable y sesión por cookie
- [ ] **Paso 2**: conexión real a vCenter por operador (`Connect-VIServer` en login) y `SessionId` en la fachada
- [ ] Endpoint `/api/health` con `connected` y `sessionAge`
- [ ] Tareas largas en segundo plano (`-RunAsync` + `GET /api/jobs/:id`)
- [ ] Búsqueda/filtro de VMs y ordenación de tareas
- [ ] Acciones adicionales: migrar VM, apagar invitado, exportar ficha a CSV

## 🤝 Contribuir

Las contribuciones son bienvenidas. Consulta [CONTRIBUTING.md](CONTRIBUTING.md) y el [Código de Conducta](CODE_OF_CONDUCT.md).

## 📄 Licencia

Distribuido bajo licencia MIT. Ver [LICENSE](LICENSE).

## ⚠️ Aviso

Herramienta pensada para operadores con permisos sobre el inventario de vSphere. No es un producto oficial de Broadcom/VMware.