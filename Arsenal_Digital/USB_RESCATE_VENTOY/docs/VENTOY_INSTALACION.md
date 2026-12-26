# Instalar Ventoy en el USB de rescate

Descargar el ZIP de Ventoy no crea el multiboot: hay que instalarlo en el
pendrive. Esto **borra el pendrive entero**. Hazlo una vez; después,
`Export-ToUsb.ps1` solo copia archivos.

## Antes de empezar

- Pendrive de rescate de **64 GB USB 3.x** (el payload de rescate por defecto ronda
  10,1 GB; con Ubuntu Server opcional e ISO de Windows, más).
- Copia de seguridad de lo que hubiera en el pendrive: se pierde.
- Ventoy descargado y verificado: `Build-Arsenal.ps1` lo deja en
  `USB_RESCATE_VENTOY/tools/ventoy/` con su `.sha256`.

## Instalación (Windows)

1. Descomprime `ventoy-*-windows.zip` en una carpeta local (no en el pendrive).
2. Ejecuta `Ventoy2Disk.exe` como administrador.
3. En *Option → Partition Style* elige:
   - **GPT**: equipos UEFI modernos (recomendado por defecto).
   - **MBR**: si necesitas arrancar también en BIOS legacy muy antiguo.
4. En *Option → Secure Boot Support* déjalo activado si tus equipos usan
   Secure Boot (ver abajo).
5. Selecciona el pendrive correcto. Comprueba **modelo, capacidad y nº de
   serie** contra la etiqueta física; si dudas, desconecta el resto de USB.
6. Pulsa *Install* y confirma dos veces. Ventoy crea una partición de datos
   (exFAT) y una pequeña partición de arranque EFI.
7. Copia el contenido del kit con
   `Arsenal_Digital\scripts\Export-ToUsb.ps1 -RescueDrive E:` (ajusta la
   letra; ensaya antes con `-WhatIf`).
8. Prueba el arranque en un equipo real y rellena `TESTED_BOOT_MATRIX.md`.

## Secure Boot

Ventoy arranca con un shim firmado; en muchos equipos pedirá **enrolar la
clave (MOK)** la primera vez: pantalla azul → *Enroll key from disk* →
`VTOY_EFI` → `ENROLL_THIS_KEY_IN_MOKMANAGER.cer` → reiniciar.
Hazlo solo en equipos propios o con permiso explícito del dueño: modifica la
confianza de arranque de esa máquina. Si no puedes enrolar, desactiva Secure
Boot temporalmente en la UEFI de ese equipo (con permiso) o usa un USB
dedicado de una sola ISO.

## Actualizar Ventoy sin perder las ISO

Con el pendrive conectado, ejecuta la versión nueva de `Ventoy2Disk.exe` y
pulsa *Update* (no *Install*): actualiza el arranque y conserva la partición
de datos con las ISO. Aun así, ten copia del kit en disco antes de actualizar.

## Problemas típicos

- **No aparece en el menú de arranque**: prueba otro puerto USB (mejor
  trasero/USB 2.0 en equipos viejos), revisa GPT vs MBR y que la UEFI no
  tenga el arranque USB desactivado.
- **Una ISO no arranca en modo normal**: prueba el *secondary boot menu*
  (F1) o el modo GRUB2 de Ventoy; anota el resultado en la matriz.
- **Windows no ve la partición de datos**: es exFAT; si un equipo viejo no la
  lee, reformatea solo esa partición a NTFS desde Ventoy2Disk (*Option →
  Partition Configuration*) reinstalando, asumiendo la pérdida de datos.
