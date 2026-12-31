//! verificador-usb — experimento, no final.
//!
//! Verifica la integridad SHA-256 de un directorio/USB de dos maneras:
//!   1. Sidecars `*.sha256` repartidos por el árbol (como Verify-Arsenal.ps1,
//!      pero aceptando varias líneas por sidecar, formato `sha256sum`).
//!   2. Un manifiesto único con rutas relativas a la raíz (`--manifiesto`),
//!      que también puede generarse (`--generar`).
//!
//! Solo biblioteca estándar, sin dependencias: SHA-256 está implementado
//! aquí abajo. Eso es deliberado para el experimento y a la vez su mayor
//! riesgo frente a `Get-FileHash` (ver docs/auditoria-experimento.md).
//!
//! Códigos de salida (compatibles con Verify-Arsenal.ps1):
//!   0 = todo verificado · 1 = uso incorrecto / nada que verificar /
//!   error de E/S al preparar · 2 = hay fallos de verificación.

use std::env;
use std::ffi::OsString;
use std::fs::{self, File};
use std::io::{self, Read, Write};
use std::path::{Component, Path, PathBuf};
use std::process::ExitCode;

const USO: &str = "\
verificador-usb [RAÍZ] [--manifiesto FICHERO | --generar FICHERO]

  RAÍZ            Directorio/USB a verificar (por defecto: .)
  --manifiesto F  Verifica según el manifiesto F (rutas relativas a RAÍZ).
                  Sin esta opción busca sidecars *.sha256 bajo RAÍZ.
  --generar F     Genera el manifiesto F con todos los ficheros bajo RAÍZ
                  (no sobrescribe si F ya existe).
  -h, --help      Esta ayuda.

Formato de línea (manifiesto y sidecars):  <sha256-hex>  <ruta relativa>
Se acepta el prefijo '*' de sha256sum, líneas vacías y comentarios con '#'.

Salida: 0 todo correcto · 1 nada que verificar o error de uso/E/S ·
2 fallos de verificación (ausente, hash distinto, ruta que escapa de RAÍZ).";

// ---------------------------------------------------------------- SHA-256

const K: [u32; 64] = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

struct Sha256 {
    state: [u32; 8],
    buf: [u8; 64],
    buf_len: usize,
    total: u64,
}

impl Sha256 {
    fn new() -> Self {
        Sha256 {
            state: [
                0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
                0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
            ],
            buf: [0u8; 64],
            buf_len: 0,
            total: 0,
        }
    }

    fn update(&mut self, mut data: &[u8]) {
        self.total = self.total.wrapping_add(data.len() as u64);
        if self.buf_len > 0 {
            let take = (64 - self.buf_len).min(data.len());
            self.buf[self.buf_len..self.buf_len + take].copy_from_slice(&data[..take]);
            self.buf_len += take;
            data = &data[take..];
            if self.buf_len == 64 {
                let block = self.buf;
                self.compress(&block);
                self.buf_len = 0;
            }
        }
        while data.len() >= 64 {
            let (block, rest) = data.split_at(64);
            let mut b = [0u8; 64];
            b.copy_from_slice(block);
            self.compress(&b);
            data = rest;
        }
        if !data.is_empty() {
            self.buf[..data.len()].copy_from_slice(data);
            self.buf_len = data.len();
        }
    }

    fn finalize(mut self) -> [u8; 32] {
        let bit_len = self.total.wrapping_mul(8);
        // Relleno sin contar en `total`: se alimenta byte a byte vía update
        // sobre una copia del contador ya guardado en bit_len.
        self.update(&[0x80]);
        while self.buf_len != 56 {
            self.update(&[0]);
        }
        self.update(&bit_len.to_be_bytes());
        debug_assert_eq!(self.buf_len, 0);
        let mut out = [0u8; 32];
        for (i, word) in self.state.iter().enumerate() {
            out[i * 4..i * 4 + 4].copy_from_slice(&word.to_be_bytes());
        }
        out
    }

