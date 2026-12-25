# Utilidades portables Windows: qué entra y qué no

Criterio de la cadena de confianza (`00_MANIFIESTOS/CHAIN_OF_TRUST.md`):
solo entra en el manifiesto lo que tiene fuente oficial y SHA-256
verificable (hash publicado o digest de la release de GitHub). Lo demás se
documenta como manual, sin inventar checksums.

## Opcionales automatizados (`Build-Arsenal.ps1 -IncludeOptional`)

| Herramienta | Para qué | Verificación |
| --- | --- | --- |
| 7-Zip x64 (instalador oficial) | Abrir ZIP/7z/ISO en el equipo rescatado | Digest de release en `github.com/ip7z/7zip` |
| Notepad++ portable x64 | Leer logs y editar configs sin instalar | Digest de release en `github.com/notepad-plus-plus` |

Van a `tools/windows/portables/` y `Validate-Arsenal.ps1` solo avisa si
faltan (son `optional: true` en `tools.json`).

## Manuales documentados (sin hash verificable estable)

Descargar siempre de la web oficial, guardar en `tools/windows/portables/`,
anotar URL/fecha/versión/SHA-256 local en un `ORIGEN.md` y no subir a git:

- **CrystalDiskInfo** (SMART legible): <https://crystalmark.info/en/software/crystaldiskinfo/>
- **HWiNFO portable** (sensores/hardware): <https://www.hwinfo.com/download/>
- **Everything portable** (buscar archivos al instante): <https://www.voidtools.com/downloads/>
- **Navegador portable** (Firefox Portable oficial de Mozilla o Chromium):
  solo si hace falta navegar desde un Windows rescatado; en campo, mejor
  SystemRescue/Ubuntu live.
- **Lector PDF**: el de Ubuntu live/SystemRescue cubre el caso; en Windows,
  SumatraPDF portable de <https://www.sumatrapdfreader.org/download-free-pdf-viewer>
- **Wireshark/tshark**: pesado y con driver Npcap; para captura usa el
  playbook `captura_trafico_tcpdump.md` desde SystemRescue.

## Licencias de terceros

Cada asset del manifiesto lleva su `license`. Sysinternals, MSERT y Windows
son propiedad de Microsoft y no redistribuibles: se descargan de la fuente
oficial en tiempo de construcción y nunca se suben al repo. La licencia de
este repositorio (scripts y documentación propios) está pendiente de que el
autor la elija; hasta entonces no hay `LICENSE` y rigen los derechos por
defecto.
