<#
.SYNOPSIS
    Copia el USB de rescate (Ventoy) ya construido a una unidad montada.
.DESCRIPTION
    Copia USB_RESCATE_VENTOY a la raiz del pendrive de rescate y anade la
    documentacion offline (PLAYBOOKS, README operativo, checklist, inventario,
    matriz de arranque, chuleta de emergencia, manifiestos y scripts) en docs\.

    Tails NO se copia aqui: copiar la .img como archivo no crea un USB
    arrancable. Graba la imagen en crudo (modo DD) sobre su USB dedicado con
    Rufus/balenaEtcher y crea la persistencia cifrada en el primer arranque.
    El parametro -PrivacyDrive se conserva por compatibilidad, pero solo se
    usa para comprobar que no es la misma unidad que el rescate: no se
    escribe nada en el USB de Tails.

    Antes de copiar, instala Ventoy en el pendrive de rescate (ver
    USB_RESCATE_VENTOY\docs\VENTOY_INSTALACION.md). Este script no formatea
    ni particiona nada.
.EXAMPLE
    .\Export-ToUsb.ps1 -RescueDrive E: -WhatIf
.EXAMPLE
    .\Export-ToUsb.ps1 -RescueDrive E:
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)] [string]$RescueDrive,
    [string]$PrivacyDrive,
    [string]$Root
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $Root) { $Root = (Resolve-Path (Join-Path $ScriptRoot '..')).Path }
$RepoRoot = (Resolve-Path (Join-Path $Root '..')).Path

