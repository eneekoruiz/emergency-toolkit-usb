<#
.SYNOPSIS
    Que archivos del manifiesto se descargan y cual de los de una release de GitHub toca.
#>

# x86 de 32 bits se descarta, pero 'x86-64' y 'x86_64' son la arquitectura buena (asi se llaman las ISO de ShredOS).
$script:ExcludedAssetNames = 'arm64|_x86(?![-_]64)|\.sig$|\.DIGEST$'

function Select-ReleaseAsset {
    param([object[]]$Assets, [string]$Pattern)
    $Assets | Where-Object { $_.name -like $Pattern -and $_.name -notmatch $script:ExcludedAssetNames } | Select-Object -First 1
}

function Test-AssetWanted {
    # enabled=false no se descarga nunca (por ejemplo, porque no hay hash oficial); optional=true, solo si se pide.
    param([pscustomobject]$Asset, [switch]$IncludeOptional)
    $names = $Asset.PSObject.Properties.Name
    if ($names -contains 'enabled' -and $Asset.enabled -eq $false) { return $false }
    if ($names -contains 'optional' -and [bool]$Asset.optional) { return [bool]$IncludeOptional }
    return $true
}