    fn compress(&mut self, block: &[u8; 64]) {
        let mut w = [0u32; 64];
        for i in 0..16 {
            w[i] = u32::from_be_bytes([
                block[i * 4],
                block[i * 4 + 1],
                block[i * 4 + 2],
                block[i * 4 + 3],
            ]);
        }
        for i in 16..64 {
            let s0 = w[i - 15].rotate_right(7) ^ w[i - 15].rotate_right(18) ^ (w[i - 15] >> 3);
            let s1 = w[i - 2].rotate_right(17) ^ w[i - 2].rotate_right(19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16]
                .wrapping_add(s0)
                .wrapping_add(w[i - 7])
                .wrapping_add(s1);
        }
        let [mut a, mut b, mut c, mut d, mut e, mut f, mut g, mut h] = self.state;
        for i in 0..64 {
            let s1 = e.rotate_right(6) ^ e.rotate_right(11) ^ e.rotate_right(25);
            let ch = (e & f) ^ ((!e) & g);
            let t1 = h
                .wrapping_add(s1)
                .wrapping_add(ch)
                .wrapping_add(K[i])
                .wrapping_add(w[i]);
            let s0 = a.rotate_right(2) ^ a.rotate_right(13) ^ a.rotate_right(22);
            let maj = (a & b) ^ (a & c) ^ (b & c);
            let t2 = s0.wrapping_add(maj);
            h = g;
            g = f;
            f = e;
            e = d.wrapping_add(t1);
            d = c;
            c = b;
            b = a;
            a = t1.wrapping_add(t2);
        }
        for (s, v) in self.state.iter_mut().zip([a, b, c, d, e, f, g, h]) {
            *s = s.wrapping_add(v);
        }
    }
}

fn hex(bytes: &[u8]) -> String {
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        s.push_str(&format!("{b:02x}"));
    }
    s
}

/// Hash en streaming: memoria constante aunque la ISO pese varios GB.
fn hash_file(path: &Path) -> io::Result<String> {
    let mut file = File::open(path)?;
    let mut hasher = Sha256::new();
    let mut chunk = [0u8; 64 * 1024];
    loop {
        let n = file.read(&mut chunk)?;
        if n == 0 {
            break;
        }
        hasher.update(&chunk[..n]);
    }
    Ok(hex(&hasher.finalize()))
}

// ------------------------------------------------------------------ modelo

struct Entrada {
    esperado: String,
    /// Ruta tal como se muestra (relativa, con '/').
    mostrar: String,
    /// Destino absoluto/relativo a comprobar en disco.
    destino: PathBuf,
}

enum Modo {
    Sidecars,
    Manifiesto(PathBuf),
    Generar(PathBuf),
}

struct Args {
    raiz: PathBuf,
    modo: Modo,
}

fn parse_args(argv: Vec<OsString>) -> Result<Args, String> {
    let mut raiz: Option<PathBuf> = None;
    let mut modo = Modo::Sidecars;
    let mut i = 0;
    while i < argv.len() {
        let arg = &argv[i];
        let texto = arg.to_string_lossy();
        match texto.as_ref() {
            "-h" | "--help" => return Err(USO.to_string()),
            "--manifiesto" | "--manifest" | "--generar" | "--generate" => {
                let valor = argv
                    .get(i + 1)
                    .ok_or_else(|| format!("falta el fichero tras {texto}\n\n{USO}"))?;
                modo = if texto.starts_with("--gen") {
                    Modo::Generar(PathBuf::from(valor))
                } else {
                    Modo::Manifiesto(PathBuf::from(valor))
                };
                i += 2;
            }
            _ if texto.starts_with('-') => {
                return Err(format!("opción desconocida: {texto}\n\n{USO}"));
            }
            _ => {
                if raiz.is_some() {
                    return Err(format!("sobra un argumento: {texto}\n\n{USO}"));
                }
                raiz = Some(PathBuf::from(arg));
                i += 1;
            }
        }
    }
    Ok(Args {
        raiz: raiz.unwrap_or_else(|| PathBuf::from(".")),
        modo,
    })
}

/// Ruta relativa segura: sin absolutos, sin `..`, sin unidad de Windows.
/// Se normaliza '\' a '/' porque el manifiesto puede venir de Windows y
/// verificarse en Linux (en FAT/exFAT '\' no es carácter válido de nombre).
fn ruta_relativa_segura(cruda: &str) -> Option<PathBuf> {
    let normalizada = cruda.trim().replace('\\', "/");
    if normalizada.is_empty() {
        return None;
    }
    let bytes = normalizada.as_bytes();
    if bytes.len() >= 2 && bytes[1] == b':' && bytes[0].is_ascii_alphabetic() {
        return None; // C:/... u otra unidad
    }
    let mut salida = PathBuf::new();
    for componente in Path::new(&normalizada).components() {
        match componente {
            Component::Normal(parte) => salida.push(parte),
            Component::CurDir => {}
            _ => return None, // ParentDir, RootDir, Prefix
        }
    }
    if salida.as_os_str().is_empty() {
        None
    } else {
        Some(salida)
    }
}

