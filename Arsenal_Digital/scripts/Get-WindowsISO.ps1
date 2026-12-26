<#
.SYNOPSIS
    Helper para obtener y registrar ISOs oficiales de Windows / WinRE.
.DESCRIPTION
    Por licencia no se incluyen ISOs de Windows en el repo ni en el manifiesto,
    y Microsoft no ofrece una URL directa estable y verificable para automatizar
    la descarga: es un paso manual claro. Este helper imprime el procedimiento
    oficial, localiza Rufus sea cual sea su version, prepara la carpeta destino
    y, con -IsoPath, registra la ISO descargada (SHA-256 sidecar + registro
    Markdown con edicion/idioma/fecha) para que quede auditable offline.
.EXAMPLE
    .\Get-WindowsISO.ps1
.EXAMPLE
    .\Get-WindowsISO.ps1 -IsoPath .\Win11_24H2_Spanish_x64.iso -Edition 'Windows 11 Pro' -Language 'es-ES'
#>
[CmdletBinding()]
param(
    [switch]$OpenOfficialPage,
    [string]$IsoPath,
    [string]$Edition,
    [string]$Language,
    [string]$SourceUrl = 'https://www.microsoft.com/software-download/'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$officialUrl = 'https://www.microsoft.com/software-download/'
$ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$Root = (Resolve-Path (Join-Path $ScriptRoot '..')).Path
$windowsToolsDir = Join-Path $Root 'USB_RESCATE_VENTOY\tools\windows'
$windowsIsoDir = Join-Path $Root 'USB_RESCATE_VENTOY\ISO\05_installers\windows'

Write-Host '=========================================='
Write-Host ' WINDOWS ISO ACQUISITION HELPER'
Write-Host '=========================================='
Write-Host 'Official Microsoft download page:'
Write-Host $officialUrl
Write-Host ''
Write-Host 'Recommended workflow (manual, por licencia):'
Write-Host '1. Descarga la ISO desde Microsoft (Media Creation Tool o descarga directa oficial) o con el modo descarga de Rufus.'
Write-Host '2. Guardala en:'
Write-Host "   $windowsIsoDir"
Write-Host '3. Registrala con este mismo script: -IsoPath <ruta> -Edition <edicion> -Language <idioma>.'
Write-Host '4. No subas ISOs de Windows a GitHub (estan en .gitignore).'
Write-Host '5. WinRE: si Windows no arranca, arranca la ISO desde Ventoy y usa "Reparar el equipo" > Solucionar problemas;'
Write-Host '   para drivers de almacenamiento/red durante la instalacion, ver docs\WINDOWS_ISO_Y_DRIVERS.md.'
Write-Host ''

$rufus = $null
if (Test-Path $windowsToolsDir) {
    $rufus = Get-ChildItem -Path $windowsToolsDir -Filter 'rufus*.exe' -File |
        Where-Object { $_.Name -notmatch 'arm64|_x86' } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
}
if ($rufus) { Write-Host "Rufus present: $($rufus.FullName)" }
else { Write-Warning "Rufus not found in $windowsToolsDir (ejecuta Build-Arsenal.ps1)" }

if ($IsoPath) {
    $iso = Resolve-Path $IsoPath
    New-Item -ItemType Directory -Force -Path $windowsIsoDir | Out-Null
    $dest = Join-Path $windowsIsoDir (Split-Path -Leaf $iso.Path)
    if ($iso.Path -ne $dest) { Copy-Item -LiteralPath $iso.Path -Destination $dest -Force }
    $hash = (Get-FileHash -Algorithm SHA256 -Path $dest).Hash.ToLowerInvariant()
    "$hash *$(Split-Path -Leaf $dest)" | Set-Content -Path "$dest.sha256" -Encoding ASCII
    $registro = Join-Path $windowsIsoDir 'WINDOWS_ISO_REGISTRO.md'
    if (-not (Test-Path $registro)) {
        @('# Registro de ISOs de Windows (manual, no redistribuir)', '',
          '| Archivo | Edicion | Idioma | Fecha UTC | Fuente | SHA-256 |',
          '| --- | --- | --- | --- | --- | --- |') | Set-Content -Path $registro -Encoding UTF8
    }
    $line = '| {0} | {1} | {2} | {3} | {4} | {5} |' -f (Split-Path -Leaf $dest), $Edition, $Language, `
        (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd'), $SourceUrl, $hash
    Add-Content -Path $registro -Value $line -Encoding UTF8
    Write-Host "ISO registrada: $dest"
    Write-Host "SHA-256: $hash"
}

if ($OpenOfficialPage) { Start-Process $officialUrl }
