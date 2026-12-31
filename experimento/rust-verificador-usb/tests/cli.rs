//! Tests de integración del binario, sin dependencias de desarrollo.

use std::fs;
use std::path::PathBuf;
use std::process::{Command, Output};
use std::sync::atomic::{AtomicUsize, Ordering};

const HASH_ABC: &str = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";

static CONTADOR: AtomicUsize = AtomicUsize::new(0);

fn dir_temporal(nombre: &str) -> PathBuf {
    let n = CONTADOR.fetch_add(1, Ordering::SeqCst);
    let dir = std::env::temp_dir().join(format!(
        "verificador-usb-test-{}-{nombre}-{n}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn ejecutar(args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_verificador-usb"))
        .args(args)
        .output()
        .unwrap()
}

fn codigo(salida: &Output) -> i32 {
    salida.status.code().unwrap_or(-1)
}

#[test]
fn sidecar_correcto_e_incorrecto() {
    let dir = dir_temporal("sidecar");
    fs::write(dir.join("a.iso"), b"abc").unwrap();
    fs::write(dir.join("a.iso.sha256"), format!("{HASH_ABC}  a.iso\n")).unwrap();
    let salida = ejecutar(&[dir.to_str().unwrap()]);
    assert_eq!(codigo(&salida), 0, "{}", String::from_utf8_lossy(&salida.stderr));

    fs::write(dir.join("a.iso"), b"manipulado").unwrap();
    let salida = ejecutar(&[dir.to_str().unwrap()]);
    assert_eq!(codigo(&salida), 2);
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn sidecar_multilinea_y_ausente() {
    let dir = dir_temporal("multilinea");
    fs::create_dir_all(dir.join("ISO")).unwrap();
    fs::write(dir.join("ISO/a.iso"), b"abc").unwrap();
    // Verify-Arsenal.ps1 solo lee la primera línea; aquí se leen todas y la
    // segunda apunta a un fichero que falta: debe fallar con 2.
    fs::write(
        dir.join("ISO/todo.sha256"),
        format!("{HASH_ABC}  a.iso\n{HASH_ABC}  falta.iso\n"),
    )
    .unwrap();
    let salida = ejecutar(&[dir.to_str().unwrap()]);
    assert_eq!(codigo(&salida), 2);
    assert!(String::from_utf8_lossy(&salida.stderr).contains("ausente"));
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn sin_sidecars_es_codigo_1() {
    let dir = dir_temporal("vacio");
    fs::write(dir.join("suelto.txt"), b"abc").unwrap();
    let salida = ejecutar(&[dir.to_str().unwrap()]);
    assert_eq!(codigo(&salida), 1);
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn manifiesto_que_escapa_de_la_raiz_se_rechaza() {
    let dir = dir_temporal("escape");
    let manifiesto = dir.join("manifiesto.sha256");
    fs::write(&manifiesto, format!("{HASH_ABC}  ../fuera.txt\n")).unwrap();
    let salida = ejecutar(&[
        dir.to_str().unwrap(),
        "--manifiesto",
        manifiesto.to_str().unwrap(),
    ]);
    assert_eq!(codigo(&salida), 2);
    assert!(String::from_utf8_lossy(&salida.stderr).contains("rechazada"));
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn generar_y_verificar_ida_y_vuelta() {
    let dir = dir_temporal("generar");
    fs::create_dir_all(dir.join("ISO")).unwrap();
    fs::write(dir.join("ISO/a.iso"), b"abc").unwrap();
    fs::write(dir.join("leeme.txt"), b"hola").unwrap();
    let manifiesto = dir.join("MANIFIESTO.sha256");

    let salida = ejecutar(&[
        dir.to_str().unwrap(),
        "--generar",
        manifiesto.to_str().unwrap(),
    ]);
    assert_eq!(codigo(&salida), 0, "{}", String::from_utf8_lossy(&salida.stderr));
    let texto = fs::read_to_string(&manifiesto).unwrap();
    assert!(texto.contains("ISO/a.iso"), "{texto}");
    assert!(!texto.contains("MANIFIESTO"), "no debe incluirse a sí mismo: {texto}");

    // No sobrescribe un manifiesto existente.
    let salida = ejecutar(&[
        dir.to_str().unwrap(),
        "--generar",
        manifiesto.to_str().unwrap(),
    ]);
    assert_eq!(codigo(&salida), 1);

    let salida = ejecutar(&[
        dir.to_str().unwrap(),
        "--manifiesto",
        manifiesto.to_str().unwrap(),
    ]);
    assert_eq!(codigo(&salida), 0, "{}", String::from_utf8_lossy(&salida.stderr));

    fs::write(dir.join("leeme.txt"), b"otra cosa").unwrap();
    let salida = ejecutar(&[
        dir.to_str().unwrap(),
        "--manifiesto",
        manifiesto.to_str().unwrap(),
    ]);
    assert_eq!(codigo(&salida), 2);
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn raiz_inexistente_es_codigo_1() {
    let salida = ejecutar(&["/no/existe/verificador-usb"]);
    assert_eq!(codigo(&salida), 1);
}
