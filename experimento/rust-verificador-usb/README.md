# Experimento: verificador-usb (Rust)

> **No es final ni sustituye a nada.** Rama de experimento autorizada por
> Eneko para auditar si un binario Rust aporta algo frente a
> `Arsenal_Digital/scripts/Verify-Arsenal.ps1`. La auditoría, los riesgos y
> el criterio de cierre están en `docs/auditoria-experimento.md` (raíz del
> repo). No fusionar sin esa auditoría y sin el sí de Eneko.

CLI mínima, binario único, **cero dependencias** (solo biblioteca estándar;
SHA-256 implementado en `src/main.rs`). Verifica la integridad de un
directorio/USB:

```powershell
# Como Verify-Arsenal.ps1: busca sidecars *.sha256 bajo la raíz
.\verificador-usb.exe E:\

# Manifiesto único (rutas relativas a la raíz, formato sha256sum)
.\verificador-usb.exe E:\ --manifiesto E:\MANIFIESTO.sha256

# Generar ese manifiesto (no sobrescribe si ya existe)
.\verificador-usb.exe E:\ --generar E:\MANIFIESTO.sha256
```

Códigos de salida, compatibles con `Verify-Arsenal.ps1`: `0` todo correcto,
`1` nada que verificar o error de uso/E/S, `2` fallos de verificación.

Diferencias frente al script de PowerShell (a auditar, no dar por buenas):

- Lee **todas** las líneas de cada sidecar (el script solo la primera).
- Rechaza rutas de manifiesto/sidecar que escapan de la raíz (`..`,
  absolutas, unidad de Windows) y no sigue enlaces simbólicos.
- Directorios ilegibles (carpetas del sistema en la raíz del pendrive) se
  avisan por stderr y se cuentan, en vez de callarse; no tumban la
  verificación.
- Hash en streaming con memoria constante; salida ordenada y determinista.
- Puede generar el manifiesto, excluyéndose a sí mismo si vive en la raíz.

Compilar y probar (requiere toolchain Rust; no probado aún en Windows):

```sh
cargo test            # 4 unitarios (vectores SHA-256) + 6 de integración
cargo build --release # binario único, ~347 KB en Linux x86_64
```

Limitación de fondo, igual que el script: un hash junto al fichero prueba
**integridad frente a corrupción**, no **autenticidad**. Quien manipule el
USB puede regenerar sidecars/manifiesto. La autenticidad sigue viniendo de
`00_MANIFIESTOS/tools.json` y de las firmas (ver `CHAIN_OF_TRUST.md`).