/// Una línea `hash  ruta` → (hash en minúsculas, ruta). None si es
/// comentario/vacía; Err si tiene pinta de entrada pero está mal formada.
fn parse_linea(linea: &str) -> Result<Option<(String, String)>, String> {
    let linea = linea.trim();
    if linea.is_empty() || linea.starts_with('#') {
        return Ok(None);
    }
    let mut partes = linea.splitn(2, |c: char| c.is_whitespace());
    let hash = partes.next().unwrap_or("");
    let resto = partes.next().map(str::trim).unwrap_or("");
    let ruta = resto.strip_prefix('*').unwrap_or(resto).trim();
    if hash.len() != 64 || !hash.chars().all(|c| c.is_ascii_hexdigit()) || ruta.is_empty() {
        return Err(format!("línea no válida: {linea}"));
    }
    Ok(Some((hash.to_ascii_lowercase(), ruta.to_string())))
}

fn entradas_de_texto(
    texto: &str,
    base: &Path,
    origen: &str,
    entradas: &mut Vec<Entrada>,
    fallos: &mut Vec<String>,
) {
    for linea in texto.lines() {
        match parse_linea(linea) {
            Ok(None) => {}
            Ok(Some((hash, ruta))) => match ruta_relativa_segura(&ruta) {
                Some(rel) => entradas.push(Entrada {
                    esperado: hash,
                    mostrar: rel.to_string_lossy().replace('\\', "/"),
                    destino: base.join(&rel),
                }),
                None => fallos.push(format!(
                    "ruta rechazada (escapa de la raíz o es absoluta) en {origen}: {ruta}"
                )),
            },
            Err(e) => fallos.push(format!("{e} (en {origen})")),
        }
    }
}

/// Recorrido recursivo ordenado y determinista. No sigue enlaces simbólicos.
/// Devuelve (ficheros, avisos de directorios ilegibles): en la raíz de un
/// pendrive hay carpetas del sistema sin permiso y eso no debe tumbar la
/// verificación entera, pero tampoco callarse (Verify-Arsenal.ps1 lo calla).
fn recorrer(raiz: &Path) -> (Vec<PathBuf>, Vec<String>) {
    let mut ficheros = Vec::new();
    let mut avisos = Vec::new();
    let mut pila = vec![raiz.to_path_buf()];
    while let Some(dir) = pila.pop() {
        let lectura = match fs::read_dir(&dir) {
            Ok(l) => l,
            Err(e) => {
                avisos.push(format!("directorio ilegible, omitido: {} ({e})", dir.display()));
                continue;
            }
        };
        let mut hijos: Vec<PathBuf> = Vec::new();
        for hijo in lectura {
            match hijo {
                Ok(h) => hijos.push(h.path()),
                Err(e) => avisos.push(format!("entrada ilegible en {} ({e})", dir.display())),
            }
        }
        hijos.sort();
        // La pila es LIFO: se empuja al revés para visitar en orden.
        for hijo in hijos.into_iter().rev() {
            match fs::symlink_metadata(&hijo) {
                Ok(md) if md.file_type().is_symlink() => {
                    avisos.push(format!("enlace simbólico omitido: {}", hijo.display()));
                }
                Ok(md) if md.is_dir() => pila.push(hijo),
                Ok(md) if md.is_file() => ficheros.push(hijo),
                Ok(_) => avisos.push(format!("tipo no regular omitido: {}", hijo.display())),
                Err(e) => avisos.push(format!("no se pudo inspeccionar {} ({e})", hijo.display())),
            }
        }
    }
    ficheros.sort();
    (ficheros, avisos)
}

fn es_sidecar(path: &Path) -> bool {
    path.extension()
        .map(|e| e.to_string_lossy().eq_ignore_ascii_case("sha256"))
        .unwrap_or(false)
}

// ------------------------------------------------------------------ modos

