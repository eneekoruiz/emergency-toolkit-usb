# ISO de Windows, WinRE y drivers offline

## ISO de Windows (paso manual, por licencia)

La ISO de Windows no se sube a git ni entra en `tools.json`: Microsoft no
ofrece una URL directa estable con hash público para automatizarla con la
cadena de confianza de este kit, y su licencia no permite redistribuirla.

Procedimiento:

1. Descarga la ISO desde la fuente oficial:
   <https://www.microsoft.com/software-download/> (Media Creation Tool o
   descarga directa) o con el modo descarga de Rufus.
2. Regístrala en el kit (copia a `ISO/05_installers/windows/`, genera
   `.sha256` y anota edición/idioma/fecha/fuente en
   `WINDOWS_ISO_REGISTRO.md`):

   ```powershell
   cd Arsenal_Digital
   .\scripts\Get-WindowsISO.ps1 -IsoPath .\Win11_24H2_Spanish_x64.iso -Edition 'Windows 11 Pro' -Language 'es-ES'
   ```

3. `Export-ToUsb.ps1` la copiará al USB dentro de `ISO/05_installers/windows/`
   y Ventoy la ofrecerá en el menú (sin alias: se ve el nombre de archivo,
   que identifica edición/idioma).

## WinRE / reparar un Windows que no arranca

Sin ISO en el kit, el rescate puede clonar y diagnosticar, pero no
reinstalar Windows. Con la ISO registrada:

1. Arranca desde Ventoy → ISO de Windows.
2. *Reparar el equipo* → *Solucionar problemas* → opciones avanzadas
   (restaurar sistema, reparación de inicio, símbolo del sistema).
3. Antes de reparar: clona/imagen si hay datos sin copia (regla de oro de
   `EMERGENCIA_1_PAGINA.md`). Para BCD/EFI manual, ver el playbook
   `reparar_arranque_windows.md` y `scripts/Repair-WindowsBoot-Runbook.ps1`.
4. BitLocker: necesitarás la clave de recuperación, que debe vivir **fuera**
   del USB de rescate.

## Drivers genéricos offline (huecos preparados)

Solo se automatiza el backup de drivers del propio PC
(`scripts/Backup-WindowsDrivers.ps1`, ejecútalo **antes** de formatear).
Los packs genéricos no entran en el manifiesto porque los fabricantes no
publican hashes estables para paquetes sueltos y redistribuirlos tiene
licencias propias; quedan como paso manual documentado en estas carpetas
(Export-ToUsb las crea en el USB):

- `drivers/red/`: drivers Wi-Fi/Ethernet mínimos (Intel, Realtek,
  MediaTek) descargados de la web oficial del fabricante.
- `drivers/almacenamiento/`: Intel RST/VMD y controladores NVMe para que el
  instalador de Windows vea el disco en hardware nuevo.

Para cada pack que añadas a mano: guarda el instalador oficial sin
modificar, anota en un `ORIGEN.md` de la carpeta la URL oficial, fecha,
versión y SHA-256 (`Get-FileHash`), y no lo subas a git (los binarios están
en `.gitignore`). Durante la instalación de Windows, *Cargar controlador*
apunta a la carpeta del USB.
