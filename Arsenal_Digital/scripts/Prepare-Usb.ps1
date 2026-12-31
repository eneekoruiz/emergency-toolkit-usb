<#
.SYNOPSIS
    Prepara el USB de rescate de principio a fin, en un solo paso.
.DESCRIPTION
    Descarga y verifica, extrae Memtest86+, trae Sysinternals y MSERT, valida, copia al pendrive y
    vuelve a comprobar los hashes ya en el pendrive. Se puede repetir: lo que ya esta bien no se baja otra vez.

    Antes hay que instalar Ventoy en el pendrive (USB_RESCATE_VENTOY\docs\VENTOY_INSTALACION.md).
    El USB de Tails se graba aparte, en crudo.
.EXAMPLE
    .\Prepare-Usb.ps1 -RescueDrive E:
.EXAMPLE
    .\Prepare-Usb.ps1
    Sin -RescueDrive descarga y valida, pero no copia nada.
#>
[CmdletBinding()]
param(
    [string]$RescueDrive,
    [switch]$IncludeOptional
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
function Invoke-Script {
    param([string]$Title, [string]$Name, [hashtable]$Arguments = @{})
    Write-Host "`n== $Title" -ForegroundColor Cyan
    $global:LASTEXITCODE = 0
    & (Join-Path $ScriptRoot $Name) @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Name ha terminado con errores (codigo $LASTEXITCODE). No sigas hasta resolverlos." }
}

# Mejor saberlo ahora que despues de bajar 12 GB.
if ($RescueDrive) { $RescueDrive = $RescueDrive.TrimEnd('\') + '\' }
if ($RescueDrive -and -not (Test-Path $RescueDrive)) { throw "No encuentro la unidad $RescueDrive." }

Invoke-Script -Title '1/5 Descargar y verificar' -Name 'Build-Arsenal.ps1' -Arguments @{ IncludeOptional = $IncludeOptional }
Invoke-Script -Title '2/5 Preparar Memtest86+' -Name 'Expand-HardwarePayloads.ps1'
Invoke-Script -Title '3/5 Sysinternals y Microsoft Safety Scanner' -Name 'Install-WindowsFieldKit.ps1'
Invoke-Script -Title '4/5 Validar' -Name 'Validate-Arsenal.ps1'
if (-not $RescueDrive) {
    Write-Host "`nTodo descargado y validado. Para copiarlo: .\Prepare-Usb.ps1 -RescueDrive E:" -ForegroundColor Green
    return
}
Invoke-Script -Title '5/5 Copiar al pendrive y comprobar la copia' -Name 'Export-ToUsb.ps1' -Arguments @{ RescueDrive = $RescueDrive }
Invoke-Script -Title 'Comprobar los hashes en el pendrive' -Name 'Verify-Arsenal.ps1' -Arguments @{ Root = $RescueDrive }
Write-Host "`nCopia verificada. Falta lo que ningun script puede hacer por ti: arrancarlo en un equipo real y apuntarlo en TESTED_BOOT_MATRIX.md." -ForegroundColor Green
