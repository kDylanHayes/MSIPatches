Set-StrictMode -Version Latest

$privateFiles = @(Get-ChildItem -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath 'Private') -Filter '*.ps1' -File -ErrorAction SilentlyContinue | Sort-Object -Property Name)
$publicFiles = @(Get-ChildItem -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath 'Public') -Filter '*.ps1' -File -ErrorAction SilentlyContinue | Sort-Object -Property Name)

foreach ($scriptFile in @($privateFiles + $publicFiles)) {
    try {
        . $scriptFile.FullName
    }
    catch {
        throw "Failed to load module script '$($scriptFile.FullName)': $($_.Exception.Message)"
    }
}

Export-ModuleMember -Function $publicFiles.BaseName
