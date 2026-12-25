# Emergencia — chuleta de 1 página (imprimir y llevar en el USB)

**Regla de oro: inventariar → clonar → diagnosticar → reparar. Nunca al revés si hay datos que importan.**

## ¿Qué arranco según el problema?

| Problema | Arranca / usa | Primer paso |
| --- | --- | --- |
| Windows/Linux no arranca | Ventoy → SystemRescue | SMART + ver particiones en solo lectura; clonar si hay datos; luego reparar BCD/EFI (playbook `reparar_arranque_windows.md`) |
| Disco con ruidos / desaparece / SMART mal | Apaga. Luego SystemRescue | Nada de `chkdsk`. Imagen tolerante a errores (`ddrescue`) o Rescuezilla a disco externo |
| Datos borrados / partición perdida | Rescuezilla (imagen) → TestDisk/PhotoRec | Recuperar SIEMPRE a otro disco, nunca al de origen |
| Particiones que redimensionar/crear | GParted Live | Backup verificado antes; confirmar disco por modelo/serie |
| RAM sospechosa / cuelgues aleatorios | Memtest86+ | Varias pasadas en hardware real |
| Reinstalar sistema | Ubuntu LTS (o ISO de Windows añadida a mano) | Drivers exportados antes (`Backup-WindowsDrivers.ps1`) |
| Sospecha de malware | Aislar red; MSERT + Autoruns/Sigcheck (Sysinternals) | No iniciar sesión admin; valorar reinstalación limpia |
| Equipo no confiable / privacidad | USB Tails dedicado (nunca Ventoy) | Persistencia solo si imprescindible; reiniciar al cambiar de identidad |
| Borrar un disco de verdad | ShredOS / `Secure-WipeDisk.ps1` | Solo con autorización y confirmando nº de serie; en SSD preferir Secure Erase del fabricante |
| Sin red / red rara | `Network-Triage.ps1`, `Backup-NetworkConfig.ps1` | Guardar IP/rutas/DNS antes de tocar nada |
| BitLocker bloqueando | Playbook `recuperacion_bitlocker.md` | Clave de recuperación fuera del USB de rescate |

## Antes de tocar nada (2 minutos)

- [ ] Foto/nota: modelo, nº de serie, capacidad, síntomas, hora.
- [ ] ¿Hay datos importantes sin copia? → clonar primero.
- [ ] ¿Autorización clara si no es tu equipo? Por escrito si hay bypass/wipe/forense.
- [ ] Destino externo con espacio y, si hay secretos, cifrado.
- [ ] Bitácora del caso (`New-RescueCaseLog.ps1` / `case_notes`).

## Nunca

- Reparar antes de clonar · `chkdsk` en disco que falla · recuperar sobre el origen · mezclar Tails con Ventoy/Kali · guardar claves en claro en el USB de rescate · borrar sin confirmar serie.
