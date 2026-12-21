
## `CODE_OF_CONDUCT.md`

```markdown
# Código de Conducta

## Nuestro compromiso

En calidad de colaboradores y responsables de este proyecto, nos comprometemos a que la participación en él sea una experiencia libre de acoso para todo el mundo, independientemente de la edad, dimensión corporal, discapacidad visible o invisible, etnia, características sexuales, identidad y expresión de género, nivel de experiencia, educación, nivel socioeconómico, nacionalidad, aspecto físico, raza, religión o identidad y orientación sexual.

Nos comprometemos a actuar e interactuar de forma que contribuyamos a una comunidad abierta, acogedora, diversa, inclusiva y saludable.

## Nuestros estándares

Ejemplos de comportamiento que contribuyen a crear un ambiente positivo:

- Mostrar empatía y amabilidad con el resto de personas
- Respetar opiniones y experiencias diferentes
- Dar y recibir con agradecimiento las críticas constructivas
- Asumir la responsabilidad y disculparse ante quienes se vean afectados por nuestros errores, aprendiendo de la experiencia
- Centrarse en lo que es mejor para la comunidad en general

Ejemplos de comportamiento inaceptable:

- Uso de lenguaje o imágenes sexualizados, y atención o insinuaciones sexuales de cualquier tipo
- Comentarios despectivos, insultos o ataques personales o políticos
- Acoso público o privado
- Publicar información privada de otras personas, como su dirección física o electrónica, sin su permiso explícito
- Otras conductas que puedan considerarse razonablemente inapropiadas en un entorno profesional

## Responsabilidades de aplicación

Los responsables del proyecto son los encargados de aclarar y hacer cumplir nuestros estándares de comportamiento aceptable y tomarán las medidas correctivas apropiadas y justas ante cualquier comportamiento que consideren inapropiado, amenazante, ofensivo o dañino.

## Alcance

Este Código de Conducta se aplica en todos los espacios del proyecto, así como cuando una persona represente oficialmente al proyecto en espacios públicos.

## Aplicación

Los casos de comportamiento abusivo, acosador o inaceptable pueden comunicarse a los responsables del proyecto en `conduct@ejemplo.local`. Todas las quejas se revisarán e investigarán de forma rápida y justa.

## Atribución

Este Código de Conducta está adaptado del [Contributor Covenant](https://www.contributor-covenant.org), versión 2.1.
```

## `CONTRIBUTING.md`

