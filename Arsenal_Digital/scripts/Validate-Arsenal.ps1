<#
.SYNOPSIS
    Valida consistencia operativa del Arsenal Digital.
.DESCRIPTION
    Comprueba parseo de scripts, manifiesto tools.json (ids unicos, payloads
    derivados del manifiesto en vez de rutas fijas con version), sidecars
    SHA-256, edad/firma de MSERT, ventoy.json y documentos obligatorios.
    Los assets marcados optional=true en el manifiesto solo avisan si faltan.
    No modifica archivos.
#>
[CmdletBinding()]
param(
    [string]$Root,
    [switch]$SkipPayloadCheck = [bool]$env:CI
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $Root) { $Root = (Resolve-Path (Join-Path $ScriptRoot '..')).Path }

$failures = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]
function Add-Failure([string]$Message) { $failures.Add($Message) | Out-Null }
function Add-Warning([string]$Message) { $warnings.Add($Message) | Out-Null }
function Get-Prop {
    param([pscustomobject]$Object, [string]$Name, $Default = $null)
    if ($Object.PSObject.Properties.Name -contains $Name) { return $Object.$Name }
    return $Default
}

Get-ChildItem -Path (Join-Path $Root 'scripts') -Filter '*.ps1' -Recurse | ForEach-Object {
    $scriptFile = $_
    try { [scriptblock]::Create((Get-Content -Raw $scriptFile.FullName)) | Out-Null }
    catch { Add-Failure "PowerShell parse failed: $($scriptFile.Name): $($_.Exception.Message)" }
}

$manifestPath = Join-Path $Root '00_MANIFIESTOS\tools.json'
$manifest = $null
try { $manifest = Get-Content -Raw -Path $manifestPath | ConvertFrom-Json }
catch { Add-Failure "tools.json no parsea: $($_.Exception.Message)" }

