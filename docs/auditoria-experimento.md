# Auditoría del experimento Rust: verificador de manifiesto SHA-256

> **Estado: experimento, NO final. No fusionar.**
> Rama `experimento/rust-verificador-usb`, PR abierta a propósito para que
> Claude la audite exigentemente antes de decidir. Eneko autorizó
> experimentos en ramas abiertas sin fusionar; nada de `main` ni de los
> scripts existentes se ha tocado.
>
> Para Claude: audita contra el código de la rama, no contra este resumen.
> Si algo de aquí no coincide con el código, manda el código y este
> documento está mal: dilo.

## Qué se ha hecho

- `experimento/rust-verificador-usb/`: CLI Rust mínima, binario único
  (`verificador-usb`), **cero dependencias** (solo std). SHA-256
  implementado a mano en `src/main.rs` (~600 líneas con tests).
- Modos: sidecars `*.sha256` bajo una raíz (equivalente a
  `Arsenal_Digital/scripts/Verify-Arsenal.ps1`), manifiesto único con
  `--manifiesto`, y generación con `--generar` (no sobrescribe).
- Códigos de salida compatibles con el script: 0 ok, 1 nada que verificar /
  error de uso o E/S, 2 fallos de verificación.
- Tests: `cargo test` en Linux x86_64 con cargo/rustc 1.101.0 — 4
  unitarios (vectores FIPS 180-4/RFC 4634, bordes de relleno 55/56/64,
  streaming vs una pasada, parseo, rutas que escapan) + 6 de integración
  (sidecar ok/mal, multilínea con ausente, vacío→1, escape→2,
  generar→verificar ida y vuelta, raíz inexistente→1). **10/10 en verde**,
  también en `--release`. Binario release Linux: ~347 KB.
- Contraste externo: manifiesto generado sobre un fichero aleatorio de
  5 MB verificado además con `sha256sum -c` del sistema: coincide.
- **No probado**: Windows (ni compilación ni ejecución), USB real,
  FAT/exFAT, rutas largas/Unicode en Windows, Secure Boot/SmartScreen,
  rendimiento con ISO de varios GB en pendrive lento.

## Valor frente a PowerShell (hipótesis a refutar)

| Aspecto | Verify-Arsenal.ps1 | Experimento Rust |
| --- | --- | --- |
| Entorno | PowerShell en Windows; en Linux/macOS exige pwsh | Binario único; en teoría Windows/Linux/macOS y hasta dentro de SystemRescue |
| SHA-256 | `Get-FileHash`, implementación del sistema, auditada | Implementación propia sin auditar (ver riesgos) |
| Líneas por sidecar | Solo la primera (`-TotalCount 1`) | Todas, formato sha256sum |
| Rutas que escapan (`..`, absolutas) | Las sigue sin rechistar (`Join-Path`) | Rechazadas |
| Enlaces simbólicos | Los sigue | No los sigue; destino symlink = fallo |
| Directorios ilegibles | Silencio (`SilentlyContinue`) | Aviso por stderr + conteo, sin tumbar la verificación |
| Generar manifiesto | No (cada script genera sus sidecars) | Sí, con exclusión de sí mismo y sin sobrescribir |
| Memoria con ISO grandes | Streaming interno de Get-FileHash | Streaming propio, trozos de 64 KiB |
| Mantenimiento | Script legible, cero toolchain | Toolchain Rust, compilación cruzada y distribución del binario |
| Confianza del ejecutable | Script inspeccionable, política de ejecución conocida | Binario sin firmar: SmartScreen/antivirus pueden bloquearlo justo en la emergencia |

La pregunta de fondo no es «¿funciona?» (funciona, con tests) sino:
**¿qué problema real del kit resuelve que PowerShell no resuelva ya, y
compensa el coste de mantener y confiar en un binario?** Candidatos a
valor real: verificar el USB desde Linux/SystemRescue sin pwsh, manifiesto
único de todo el pendrive (hoy solo hay sidecars por herramienta), y
rechazo de rutas que escapan. Si ninguno pesa en el uso real de Eneko, el
veredicto debería ser cerrar sin fusionar.

## Riesgos y puntos a auditar exigentemente

1. **SHA-256 casero.** Sin dependencias era la gracia del experimento,
   pero una implementación propia sin auditar frente a `Get-FileHash` es
   el riesgo número uno: un bug sutil daría falsos OK o falsos fallos.
   Los vectores y el contraste con `sha256sum` cubren lo básico, no una
   auditoría criptográfica. Alternativas si se adopta: crate `sha2`
   (dependencia, cadena de suministro) o seguir con PowerShell. Auditar
   también el relleno en `finalize` (alimenta el padding vía `update`,
   que incrementa `total` ya capturado en `bit_len`: correcto pero frágil
   de leer) y desbordamiento de `total` con ficheros ≥ 2^64 bits
   (irrelevante en un USB, pero que conste).