```markdown
# Cómo contribuir

¡Gracias por tu interés en mejorar **VMware Maintenance Tool**! Este documento describe el flujo de trabajo, las convenciones y los requisitos para enviar contribuciones.

## 🧭 Antes de empezar

- Abre un **issue** describiendo el cambio que quieres hacer (bug, mejora, nueva funcionalidad) antes de enviar un PR grande.
- Para cambios pequeños (typos, mejoras de documentación) puedes abrir el PR directamente.
- Revisa el [Código de Conducta](CODE_OF_CONDUCT.md).

## 🛠 Entorno de desarrollo

1. Clona el repositorio:
   ```powershell
   git clone https://github.com/<org>/vmware-maintenance-tool.git
   cd vmware-maintenance-tool
   ```

2. Instala los módulos:
   ```powershell
   Install-Module Pode -Scope CurrentUser -Force
   Install-Module VMware.PowerCLI -Scope CurrentUser -Force
   Install-Module Pester -Scope CurrentUser -Force
   ```

3. Arranca en modo demo (no requiere vCenter):
   ```powershell
   # config.ps1 -> $script:DEMO_MODE = $true
   pwsh -File .\server.ps1
   ```

## 🧱 Estructura del proyecto

- `server.ps1`: arranque, carga de módulos, mensajes.
- `config.ps1`: interruptor demo, `AuthMode`, credenciales (solo nombres).
- `core/`: helpers, conexión, datos demo y fachada.
- `modules/`: rutas de la API (una por funcionalidad).
- `views/` y `public/`: interfaz web.

**Regla de oro**: los módulos de rutas **solo** llaman a la fachada. No usan PowerCLI directamente. Así el modo demo y el real permanecen sincronizados.

## ➕ Añadir una funcionalidad nueva

Ejemplo: "revertir a snapshot".

1. **Fachada** (`core/facade.ps1`):
   ```powershell
   function Restore-VMSnapshot {
       param([string]$Name, [string]$SnapName)
       if (Use-Demo) { Demo-RestoreSnapshot -Name $Name -SnapName $SnapName; return }
       Connect-VCenterIfNeeded | Out-Null
       $vm   = Get-VM -Name $Name -ErrorAction Stop
       $snap = Get-Snapshot -VM $vm -Name $SnapName -ErrorAction Stop
       Set-VM -VM $vm -Snapshot $snap -Confirm:$false | Out-Null
   }
   ```
2. **Datos demo** (`core/demo-data.ps1`): añade `Demo-RestoreSnapshot`.
3. **Ruta** (`modules/snapshots.ps1` o nuevo `modules/restore.ps1`): añade `Add-PodeRoute`.
4. **UI** (`views/index.html`): añade el botón.
5. **Tests** (`tests/`): añade un caso Pester para la nueva función.

## ✅ Convenciones de código

- **PowerShell 7.4+**. Usa `[Parameter(Mandatory)]` y validaciones siempre que sea posible.
- **Funciones en PascalCase-Verbo** (`Get-VMDetail`, `Invoke-PowerAction`).
- **Un archivo por responsabilidad**. Nada de módulos gigantes.
- **Sin credenciales en el código**. Si necesitas un secreto, va a SecretStore.
- **Mensajes de error claros** en español o inglés, pero coherentes.
- **Idioma**: la documentación y la interfaz están en español; el código y los identificadores en inglés.

## 🧪 Tests

```powershell
Invoke-Pester
```

Los tests del modo demo corren sin vCenter. Los tests del modo real se marcan con `-Tag Integration` y requieren un vCenter accesible.

## 📝 Commits

Usamos [Conventional Commits](https://www.conventionalcommits.org/):

```text
feat(snapshots): añadir endpoint para revertir snapshot
fix(power): corregir mensaje cuando la VM ya está encendida
docs(readme): actualizar sección de OIDC
chore(deps): actualizar Pode a 2.10
```

Tipos habituales: `feat`, `fix`, `docs`, `chore`, `refactor`, `test`.

## 🔀 Pull Requests

- Un PR por cambio lógico. Si toca varios temas, sepáralo.
- Rellena la plantilla del PR (se incluye en `.github/PULL_REQUEST_TEMPLATE.md`).
- Asegúrate de que los tests pasan y el modo demo sigue funcionando.
- Si añades una función, actualiza el `README.md` y, si procede, el roadmap.
- El PR debe ser revisado por al menos una persona mantenedora antes de fusionarse.

## 🐛 Reportar bugs

Abre un issue con la plantilla de bug e incluye:

- Versión de PowerShell (`pwsh --version`)
- Versión de Pode y PowerCLI
- Modo (`DEMO_MODE` true/false, `AuthMode`)
- Pasos para reproducir
- Comportamiento esperado vs. observado
- Logs relevantes (sin datos sensibles)

## 💡 Sugerir mejoras

Abre un issue con la plantilla de feature request describiendo el caso de uso y la propuesta.

## 📜 Licencia

Al contribuir aceptas que tus aportes se publiquen bajo la licencia MIT del proyecto.
```

## `.github/PULL_REQUEST_TEMPLATE.md`

