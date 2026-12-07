function Get-OrphanedPatch {
    <#
    .SYNOPSIS
        Lists orphaned .msp patch files in the Windows Installer cache.
    .DESCRIPTION
        Scans the Windows Installer directory ($env:SystemRoot\Installer) and emits [System.IO.FileInfo]
        objects for .msp files that are not registered with Windows Installer.

        Output objects can be piped directly to Move-OrphanedPatch for safe backup with SHA-256 manifest
        tracking, or to standard cmdlets such as Remove-Item or Measure-Object.
    .PARAMETER IncludeSuperseded
        When specified, only actively Applied patches are treated as registered; Superseded and Obsolete
        patches are also emitted as orphaned.
    .EXAMPLE
        Get-OrphanedPatch

        Lists all orphaned .msp files in the Windows Installer directory.
    .EXAMPLE
        Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -WhatIf

        Previews moving all orphaned .msp files to D:\MspBackup without modifying any files.
    .EXAMPLE
        Get-OrphanedPatch | Measure-Object -Property Length -Sum

        Calculates the exact total byte size of all orphaned patches.
    .EXAMPLE
        Get-OrphanedPatch | Remove-Item -WhatIf

        Previews permanently deleting all orphaned .msp files. Moving to a backup folder first is recommended.
    .OUTPUTS
        System.IO.FileInfo
    .NOTES
        Requires Windows and an elevated (Administrator) PowerShell session.
        Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param(
        [switch]$IncludeSuperseded
    )

    Confirm-SupportedEnvironment -Cmdlet $PSCmdlet

    $installerPath = Get-InstallerDirectory
    $allFiles = @(Get-InstallerPatchFile -InstallerPath $installerPath)
    $registeredSet = Get-RegisteredMsiPatchSet -IncludeSuperseded:$IncludeSuperseded

    foreach ($file in $allFiles) {
        if (-not $registeredSet.Contains($file.Name)) {
            Write-Verbose "Orphaned patch found: $($file.FullName)"
            Write-Output $file
        }
    }
}