2. **Integridad ≠ autenticidad.** Igual que el script: sidecar/manifiesto
   junto a los datos no prueba origen. Quien toque el USB regenera hashes.
   El experimento no debe venderse como mejora de seguridad frente a
   manipulación, solo frente a corrupción y errores de copia. La
   autenticidad sigue en `tools.json` + firmas (`CHAIN_OF_TRUST.md`).
3. **Binario sin firmar en la emergencia.** SmartScreen, antivirus y
   políticas de ejecución pueden bloquear un `.exe` desconocido en el
   equipo averiado — justo cuando más falta hace. PowerShell ya está en
   todo Windows. Sin firma de código (coste) o sin compilarlo en el
   momento (toolchain), la distribución es el talón de Aquiles.
4. **Windows sin probar.** Compilación cruzada o nativa, rutas `E:\`,
   rutas largas (>260), Unicode en nombres, exFAT, letras de unidad en
   el manifiesto, CRLF en sidecars generados en Windows y verificados en
   Linux (y al revés: el parser recorta `\r` vía `trim`, comprobarlo),
   separador `\` normalizado a `/` (en Linux un nombre con `\` real se
   reinterpretaría: en FAT/exFAT no puede existir, pero que conste).
5. **Semántica distinta = sorpresas.** Multilínea, rechazo de symlinks y
   avisos por directorios ilegibles cambian el comportamiento frente al
   script. En la raíz de un pendrive Windows hay carpetas del sistema sin
   permiso: ¿los avisos serán ruido que entierre un fallo real? ¿Algún
   sidecar legítimo del kit apunta fuera de su carpeta o usa symlink?
   Comprobar contra un USB real preparado con `Prepare-Usb.ps1`.
6. **TOCTOU y concurrencia.** Nada impide que un fichero cambie entre el
   `symlink_metadata` y la lectura, ni durante el hash. Igual que el
   script; no es regresión, pero no afirmar lo contrario.
7. **`--generar` escribe en el USB.** No sobrescribe y usa `create_new`,
   pero genera manifiesto de *todo* lo que haya, incluidos ficheros que
   no deberían estar (logs, datos del caso). Un manifiesto «oficial»
   generado sobre un USB sucio bendice lo que haya. ¿Debería limitarse a
   lo que el kit espera, o avisar de ficheros no catalogados?
8. **Nombres no UTF-8 / con salto de línea.** Generar falla con salto de
   línea (código 2) y degrada no-UTF-8 con `to_string_lossy` (el
   manifiesto resultante no verificaría ese fichero: fallo ruidoso al
   verificar, no silencioso, pero auditarlo).
9. **Coste de mantenimiento.** CI actual solo mira `Arsenal_Digital/**`;
   este experimento queda fuera a propósito. Adoptarlo implica job de
   Rust, matriz de plataformas, releases del binario y actualizarlo. Para
   un kit personal, ¿compensa frente a 40 líneas de PowerShell?
10. **Licencia.** El repo no tiene `LICENSE` (pendiente del autor);
    `Cargo.toml` lo refleja con `LicenseRef-...`. No introducir una
    licencia de tapadillo al fusionar.

## Veredicto provisional (del autor del experimento, a refutar)

**No fusionar tal cual.** El código cumple y los tests pasan, pero el
valor demostrado hoy es «también funciona en Linux y genera manifiesto
único», y eso aún no está contrastado con el uso real (Windows + USB
físico). El SHA-256 casero y el binario sin firmar son costes reales
frente a un script que ya funciona con la implementación del sistema.
La adopción solo se justificaría si Eneko confirma que verificar desde
Linux/SystemRescue o el manifiesto único del pendrive entero le resuelven
un problema que hoy tiene; en ese caso, antes de fusionar: crate `sha2`
o auditoría seria del SHA-256 propio, prueba en Windows y USB real, y
decisión explícita sobre firma/distribución.

## Criterio de cierre

- **Cerrar sin fusionar** si la auditoría confirma que el valor frente a
  PowerShell es marginal, o si nadie va a probar/mantener el binario en
  Windows. Cerrar la PR dejando este documento como registro en la rama
  (o rescatándolo a `docs/` en otra PR pequeña si Eneko quiere conservar
  el análisis).
- **Adoptar** solo si se cumplen todas: (a) Eneko nombra el caso de uso
  real que PowerShell no cubre; (b) SHA-256 sustituido por crate
  mantenido o auditado línea a línea por Claude con vectores extra;
  (c) compilado y ejecutado en Windows contra un USB real preparado con
  `Prepare-Usb.ps1`, incluyendo raíz `E:\` con carpetas del sistema;
  (d) decisión sobre firma/SmartScreen y cómo llega el binario al USB
  sin romper «en git solo scripts y documentación, ningún binario»;
  (e) CI de Rust añadida y `Verify-Arsenal.ps1` sigue existiendo como
  vía principal o se retira explícitamente, no quedan dos verdades.
- En ningún caso fusionar «porque ya está hecho»: el experimento ya ha
  cumplido su función si la auditoría concluye que no compensa.
