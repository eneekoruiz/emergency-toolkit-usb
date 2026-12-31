[CmdletBinding()]
param(
    [string]$Root
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $Root) {
    $Root = (Resolve-Path (Join-Path $ScriptRoot '..')).Path
    # En el pendrive los scripts van en tools\arsenal_scripts: se comprueba la unidad entera y no solo tools.
    if (Test-Path -LiteralPath (Join-Path $Root '../ventoy')) { $Root = (Resolve-Path (Join-Path $Root '..')).Path }
}

$sidecars = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Filter '*.sha256' -ErrorAction SilentlyContinue) # la raiz de una unidad tiene carpetas del sistema sin permiso
if (-not $sidecars) {
    Write-Warning "No .sha256 files found under $Root"
    exit 1
}

# Cada archivo.sha256 lleva el hash del archivo que tiene al lado.
$failures = @()
foreach ($sidecar in $sidecars) {
    $target = $sidecar.FullName -replace '\.sha256$', ''
    $expected = [regex]::Match([string](Get-Content -Raw -LiteralPath $sidecar.FullName), '(?m)^[a-fA-F0-9]{64}').Value
    if (-not $expected) { $failures += "Invalid sha256 sidecar: $($sidecar.FullName)"; continue }
    if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { $failures += "Missing file for sidecar: $target"; continue }
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $target).Hash
    if ($actual -ne $expected) { $failures += "Hash mismatch: $target expected $expected actual $actual"; continue }
    Write-Host "OK $target"
}

if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Error $_ -ErrorAction Continue }
    exit 2
}

Write-Host 'All SHA-256 sidecars verified.'
