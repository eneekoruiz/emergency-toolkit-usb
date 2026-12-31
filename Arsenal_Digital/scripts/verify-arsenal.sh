#!/bin/sh
# Comprueba el pendrive desde Linux (SystemRescue, Tails...) sin instalar nada:
#   sh tools/arsenal_scripts/verify-arsenal.sh [carpeta]
# Cada archivo.sha256 lleva el hash del archivo que tiene al lado.
root=${1:-$(dirname "$0")/..}
# En el pendrive, la unidad entera y no solo tools.
[ -n "$1" ] || [ ! -d "$root/../ventoy" ] || root=$root/..
find "$root" -name '*.sha256' 2>/dev/null | {
  checked=0 bad=0
  while IFS= read -r sidecar; do
    file=${sidecar%.sha256}
    checked=$((checked + 1))
    expected=$(tr -d '\r' < "$sidecar" | tr A-F a-f | grep -oE '^[0-9a-f]{64}' | head -n 1)
    actual=$(sha256sum 2>/dev/null < "$file" | cut -c1-64)
    if [ -n "$expected" ] && [ "$expected" = "$actual" ]; then echo "OK    $file"; else echo "FALLA $file"; bad=$((bad + 1)); fi
  done
  echo "$checked comprobados, $bad con fallo."
  [ "$checked" -gt 0 ] && [ "$bad" -eq 0 ]
} 2>/dev/null