function Assert-DriveRoot {
    param([Parameter(Mandatory)] [string]$Drive)
    if ($Drive -match '^[A-Za-z]:$') { $Drive = "$Drive\" }
    $resolved = Resolve-Path $Drive
    if (-not $resolved.Path.EndsWith('\')) { return ($resolved.Path + '\') }
    return $resolved.Path
}

$rescueRoot = Assert-DriveRoot -Drive $RescueDrive

if ($env:SystemDrive -and $rescueRoot -eq ($env:SystemDrive + '\')) {
    throw "RescueDrive es la unidad del sistema ($rescueRoot). Abortando."
}
if ($PrivacyDrive) {
    $privacyRoot = Assert-DriveRoot -Drive $PrivacyDrive
    if ($privacyRoot -eq $rescueRoot) {
        throw 'RescueDrive y PrivacyDrive son la misma unidad. Abortando.'
    }
    Write-Warning 'PrivacyDrive ignorado a proposito: Tails no se copia como archivo. Graba la .img en crudo (DD) en su USB dedicado y crea la persistencia en el primer arranque.'
}

# Identificacion de la unidad destino antes de escribir (modelo/serie si el SO los expone).
try {
    $letter = $rescueRoot.Substring(0, 1)
    $volume = Get-Volume -DriveLetter $letter -ErrorAction Stop
    Write-Host ("Destino rescate: {0}  etiqueta='{1}'  sistema={2}  libre={3:N1} GB de {4:N1} GB" -f `
        $rescueRoot, $volume.FileSystemLabel, $volume.FileSystem, ($volume.SizeRemaining / 1GB), ($volume.Size / 1GB))
    $partition = Get-Partition -DriveLetter $letter -ErrorAction Stop
    $disk = Get-Disk -Number $partition.DiskNumber -ErrorAction Stop
    Write-Host ("Disco fisico: #{0} {1}  serie={2}  bus={3}" -f $disk.Number, $disk.FriendlyName, $disk.SerialNumber, $disk.BusType)
    if ($disk.BusType -ne 'USB') {
        Write-Warning "El disco destino no se anuncia como USB (bus=$($disk.BusType)). Comprueba dos veces la letra antes de confirmar."
    }
} catch {
    Write-Warning "No se pudo identificar la unidad destino: $($_.Exception.Message)"
}

# Preparan el pendrive desde el PC: necesitan las carpetas del repo y en el pendrive no funcionarian.
$prepareOnly = @('Build-Arsenal.ps1', 'Download-EmergencyTools.ps1', 'Expand-HardwarePayloads.ps1', 'Export-ToUsb.ps1', 'Get-WindowsISO.ps1', 'Install-ArsenalFolder.ps1', 'Install-WindowsFieldKit.ps1', 'Prepare-Usb.ps1', 'Update-Arsenal.ps1', 'Validate-Arsenal.ps1', 'AssetSelection.ps1')
$copies = @(
    @{ Source = Join-Path $Root 'USB_RESCATE_VENTOY'; Target = $rescueRoot },
    @{ Source = Join-Path $Root 'PLAYBOOKS'; Target = Join-Path $rescueRoot 'docs\PLAYBOOKS' },
    @{ Source = Join-Path $Root '00_MANIFIESTOS'; Target = Join-Path $rescueRoot 'docs\00_MANIFIESTOS' },
    @{ Source = Join-Path $Root 'scripts'; Target = Join-Path $rescueRoot 'tools\arsenal_scripts' }
)
$files = @(
    @{ Source = Join-Path $Root 'README_OPERATIVO.md'; Target = Join-Path $rescueRoot 'docs\README_OPERATIVO.md' },
    @{ Source = Join-Path $Root 'OPERATIONAL_ACCEPTANCE_CHECKLIST.md'; Target = Join-Path $rescueRoot 'docs\OPERATIONAL_ACCEPTANCE_CHECKLIST.md' },
    @{ Source = Join-Path $Root 'INVENTARIO_HARDWARE.md'; Target = Join-Path $rescueRoot 'docs\INVENTARIO_HARDWARE.md' },
    @{ Source = Join-Path $Root 'TESTED_BOOT_MATRIX.md'; Target = Join-Path $rescueRoot 'docs\TESTED_BOOT_MATRIX.md' },
    # En la raiz y en .txt: se abre con doble clic en cualquier Windows.
    @{ Source = Join-Path $RepoRoot 'EMERGENCIA_1_PAGINA.md'; Target = Join-Path $rescueRoot 'EMPIEZA_AQUI.txt' },
    @{ Source = Join-Path $RepoRoot 'EMERGENCIA_1_PAGINA.md'; Target = Join-Path $rescueRoot 'docs\EMERGENCIA_1_PAGINA.md' },
    @{ Source = Join-Path $RepoRoot 'README.md'; Target = Join-Path $rescueRoot 'docs\README.md' }
)
# Huecos preparados para uso manual documentado (ISO de Windows y drivers).
$emptyDirs = @(
    'ISO\05_installers\windows',
    'drivers\red',
    'drivers\almacenamiento'
)

foreach ($copy in $copies) {
    if (-not (Test-Path $copy.Source)) { Write-Warning "Origen no encontrado, se omite: $($copy.Source)"; continue }
    if ($PSCmdlet.ShouldProcess($copy.Target, "Copy from $($copy.Source)")) {
        New-Item -ItemType Directory -Force -Path $copy.Target | Out-Null
        robocopy $copy.Source $copy.Target /E /R:2 /W:2 /NFL /NDL /NP /XF $prepareOnly | Out-Null
        if ($LASTEXITCODE -gt 7) { throw "Robocopy failed with code $LASTEXITCODE for $($copy.Source)" }
    }
}
foreach ($file in $files) {
    if (-not (Test-Path $file.Source)) { Write-Warning "Archivo no encontrado, se omite: $($file.Source)"; continue }
    if ($PSCmdlet.ShouldProcess($file.Target, "Copy file $($file.Source)")) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $file.Target) | Out-Null
        Copy-Item -LiteralPath $file.Source -Destination $file.Target -Force
    }
}
foreach ($dir in $emptyDirs) {
    $target = Join-Path $rescueRoot $dir
    if ($PSCmdlet.ShouldProcess($target, 'Create placeholder directory')) {
        New-Item -ItemType Directory -Force -Path $target | Out-Null
    }
}

Write-Host 'Export complete (solo rescate). Tails: graba la .img en crudo en su USB dedicado; no se ha escrito nada en el USB de privacidad.'
Write-Host "Comprueba la copia: .\Verify-Arsenal.ps1 -Root $rescueRoot (desde Linux: sh tools/arsenal_scripts/verify-arsenal.sh)"
# Robocopy devuelve 1 cuando ha copiado bien: que no parezca un error a quien llame a este script.
$global:LASTEXITCODE = 0
