<#
.SYNOPSIS
    Pruebas sin red ni Windows de lo que puede dejar el kit a medias. Las ejecuta la CI.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $Root 'scripts/lib/AssetSelection.ps1')
$manifest = Get-Content -Raw (Join-Path $Root '00_MANIFIESTOS/tools.json') | ConvertFrom-Json
$script:failed = 0
function Assert-That([string]$What, [bool]$Condition) {
    if ($Condition) { Write-Host "ok    $What" } else { Write-Host "FALLA $What" -ForegroundColor Red; $script:failed++ }
}

# Nombres con la forma de los que publica cada proyecto: el que toca y los que hay que dejar fuera.
$releases = @{
    'rufus' = @{ Good = 'rufus-4.9.exe'; Bad = @('rufus-4.9_arm64.exe', 'rufus-4.9_x86.exe') }
    'keepassxc-portable' = @{ Good = 'KeePassXC-2.8.0-x64.zip'; Bad = @('KeePassXC-2.8.0-x64.zip.DIGEST', 'KeePassXC-2.8.0-x64.zip.sig', 'KeePassXC-2.8.0-x64.msi') }
    'shredos' = @{ Good = 'shredos-2025.11_28_x86-64_v0.40_20260204_lite.iso'; Bad = @('shredos-2025.11_28_i686_v0.40_20260204_lite.iso', 'shredos-2025.11_28_x86-64_v0.40_20260204.img') }
    'rescuezilla' = @{ Good = 'rescuezilla-2.6.2-64bit.resolute.iso'; Bad = @('rescuezilla-2.6.2-64bit.noble.iso') }
    '7zip-x64' = @{ Good = '7z2600-x64.exe'; Bad = @('7z2600-arm64.exe', '7z2600.exe') }
    'notepadpp-portable' = @{ Good = 'npp.8.9.portable.x64.zip'; Bad = @('npp.8.9.portable.arm64.zip', 'npp.8.9.portable.x64.zip.sig') }
}
foreach ($asset in $manifest.assets | Where-Object { $_.PSObject.Properties.Name -contains 'github' }) {
    if (-not $releases.ContainsKey($asset.id)) { Assert-That "$($asset.id): tiene nombres de ejemplo en esta prueba" $false; continue }
    $case = $releases[$asset.id]
    $list = @(@($case.Bad) + $case.Good | ForEach-Object { [pscustomobject]@{ name = $_ } })
    $found = Select-ReleaseAsset -Assets $list -Pattern $asset.github.assetPattern
    Assert-That "$($asset.id): elige $($case.Good)" ($null -ne $found -and $found.name -eq $case.Good)
}

$clonezilla = $manifest.assets | Where-Object { $_.id -eq 'clonezilla-live' }
Assert-That 'lo desactivado no se descarga ni con -IncludeOptional' (-not (Test-AssetWanted -Asset $clonezilla -IncludeOptional))
$optional = $manifest.assets | Where-Object { $_.id -eq '7zip-x64' }
Assert-That 'lo opcional, solo si se pide' ((Test-AssetWanted -Asset $optional -IncludeOptional) -and -not (Test-AssetWanted -Asset $optional))
foreach ($asset in $manifest.assets | Where-Object { Test-AssetWanted -Asset $_ -IncludeOptional }) {
    $names = $asset.PSObject.Properties.Name
    Assert-That "$($asset.id): tiene hash o release con digest" (($names -contains 'github') -or ($names -contains 'sha256' -and $asset.sha256 -match '^[a-f0-9]{64}$'))
}

# Los dos verificadores, con archivos inventados: tienen que decir lo mismo.
$ErrorActionPreference = 'Continue'
$shell = (Get-Process -Id $PID).Path
$temp = Join-Path ([IO.Path]::GetTempPath()) "arsenal-$PID"
New-Item -ItemType Directory -Force -Path (Join-Path $temp 'sub [1]') | Out-Null
$payload = Join-Path $temp 'sub [1]/disco [x].iso'
[IO.File]::WriteAllText($payload, 'fixture')
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $payload).Hash.ToLowerInvariant()
$cases = @(
    @{ What = 'el hash con su nombre, como lo escriben los scripts'; Text = "$hash *disco [x].iso`r`n"; Good = $true },
    @{ What = 'solo el hash, en mayusculas y con un comentario'; Text = "# SHA-256`n$($hash.ToUpperInvariant())"; Good = $true },
    @{ What = 'un archivo cambiado'; Text = ('0' * 64) + ' *disco [x].iso'; Good = $false },
    @{ What = 'un sidecar sin hash'; Text = 'vacio'; Good = $false },
    @{ What = 'un sidecar sin su archivo'; Text = "$hash *falta.iso"; Name = 'falta.iso'; Good = $false },
    @{ What = 'una carpeta sin sidecars'; Good = $false }
)
foreach ($case in $cases) {
    Get-ChildItem -LiteralPath $temp -Recurse -Filter '*.sha256' | ForEach-Object { Remove-Item -LiteralPath $_.FullName }
    $name = if ($case['Name']) { $case['Name'] } else { 'disco [x].iso' }
    if ($case['Text']) { [IO.File]::WriteAllText((Join-Path $temp "sub [1]/$name.sha256"), $case['Text']) }
    & $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root 'scripts/Verify-Arsenal.ps1') -Root $temp *> $null
    Assert-That "Windows: $($case.What)" (($LASTEXITCODE -eq 0) -eq $case.Good)
    if (Get-Command sh -ErrorAction SilentlyContinue) {
        sh (Join-Path $Root 'scripts/verify-arsenal.sh') $temp *> $null
        Assert-That "Linux: $($case.What)" (($LASTEXITCODE -eq 0) -eq $case.Good)
    }
}
Remove-Item -LiteralPath $temp -Recurse -Force

# Lo que necesita las carpetas del repo no se copia al pendrive, donde fallaria.
$export = Get-Content -Raw (Join-Path $Root 'scripts/Export-ToUsb.ps1')
foreach ($script in Get-ChildItem (Join-Path $Root 'scripts') -Filter '*.ps1' | Where-Object { $_.Name -ne 'New-RescueCaseLog.ps1' }) {
    if ((Get-Content -Raw $script.FullName) -match 'USB_RESCATE_VENTOY|00_MANIFIESTOS') { Assert-That "$($script.Name) se queda en el PC" ($export -match "'$([regex]::Escape($script.Name))'") }
}

if ($script:failed) { Write-Host "$script:failed pruebas fallan." -ForegroundColor Red; exit 1 }
Write-Host 'Todas las pruebas pasan.'
exit 0 # si no, sale con el codigo del ultimo caso, que tiene que fallar
