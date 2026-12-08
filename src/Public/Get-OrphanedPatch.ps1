function Get-OrphanedPatch {
    <#
    .SYNOPSIS
        Lists orphaned .msp and .msi files in the Windows Installer cache.
    .DESCRIPTION
        Scans the Windows Installer directory ($env:SystemRoot\Installer) and emits [System.IO.FileInfo]
        objects for .msp patch files and .msi product packages that are not registered with Windows Installer.

        Output objects can be piped directly to Move-OrphanedPatch for safe backup with SHA-256 manifest
        tracking, or to standard cmdlets such as Remove-Item or Measure-Object.
    .PARAMETER FileType
        Controls which Windows Installer cache file types are returned: All (.msp and .msi, default),
        Msp (.msp patches only), or Msi (.msi packages only).
    .PARAMETER IncludeSuperseded
        When specified, only actively Applied .msp patches are treated as registered; Superseded and Obsolete
        MSP patches are also emitted as orphaned. Active .msi packages are always preserved.
    .EXAMPLE
        Get-OrphanedPatch

        Lists all orphaned .msp and .msi files in the Windows Installer directory.
    .EXAMPLE
        Get-OrphanedPatch -FileType Msi

        Lists only orphaned .msi product packages in the Windows Installer directory.
    .EXAMPLE
        Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -WhatIf

        Previews moving all orphaned .msp and .msi files to D:\MspBackup without modifying any files.
    .EXAMPLE
        Get-OrphanedPatch | Measure-Object -Property Length -Sum

        Calculates the exact total byte size of all orphaned installer cache files.
    .EXAMPLE
        Get-OrphanedPatch | Remove-Item -WhatIf

        Previews permanently deleting all orphaned files. Moving to a backup folder first is recommended.
    .OUTPUTS
        System.IO.FileInfo
    .NOTES
        Requires Windows and an elevated (Administrator) PowerShell session.
        Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param(
        [ValidateSet('All', 'Msp', 'Msi')]
        [string]$FileType = 'All',

        [switch]$IncludeSuperseded
    )

    Confirm-SupportedEnvironment -Cmdlet $PSCmdlet

    $installerPath = Get-InstallerDirectory
    $allFiles = @(Get-InstallerPatchFile -InstallerPath $installerPath -FileType $FileType)
    $registeredSet = Get-RegisteredMsiPatchSet -FileType $FileType -IncludeSuperseded:$IncludeSuperseded

    foreach ($file in $allFiles) {
        if (-not $registeredSet.Contains($file.Name)) {
            Write-Verbose "Orphaned installer file found: $($file.FullName)"
            Write-Output $file
        }
    }
}