if ($manifest) {
    $ids = @($manifest.assets | ForEach-Object { $_.id })
    $dupes = $ids | Group-Object | Where-Object { $_.Count -gt 1 }
    foreach ($dupe in $dupes) { Add-Failure "Id duplicado en tools.json: $($dupe.Name)" }

    if (-not $SkipPayloadCheck) {
        foreach ($asset in $manifest.assets) {
            if ((Get-Prop $asset 'enabled' $true) -eq $false) { continue }
            $optional = [bool](Get-Prop $asset 'optional' $false)
            $destDir = Join-Path $Root ([string]$asset.destination -replace '/', '\')
            # Nombre estable del manifiesto; si contiene 'latest', acepta tambien
            # el nombre real de la release (compatibilidad con descargas antiguas).
            $pattern = [string]$asset.fileName -replace 'latest', '*'
            $found = @()
            if (Test-Path $destDir) {
                $found = @(Get-ChildItem -Path $destDir -Filter $pattern -File -ErrorAction SilentlyContinue)
            }
            if ($found.Count -eq 0) {
                $msg = "Missing payload: $($asset.id) ($($asset.destination)/$($asset.fileName))"
                if ($optional) { Add-Warning "$msg [opcional]" } else { Add-Failure $msg }
                continue
            }
            foreach ($file in $found) {
                if (-not (Test-Path "$($file.FullName).sha256")) {
                    $msg = "Missing SHA-256 sidecar: $($file.FullName)"
                    if ($optional) { Add-Warning "$msg [opcional]" } else { Add-Failure $msg }
                }
            }
        }

        # Payloads que no salen del manifiesto: Memtest extraido y field kit Windows.
        $memtestIso = @(Get-ChildItem -Path (Join-Path $Root 'USB_RESCATE_VENTOY\ISO\04_hardware') -Filter '*.iso' -File -ErrorAction SilentlyContinue)
        if ($memtestIso.Count -eq 0) {
            Add-Warning 'Memtest86+ ISO no extraida todavia: ejecuta scripts\Expand-HardwarePayloads.ps1'
        }
        foreach ($rel in @('USB_RESCATE_VENTOY\tools\windows\msert-x64.exe', 'USB_RESCATE_VENTOY\tools\windows\SysinternalsSuite.zip')) {
            if (-not (Test-Path (Join-Path $Root $rel))) {
                Add-Failure "Missing critical payload: $rel (ejecuta scripts\Install-WindowsFieldKit.ps1)"
            }
        }

        $msert = Join-Path $Root 'USB_RESCATE_VENTOY\tools\windows\msert-x64.exe'
        if (Test-Path $msert) {
            $age = ((Get-Date) - (Get-Item $msert).LastWriteTime).TotalDays
            if ($age -gt 10) { Add-Warning "MSERT older than 10 days: $([math]::Round($age,1)) days" }
            $sig = Get-AuthenticodeSignature -FilePath $msert
            if ($sig.Status -ne 'Valid' -or -not $sig.SignerCertificate -or $sig.SignerCertificate.Subject -notmatch 'Microsoft Corporation') {
                Add-Failure "MSERT signature invalid: $($sig.Status)"
            }
        }
    } else {
        Write-Host 'Skipping physical ISO and binary payload checks in CI mode.'
    }
}

$ventoyJson = Join-Path $Root 'USB_RESCATE_VENTOY\ventoy\ventoy.json'
$ventoy = $null
try { $ventoy = Get-Content -Raw -Path $ventoyJson | ConvertFrom-Json }
catch { Add-Failure "ventoy.json no parsea: $($_.Exception.Message)" }

# Cada alias del menu tiene que apuntar a una ISO del manifiesto, y al reves: al subir una version es facil cambiar solo uno.
if ($ventoy -and $manifest) {
    $isos = @($manifest.assets | Where-Object { (Get-Prop $_ 'enabled' $true) -ne $false -and $_.profile -eq 'USB_RESCATE_VENTOY' -and $_.fileName -like '*.iso' } |
        ForEach-Object { '/' + (([string]$_.destination -replace '^USB_RESCATE_VENTOY/', '') + '/' + $_.fileName) })
    $isos += '/ISO/04_hardware/grub-memtest.iso'
    $aliases = @($ventoy.menu_alias | ForEach-Object { $_.image })
    foreach ($iso in $isos | Where-Object { $_ -notin $aliases }) { Add-Failure "ventoy.json no tiene alias para $iso" }
    foreach ($alias in $aliases | Where-Object { $_ -notin $isos }) { Add-Failure "ventoy.json apunta a una ISO que no esta en el manifiesto: $alias" }
}

$requiredDocs = @(
    'README_OPERATIVO.md',
    'TESTED_BOOT_MATRIX.md',
    'OPERATIONAL_ACCEPTANCE_CHECKLIST.md',
    'INVENTARIO_HARDWARE.md',
    'PLAYBOOKS',
    'USB_RESCATE_VENTOY\docs\DATA_RECOVERY.md',
    'USB_RESCATE_VENTOY\docs\WINDOWS_FIELD_KIT.md',
    'USB_RESCATE_VENTOY\docs\VENTOY_INSTALACION.md',
    'USB_RESCATE_VENTOY\docs\WINDOWS_ISO_Y_DRIVERS.md',
    'USB_RESCATE_VENTOY\docs\PORTABLES_OPCIONALES.md',
    'SECRETS\PROTOCOLO_BOVEDA.md'
)
foreach ($rel in $requiredDocs) {
    if (-not (Test-Path (Join-Path $Root $rel))) { Add-Failure "Missing required doc: $rel" }
}
$emergencySheet = Join-Path (Split-Path -Parent $Root) 'EMERGENCIA_1_PAGINA.md'
if (-not (Test-Path $emergencySheet)) { Add-Failure 'Missing required doc: EMERGENCIA_1_PAGINA.md (raiz del repo)' }

if ($warnings.Count -gt 0) { $warnings | ForEach-Object { Write-Warning $_ } }
if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Error $_ -ErrorAction Continue }
    exit 2
}
Write-Host 'Operational validation OK.'