fn verificar(entradas: Vec<Entrada>, mut fallos: Vec<String>, avisos: Vec<String>) -> ExitCode {
    for aviso in &avisos {
        eprintln!("AVISO {aviso}");
    }
    if entradas.is_empty() && fallos.is_empty() {
        eprintln!("No hay nada que verificar (sin sidecars *.sha256 ni entradas de manifiesto).");
        return ExitCode::from(1);
    }
    let mut correctos = 0usize;
    for entrada in &entradas {
        match fs::symlink_metadata(&entrada.destino) {
            Err(_) => fallos.push(format!("ausente: {}", entrada.mostrar)),
            Ok(md) if md.file_type().is_symlink() => {
                fallos.push(format!("es un enlace simbólico, no se sigue: {}", entrada.mostrar))
            }
            Ok(md) if !md.is_file() => {
                fallos.push(format!("no es un fichero regular: {}", entrada.mostrar))
            }
            Ok(_) => match hash_file(&entrada.destino) {
                Ok(actual) if actual == entrada.esperado => {
                    correctos += 1;
                    println!("OK {}", entrada.mostrar);
                }
                Ok(actual) => fallos.push(format!(
                    "hash distinto: {} esperado {} obtenido {}",
                    entrada.mostrar, entrada.esperado, actual
                )),
                Err(e) => fallos.push(format!("no se pudo leer {} ({e})", entrada.mostrar)),
            },
        }
    }
    for fallo in &fallos {
        eprintln!("FALLO {fallo}");
    }
    println!(
        "Verificados: {correctos} correctos, {} fallos, {} avisos.",
        fallos.len(),
        avisos.len()
    );
    if fallos.is_empty() {
        ExitCode::SUCCESS
    } else {
        ExitCode::from(2)
    }
}

fn modo_sidecars(raiz: &Path) -> ExitCode {
    let (ficheros, avisos) = recorrer(raiz);
    let mut entradas = Vec::new();
    let mut fallos = Vec::new();
    for sidecar in ficheros.iter().filter(|p| es_sidecar(p)) {
        let base = sidecar.parent().unwrap_or(raiz);
        match fs::read_to_string(sidecar) {
            Ok(texto) => entradas_de_texto(
                &texto,
                base,
                &sidecar.display().to_string(),
                &mut entradas,
                &mut fallos,
            ),
            Err(e) => fallos.push(format!("sidecar ilegible: {} ({e})", sidecar.display())),
        }
    }
    verificar(entradas, fallos, avisos)
}

fn modo_manifiesto(raiz: &Path, manifiesto: &Path) -> ExitCode {
    match fs::read_to_string(manifiesto) {
        Ok(texto) => {
            let mut entradas = Vec::new();
            let mut fallos = Vec::new();
            entradas_de_texto(
                &texto,
                raiz,
                &manifiesto.display().to_string(),
                &mut entradas,
                &mut fallos,
            );
            verificar(entradas, fallos, Vec::new())
        }
        Err(e) => {
            eprintln!("No se pudo leer el manifiesto {} ({e})", manifiesto.display());
            ExitCode::from(1)
        }
    }
}

fn modo_generar(raiz: &Path, destino: &Path) -> ExitCode {
    if destino.exists() {
        eprintln!(
            "El manifiesto {} ya existe; no se sobrescribe. Bórralo a mano si es lo que quieres.",
            destino.display()
        );
        return ExitCode::from(1);
    }
    // Ruta absoluta del destino para excluirlo si vive dentro de la raíz.
    let destino_abs = if destino.is_absolute() {
        destino.to_path_buf()
    } else {
        match env::current_dir() {
            Ok(cwd) => cwd.join(destino),
            Err(_) => destino.to_path_buf(),
        }
    };
    let raiz_abs = fs::canonicalize(raiz).unwrap_or_else(|_| raiz.to_path_buf());

    let (ficheros, avisos) = recorrer(raiz);
    for aviso in &avisos {
        eprintln!("AVISO {aviso}");
    }
    let mut lineas = String::new();
    let mut cuenta = 0usize;
    for fichero in &ficheros {
        let absoluto = raiz_abs.join(fichero.strip_prefix(raiz).unwrap_or(fichero));
        if absoluto == destino_abs {
            continue;
        }
        let relativo = match fichero.strip_prefix(raiz) {
            Ok(r) => r,
            Err(_) => continue,
        };
        let nombre = relativo.to_string_lossy().replace('\\', "/");
        if nombre.contains('\n') || nombre.contains('\r') {
            eprintln!("FALLO nombre con salto de línea, no cabe en un manifiesto: {nombre:?}");
            return ExitCode::from(2);
        }
        match hash_file(fichero) {
            Ok(hash) => {
                lineas.push_str(&format!("{hash}  {nombre}\n"));
                cuenta += 1;
            }
            Err(e) => {
                eprintln!("FALLO no se pudo leer {} ({e})", fichero.display());
                return ExitCode::from(2);
            }
        }
    }
    if cuenta == 0 {
        eprintln!("No hay ficheros bajo {}; no se genera manifiesto vacío.", raiz.display());
        return ExitCode::from(1);
    }
    // create_new: si apareció entre la comprobación y ahora, no se pisa.
    match fs::OpenOptions::new().write(true).create_new(true).open(destino) {
        Ok(mut f) => match f.write_all(lineas.as_bytes()) {
            Ok(()) => {
                println!("Manifiesto generado: {} ({cuenta} ficheros).", destino.display());
                ExitCode::SUCCESS
            }
            Err(e) => {
                eprintln!("Error escribiendo {} ({e})", destino.display());
                ExitCode::from(1)
            }
        },
        Err(e) => {
            eprintln!("No se pudo crear {} ({e})", destino.display());
            ExitCode::from(1)
        }
    }
}

