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

function Test-SupportedInstallerFile {
    <#
    .SYNOPSIS
        Returns $true when the file extension matches the requested Windows Installer file type (.msp and/or .msi).
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Extension,

        [ValidateSet('All', 'Msp', 'Msi')]
        [string]$FileType = 'All'
    )

    switch ($FileType) {
        'Msp' {
            return [string]::Equals($Extension, '.msp', [System.StringComparison]::OrdinalIgnoreCase)
        }
        'Msi' {
            return [string]::Equals($Extension, '.msi', [System.StringComparison]::OrdinalIgnoreCase)
        }
        default {
            return (
                [string]::Equals($Extension, '.msp', [System.StringComparison]::OrdinalIgnoreCase) -or
                [string]::Equals($Extension, '.msi', [System.StringComparison]::OrdinalIgnoreCase)
            )
        }
    }
}

function Get-InstallerPatchFile {
    <#
    .SYNOPSIS
        Enumerates .msp and/or .msi files in the Windows Installer cache in a single pass, including hidden/system files.
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo[]])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$InstallerPath,

        [ValidateSet('All', 'Msp', 'Msi')]
        [string]$FileType = 'All'
    )

    switch ($FileType) {
        'Msp' {
            return @(Get-ChildItem -LiteralPath $InstallerPath -Filter '*.msp' -File -Force -ErrorAction Stop)
        }
        'Msi' {
            return @(Get-ChildItem -LiteralPath $InstallerPath -Filter '*.msi' -File -Force -ErrorAction Stop)
        }
        default {
            return @(
                Get-ChildItem -LiteralPath $InstallerPath -File -Force -ErrorAction Stop |
                    Where-Object { Test-SupportedInstallerFile -Extension $_.Extension -FileType 'All' }
            )
        }
    }
}
