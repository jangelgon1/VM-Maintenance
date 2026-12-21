## [0.2.0] - 2026-12-21

### Añadido
- Login por operador con vCenter desplegable y sesión por cookie HttpOnly.
- Persistencia de vCenters en `logs/vcenters.json`.
- Ventana PowerCLI integrada (plegable, desactivable con `SHOW_POWERCLI_LOG`).
- Auditoría diaria en `logs/audit-YYYY-MM-DD.jsonl` con usuario, comando, resultado y motivo.
- Ficha ampliada de VM: host, clúster, datastores, VMware Tools, HW versión y uptime.
- Modal de confirmación con campo de motivo.
- Suite Pester (28 tests) cubriendo modo demo, sesiones, vCenters, auditoría y PowerCLI log.

### Corregido
- Rutas duplicadas de `/api/tasks` y `/api/vms/.../snapshots/.../restore`.
- Error de `Set-PodeCookie` por parámetros no soportados en Pode 2.14.2 (ahora usa `-Name`, `-Value`, `-HttpOnly`).
- `SyntaxError` en el JS de `toggleAudit` (`-not` de PowerShell colado).
- Validación de estado en energía (arrancar encendida, parar apagada, reiniciar apagada).