fn main() -> ExitCode {
    let argv: Vec<OsString> = env::args_os().skip(1).collect();
    let args = match parse_args(argv) {
        Ok(a) => a,
        Err(mensaje) => {
            // --help también llega por aquí: va a stdout si es solo la ayuda.
            if mensaje == USO {
                println!("{USO}");
                return ExitCode::SUCCESS;
            }
            eprintln!("{mensaje}");
            return ExitCode::from(1);
        }
    };
    match fs::metadata(&args.raiz) {
        Ok(md) if md.is_dir() => {}
        Ok(_) => {
            eprintln!("La raíz {} no es un directorio.", args.raiz.display());
            return ExitCode::from(1);
        }
        Err(e) => {
            eprintln!("No se pudo acceder a la raíz {} ({e})", args.raiz.display());
            return ExitCode::from(1);
        }
    }
    match &args.modo {
        Modo::Sidecars => modo_sidecars(&args.raiz),
        Modo::Manifiesto(f) => modo_manifiesto(&args.raiz, f),
        Modo::Generar(f) => modo_generar(&args.raiz, f),
    }
}

// ------------------------------------------------------------------ tests

#[cfg(test)]
mod tests {
    use super::*;

    fn hash_de(datos: &[u8]) -> String {
        let mut h = Sha256::new();
        h.update(datos);
        hex(&h.finalize())
    }

    #[test]
    fn vectores_conocidos() {
        // Vectores clásicos FIPS 180-4 / RFC 4634.
        assert_eq!(
            hash_de(b""),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        );
        assert_eq!(
            hash_de(b"abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
        assert_eq!(
            hash_de(b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        );
        assert_eq!(
            hash_de(&vec![b'a'; 1_000_000]),
            "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0"
        );
    }

    #[test]
    fn streaming_equivale_a_una_sola_pasada_en_los_bordes() {
        // Bordes de relleno (55/56/64) y de bloque, alimentando a trozos.
        for len in [0usize, 1, 55, 56, 57, 63, 64, 65, 119, 120, 128, 1000] {
            let datos: Vec<u8> = (0..len).map(|i| (i % 251) as u8).collect();
            let esperado = hash_de(&datos);
            for trozo in [1usize, 7, 64, 65] {
                let mut h = Sha256::new();
                for parte in datos.chunks(trozo.max(1)) {
                    h.update(parte);
                }
                assert_eq!(hex(&h.finalize()), esperado, "len={len} trozo={trozo}");
            }
        }
    }

    #[test]
    fn parseo_de_lineas() {
        let hash = "A".repeat(64);
        let (h, r) = parse_linea(&format!("{hash}  ISO/SystemRescue.iso"))
            .unwrap()
            .unwrap();
        assert_eq!(h, "a".repeat(64));
        assert_eq!(r, "ISO/SystemRescue.iso");
        let (_, r) = parse_linea(&format!("{hash} *con espacios.iso"))
            .unwrap()
            .unwrap();
        assert_eq!(r, "con espacios.iso");
        assert!(parse_linea("").unwrap().is_none());
        assert!(parse_linea("# comentario").unwrap().is_none());
        assert!(parse_linea("xyz  fichero").is_err());
        assert!(parse_linea(&hash).is_err());
    }

    #[test]
    fn rutas_que_escapan_se_rechazan() {
        assert!(ruta_relativa_segura("ISO/a.iso").is_some());
        assert!(ruta_relativa_segura("ISO\\a.iso").is_some());
        assert!(ruta_relativa_segura("./a.iso").is_some());
        assert!(ruta_relativa_segura("../fuera").is_none());
        assert!(ruta_relativa_segura("ISO/../../fuera").is_none());
        assert!(ruta_relativa_segura("/etc/passwd").is_none());
        assert!(ruta_relativa_segura("C:\\Windows\\a").is_none());
        assert!(ruta_relativa_segura("").is_none());
    }
}
