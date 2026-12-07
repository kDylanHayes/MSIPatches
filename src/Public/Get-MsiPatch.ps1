function Get-MsiPatch {
    <#
    .SYNOPSIS
        Audits the Windows Installer cache and summarizes installed versus orphaned .msp patch files.
    .DESCRIPTION
        Scans the Windows Installer directory ($env:SystemRoot\Installer) in a single pass and compares
        each .msp file against patches registered with Windows Installer via the native msi.dll API
        (MsiEnumPatchesExW / MsiGetPatchInfoExW) across all install contexts and users.

        By default, all registered patch states (Applied, Superseded, and Obsolete) plus Windows Installer
        UserData registry references are treated as registered to maximize safety. Pass -IncludeSuperseded
        to classify superseded and obsolete patches as reclaimable/orphaned.
    .PARAMETER IncludeSuperseded
        When specified, only actively Applied patches are treated as installed; Superseded and Obsolete
        patches are included in the orphaned count and size.
    .EXAMPLE
        Get-MsiPatch

        Displays a summary of total, installed, and orphaned .msp patches and their sizes.
    .EXAMPLE
        Get-MsiPatch -Verbose

        Displays the patch summary while logging the classification of each .msp file.
    .EXAMPLE
        Get-MsiPatch | Format-Table

        Displays the patch summary in a compact table view.
    .EXAMPLE
        Get-MsiPatch -IncludeSuperseded | ConvertTo-Json

        Exports machine-readable summary metrics (including exact byte counts) as JSON.
    .OUTPUTS
        MSIPatches.Summary
    .NOTES
        Requires Windows and an elevated (Administrator) PowerShell session.
        Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).
    #>
    [CmdletBinding()]
    [OutputType('MSIPatches.Summary')]
    param(
        [switch]$IncludeSuperseded
    )

    Confirm-SupportedEnvironment -Cmdlet $PSCmdlet

    $installerPath = Get-InstallerDirectory
    $allFiles = @(Get-InstallerPatchFile -InstallerPath $installerPath)
    $registeredSet = Get-RegisteredMsiPatchSet -IncludeSuperseded:$IncludeSuperseded

    [long]$totalBytes = 0
    [long]$installedBytes = 0
    [long]$orphanedBytes = 0
    [int]$installedCount = 0
    [int]$orphanedCount = 0

    $totalCount = $allFiles.Count
    $processed = 0
    $progressSupported = ($ProgressPreference -ne 'SilentlyContinue')

    try {
        foreach ($file in $allFiles) {
            $processed++
            $totalBytes += $file.Length

            if ($registeredSet.Contains($file.Name)) {
                Write-Verbose "Installed/Registered: $($file.Name) ($(Format-ByteSize -Bytes $file.Length))"
                $installedCount++
                $installedBytes += $file.Length
            }
            else {
                Write-Verbose "Orphaned: $($file.Name) ($(Format-ByteSize -Bytes $file.Length))"
                $orphanedCount++
                $orphanedBytes += $file.Length
            }

            if ($progressSupported -and $totalCount -gt 0 -and (($processed % 50) -eq 0 -or $processed -eq $totalCount)) {
                $percent = [int](($processed / $totalCount) * 100)
                try {
                    Write-Progress -Activity 'Scanning Windows Installer patches' -Status "$processed of $totalCount files checked" -PercentComplete $percent
                }
                catch [System.Management.Automation.Host.HostException] {
                    $progressSupported = $false
                }
            }
        }
    }
    finally {
        if ($progressSupported -and $totalCount -gt 0) {
            try {
                Write-Progress -Activity 'Scanning Windows Installer patches' -Completed
            }
            catch [System.Management.Automation.Host.HostException] {
                Write-Verbose 'Skipped clearing progress bar in non-interactive console host.'
            }
        }
    }

    [PSCustomObject]@{
        PSTypeName              = 'MSIPatches.Summary'
        InstallerPath           = $installerPath
        TotalPatchCount         = $totalCount
        TotalPatchSizeBytes     = $totalBytes
        TotalPatchSize          = Format-ByteSize -Bytes $totalBytes
        InstalledPatchCount     = $installedCount
        InstalledPatchSizeBytes = $installedBytes
        InstalledPatchSize      = Format-ByteSize -Bytes $installedBytes
        OrphanedPatchCount      = $orphanedCount
        OrphanedPatchSizeBytes  = $orphanedBytes
        OrphanedPatchSize       = Format-ByteSize -Bytes $orphanedBytes
        IncludeSuperseded       = $IncludeSuperseded.IsPresent
        ScannedAtUtc            = [System.DateTime]::UtcNow
    }
}
