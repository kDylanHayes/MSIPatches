function Get-InstallerDirectory {
    <#
    .SYNOPSIS
        Resolves the Windows Installer cache directory path dynamically.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $systemRoot = $env:SystemRoot
    if ([string]::IsNullOrWhiteSpace($systemRoot)) {
        $systemRoot = [System.Environment]::GetFolderPath([System.Environment+SpecialFolder]::Windows)
    }

    $installerPath = Join-Path -Path $systemRoot -ChildPath 'Installer'

    if (-not (Test-Path -LiteralPath $installerPath -PathType Container)) {
        throw [System.IO.DirectoryNotFoundException]::new(
            "Windows Installer directory was not found at '$installerPath'."
        )
    }

    return $installerPath
}

function Get-InstallerPatchFile {
    <#
    .SYNOPSIS
        Enumerates all .msp files in the Windows Installer cache in a single pass, including hidden/system files.
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo[]])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$InstallerPath
    )

    return @(Get-ChildItem -LiteralPath $InstallerPath -Filter '*.msp' -File -Force -ErrorAction Stop)
}
