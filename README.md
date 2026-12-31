# Emergency Toolkit USB

Kit de rescate y privacidad en USB, reproducible desde fuentes oficiales con verificación SHA-256. En git solo viven scripts, manifiesto y documentación: ningún binario ni ISO se sube al repo.

## Los tres USB (no mezclar)

| USB | Para qué | Tamaño recomendado |
| --- | --- | --- |
| Rescate (Ventoy) | Equipo que no arranca, disco dañado, clonar/recuperar datos, diagnosticar RAM/disco/red, reinstalar Linux | 64 GB USB 3.x |
| Privacidad (Tails) | Equipo no confiable, Tor, persistencia cifrada | 16 GB, dedicado solo a Tails |
| Auditoría (Kali, opcional) | Pentesting autorizado, separado del rescate | 32 GB |

## Qué incluye el USB de rescate

SystemRescue, Rescuezilla, GParted Live, Memtest86+, Ubuntu LTS Desktop (Server opcional, solo con `-IncludeOptional`), ShredOS (borrado, solo con autorización), TestDisk/PhotoRec, Rufus, KeePassXC portable, Sysinternals Suite y Microsoft Safety Scanner (MSERT, caduca a los 10 días de descargarlo).
Versiones, URLs oficiales y hashes: `Arsenal_Digital/00_MANIFIESTOS/tools.json`.

**Qué NO incluye por defecto:** ISO de Windows (licencia: paso manual desde Microsoft a `ISO/05_installers/windows/`, con registro de hash vía `scripts/Get-WindowsISO.ps1`; ver `Arsenal_Digital/USB_RESCATE_VENTOY/docs/WINDOWS_ISO_Y_DRIVERS.md`), drivers genéricos de red/almacenamiento (huecos `drivers/red` y `drivers/almacenamiento` preparados; exporta los de tu PC antes de formatear con `scripts/Backup-WindowsDrivers.ps1`) ni los portables opcionales (7-Zip, Notepad++: `Build-Arsenal.ps1 -IncludeOptional`; el resto, documentado en `docs/PORTABLES_OPCIONALES.md`).

Descarga estimada por defecto: unos 11,9 GB en total (rescate ~10,1 GB + Tails ~1,8 GB) (sin Ubuntu Server opcional). Tamaños y licencias por asset en `tools.json`; `-PlanOnly` los suma antes de descargar.

**Licencia de este repo:** pendiente de decidir por el autor (no hay `LICENSE` todavía). Las herramientas de terceros conservan su licencia (ver `license` en `tools.json`); Sysinternals/MSERT/Windows son de Microsoft, no redistribuibles, y por eso se descargan de la fuente oficial y nunca se suben a git.

## Prepararlo (Windows 10/11, PowerShell como administrador)

Con Ventoy ya instalado en el pendrive (paso 1), todo lo demás es una orden:

```powershell
cd Arsenal_Digital
.\scripts\Prepare-Usb.ps1 -RescueDrive E:
```

Descarga (~12 GB), verifica, valida, copia y vuelve a comprobar los hashes ya en el pendrive. Se puede repetir si se corta. Por partes, para entender o repetir solo una:

```powershell
.\scripts\Build-Arsenal.ps1 -PlanOnly       # ver qué se descargaría (varios GB)
.\scripts\Build-Arsenal.ps1                 # descarga y verifica SHA-256 según manifiesto
.\scripts\Expand-HardwarePayloads.ps1       # saca la ISO de Memtest86+ de su ZIP (sin esto no sale en el menú)
.\scripts\Install-WindowsFieldKit.ps1       # Sysinternals + MSERT, verifica firma Microsoft
```

1. Instala Ventoy en el USB de rescate siguiendo `Arsenal_Digital/USB_RESCATE_VENTOY/docs/VENTOY_INSTALACION.md` (Ventoy2Disk, GPT para UEFI moderno, Secure Boot/enrolado de clave, actualización sin borrar ISO): esto borra el pendrive.
2. Copia el contenido (incluye PLAYBOOKS y guías offline en `docs\`): `.\scripts\Export-ToUsb.ps1 -RescueDrive E: -WhatIf` para ensayar y luego sin `-WhatIf`. Comprueba dos veces la letra: el script muestra modelo/serie del destino y pide confirmación.
3. Tails NO se copia como archivo: graba `tails-amd64-*.img` en crudo sobre su USB dedicado (Rufus en modo DD o balenaEtcher) y crea la persistencia cifrada en el primer arranque.
4. Verifica la copia, no solo el origen: `.\scripts\Verify-Arsenal.ps1 -Root E:\` y `.\scripts\Validate-Arsenal.ps1`. Desde Linux (SystemRescue, por ejemplo), sin instalar nada: `sh tools/arsenal_scripts/verify-arsenal.sh`. En la raíz del pendrive queda `EMPIEZA_AQUI.txt`, la chuleta de emergencia.
5. Prueba de arranque real (VM y un equipo físico, UEFI/Secure Boot) y rellena `Arsenal_Digital/TESTED_BOOT_MATRIX.md`. Sin esto, el kit no está «listo para campo».

## Usarlo en una emergencia

Orden que salva datos: **inventariar → clonar/imagen → diagnosticar → reparar al final**. Si el disco hace ruidos, desaparece o SMART está mal: apaga, no ejecutes `chkdsk`, clona con Rescuezilla/`ddrescue` (SystemRescue) a un disco externo. Nunca recuperes archivos sobre el mismo disco de origen. Chuleta de una página: `EMERGENCIA_1_PAGINA.md`. Guías por problema: `Arsenal_Digital/PLAYBOOKS/`.

## Mantenimiento

- Antes de cada salida: `.\scripts\Update-Arsenal.ps1 -RefreshWindowsFieldKit` (MSERT/Sysinternals frescos).
- Mensual: `.\scripts\Update-Arsenal.ps1` y revisar versiones del manifiesto contra las webs oficiales.
- Trimestral: repetir la matriz de arranque en hardware real.

## Seguridad

Solo fuentes oficiales con hash o firma verificable (`00_MANIFIESTOS/CHAIN_OF_TRUST.md`). Llaves, KDBX y claves de recuperación (BitLocker) fuera del USB de rescate o en contenedor cifrado. Lo destructivo (wipe, bypass de contraseñas) solo en equipos propios o con autorización escrita.
