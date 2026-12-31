# README OPERATIVO - Arsenal Digital

## Que es

`Arsenal_Digital` es la carpeta maestra para construir y auditar dos USB independientes: uno de privacidad basado en Tails y otro de rescate basado en Ventoy.

## Caso de uso extremo

- Equipo comprometido o no confiable: arrancar Tails desde el USB dedicado.
- Equipo que no arranca: usar Ventoy con SystemRescue, Rescuezilla, GParted o Memtest86+.
- Disco con posible fallo: inventariar primero, clonar despues, reparar al final.
- Incidente de campo sin Internet: usar las imagenes ya descargadas y los runbooks incluidos.

## Arranque critico

1. No conectes ambos USB a la vez salvo que sea necesario.
2. Si hay sospecha de malware, no abras archivos del equipo afectado desde Windows anfitrion.
3. Para privacidad, arranca solo el USB Tails dedicado.
4. Para rescate, arranca el USB Ventoy y elige la ISO segun el problema.
5. Documenta cada accion en `USB_RESCATE_VENTOY/case_notes`.

## Protocolo de seguridad

- Verifica hashes antes de mover o grabar imagenes.
- Mantén Tails con persistencia cifrada y passphrase larga.
- Guarda llaves, bases KeePassXC y claves de recuperacion fuera del USB de rescate.
- No mezcles identidad real, administracion de clientes y anonimato en la misma sesion Tails.
- Antes de operar sobre discos, crea inventario y, si hay datos criticos, imagen forense o clon.

## Scripts principales

- `scripts/Prepare-Usb.ps1`: todo seguido, de la descarga a la comprobacion del pendrive. Empieza por aqui.
- `scripts/Build-Arsenal.ps1`: descarga y verifica segun manifiesto.
- `scripts/Verify-Arsenal.ps1`: revalida todos los `.sha256`. Desde Linux, `scripts/verify-arsenal.sh`.
- `scripts/Export-ToUsb.ps1`: copia estructura a unidades USB montadas.
- `scripts/Get-DiskSnapshot.ps1`: inventario no destructivo de discos Windows.
- `scripts/New-RescueCaseLog.ps1`: abre una bitacora de caso.
- `scripts/Backup-UserProfiles.ps1`: backup agresivo de perfiles de usuario.
- `scripts/Secure-WipeDisk.ps1`: borrado seguro de discos físicos con DiskPart.
- `scripts/Download-EmergencyTools.ps1`: automatiza descarga de Sysinternals (evitando falsos positivos).
- `scripts/Get-WindowsISO.ps1`: instrucciones/helpers para obtener ISOs de Windows limpias.
- `scripts/Backup-WindowsDrivers.ps1`: extrae todos los drivers del PC (ideal antes de formatear).
- `scripts/Collect-TriageData.ps1`: recolección en vivo de procesos, red y servicios a CSV.
- `scripts/Test-HardwareHealth.ps1`: diagnóstico S.M.A.R.T de discos y memoria vía WMI.
- `scripts/Initialize-IncidentWorkspace.ps1`: andamiaje rápido de carpetas estructuradas para un caso.
- `scripts/Repair-WindowsSystemFiles.ps1`: automatiza SFC /scannow y DISM RestoreHealth.
- `scripts/Export-EventLogs.ps1`: comprime y exporta logs .evtx de Windows para análisis forense.
- `scripts/Backup-NetworkConfig.ps1`: vuelca tabla de enrutamiento, IPs y firewall a txt.
- `scripts/Export-SystemInventory.ps1`: extrae número de serie, licencia de Windows (Product Key) y software.
- `scripts/Secure-WipeFile.ps1`: trituradora quirúrgica para borrado seguro DoD de archivos/carpetas sueltas.
- `scripts/Start-ArsenalAudit.ps1`: Inicia una transcripción inmutable de la sesión de respuesta a incidentes.
- `scripts/Query-VirusTotal.ps1`: Automatización de Threat Intelligence. Consulta hashes en la API de VT.

- `scripts/Install-ArsenalFolder.ps1`: crea la estructura de carpetas del arsenal.
- `scripts/Install-WindowsFieldKit.ps1`: Sysinternals + MSERT verificando firma Microsoft.
- `scripts/Network-Triage.ps1`: triaje rapido de red en vivo.
- `scripts/Repair-WindowsBoot-Runbook.ps1`: runbook guiado de reparacion de arranque/BCD.
- `scripts/Expand-HardwarePayloads.ps1`: extrae la ISO de Memtest86+ como `grub-memtest.iso` (nombre estable).
- `scripts/Export-ToUsb.ps1`: copia rescate + documentacion offline al USB Ventoy (Tails nunca como archivo).

## Infraestructura de Grado Empresarial (CI/CD)

Este repositorio incorpora **Integración Continua (GitHub Actions)** a través de `.github/workflows/ci.yml`. Cada vez que se suben cambios, los servidores analizan automáticamente la sintaxis de PowerShell (`PSScriptAnalyzer`) y ejecutan `Validate-Arsenal.ps1` para asegurar que ninguna modificación rompe la cadena de confianza.

## Nuevos Módulos Integrados

- **`PLAYBOOKS/`**: Guías rápidas y cheatsheets de actuación (Linux, Redes, Forense, Ransomware, BitLocker, RAW, Bypass Contraseñas, TCPDump, Boot Repair, Edición Registro, Virtualización RawDisk). Ideal para consultar bajo presión.
- **`SECRETS/`**: Protocolo de bóveda segura. Un lugar dedicado para gestionar contraseñas temporales mediante KeePassXC o VeraCrypt sin comprometer texto plano.
- **`INVENTARIO_HARDWARE.md`**: Checklist físico de cables, adaptadores y herramientas necesarias antes de cualquier salida a campo.
- **`USB_AUDITORIA_KALI/`**: (Opcional/Aislado) Estructura preparada para alojar entornos ofensivos, exploits y diccionarios, manteniéndolo separado del entorno de rescate legítimo.
- **`THREAT_HUNTING/`**: Base de conocimientos para YARA rules e Indicadores de Compromiso. Separado para evitar bloqueos por falsos positivos del AV local.


## Validacion de nivel 100

- `scripts/Validate-Arsenal.ps1`: valida scripts, payloads criticos, sidecars, firma de MSERT y documentos obligatorios.
- `scripts/Update-Arsenal.ps1`: actualiza payloads verificados y genera `UPDATE_REPORT_*.md`.
- `TESTED_BOOT_MATRIX.md`: matriz obligatoria de arranque real.
- `OPERATIONAL_ACCEPTANCE_CHECKLIST.md`: checklist antes de considerar el arsenal listo para campo.
- `00_MANIFIESTOS/CHAIN_OF_TRUST.md`: reglas de confianza y excepciones permitidas.