```markdown
## Descripción

<!-- Qué cambia este PR y por qué. -->

## Tipo de cambio

- [ ] Bug fix
- [ ] Nueva funcionalidad
- [ ] Mejora de documentación
- [ ] Refactor
- [ ] Otro (describir)

## ¿Cómo se ha probado?

- [ ] `Invoke-Pester` pasa en local
- [ ] Modo demo funciona (si aplica)
- [ ] Modo real probado contra vCenter (si aplica)

## Checklist

- [ ] He actualizado el `README.md` si era necesario
- [ ] He añadido tests para la nueva funcionalidad
- [ ] No he incluido credenciales ni datos sensibles
- [ ] El código sigue las convenciones de `CONTRIBUTING.md`
```

## `.github/ISSUE_TEMPLATE/bug_report.md`

```markdown
---
name: Bug report
about: Reportar un comportamiento inesperado
title: "[BUG] "
labels: bug
---

## Descripción

<!-- Qué ocurre y qué esperabas que ocurriera. -->

## Pasos para reproducir

1.
2.
3.

## Entorno

- PowerShell: <!-- pwsh --version -->
- Pode:
- PowerCLI:
- `DEMO_MODE`: <!-- true / false -->
- `AuthMode`: <!-- Basic / OIDC -->

## Logs relevantes

<!-- Sin datos sensibles. -->
```

## `.github/ISSUE_TEMPLATE/feature_request.md`

```markdown
---
name: Feature request
about: Proponer una nueva funcionalidad o mejora
title: "[FEAT] "
labels: enhancement
---

## Caso de uso

<!-- Qué problema resuelve. -->

## Propuesta

<!-- Cómo imaginas la solución. -->

## Alternativas consideradas

<!-- Otras opciones que hayas pensado. -->
```

## `.github/workflows/pester.yml`

```yaml
name: Pester

on:
  push:
    branches: [ main ]
  pull_request:
    branches: [ main ]

jobs:
  test:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v4

      - name: Instalar PowerShell 7
        uses: PowerShell/Setup-PowerShell@v2
        with:
          version: '7.4.x'

      - name: Instalar Pester
        shell: pwsh
        run: |
          Install-Module Pester -Scope CurrentUser -Force -SkipPublisherCheck
          Install-Module Pode  -Scope CurrentUser -Force

      - name: Ejecutar tests
        shell: pwsh
        run: |
          Invoke-Pester -Path ./tests -CI
```

## `CHANGELOG.md`

```markdown
# Changelog

Todos los cambios relevantes del proyecto se documentan en este archivo.
El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/)
y el proyecto usa [Semantic Versioning](https://semver.org/lang/es/).

## [Unreleased]

### Añadido
- Endpoint `/api/health` (pendiente)

## [0.1.0] - 2026-12-20

### Añadido
- Interfaz web para operaciones de energía, snapshots, recursos y logs.
- Modo demo controlado por `$script:DEMO_MODE` en `config.ps1`.
- Autenticación Basic vía SecretStore y ruta OIDC (OAuth → SAML).
- Carga automática de módulos en `modules/`.
- Fachada en `core/facade.ps1` que unifica demo y real.
- Documentación, código de conducta, guía de contribución.
```

## `.editorconfig`

```ini
root = true

[*]
charset = utf-8
end_of_line = lf
insert_final_newline = true
trim_trailing_whitespace = true
indent_style = space
indent_size = 4

[*.{html,css,js,json,yml,yaml,md}]
indent_size = 2

[*.ps1]
indent_size = 4
```

## `.github/CODEOWNERS`

```text
# Revisores por defecto
* @<org>/vm-maint-maintainers
```

---

## Cómo subirlo a GitHub

```powershell
git init
git add .
git commit -m "chore: initial commit"
git branch -M main
git remote add origin https://github.com/<org>/vmware-maintenance-tool.git
git push -u origin main
```

Con esto tienes el repositorio con: README con badges, licencia MIT, `.gitignore` que bloquea secretos y logs, código de conducta, guía de contribución, plantillas de PR/issue, workflow de Pester y changelog. Si quieres, el siguiente paso natural sería crear los tests Pester (`tests/`) que el workflow espera encontrar. ¿Los añadimos?
