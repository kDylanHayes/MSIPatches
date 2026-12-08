function Get-MsiPatch {
    <#
    .SYNOPSIS
        Audits the Windows Installer cache and summarizes installed versus orphaned .msp and .msi files.
    .DESCRIPTION
        Scans the Windows Installer directory ($env:SystemRoot\Installer) in a single pass and compares
        cached .msp patch files and .msi product packages against Windows Installer registrations via the
        native msi.dll API (MsiEnumPatchesExW / MsiGetPatchInfoExW and MsiEnumProductsExW / MsiGetProductInfoExW)
        across all install contexts and users.

        By default, both .msp patches and .msi packages (covering applications such as Google Chrome,
        Microsoft Edge, Adobe Acrobat, Microsoft Office, and SQL Server) are audited. All registered patch
        states (Applied, Superseded, and Obsolete) plus Windows Installer UserData registry references are
        treated as registered to maximize safety. Pass -IncludeSuperseded to classify superseded and obsolete
        MSP patches as reclaimable/orphaned, or pass -FileType to scope the audit to Msp or Msi files only.
    .PARAMETER FileType
        Controls which Windows Installer cache file types are audited: All (.msp and .msi, default),
        Msp (.msp patches only), or Msi (.msi packages only).
    .PARAMETER IncludeSuperseded
        When specified, only actively Applied .msp patches are treated as installed; Superseded and Obsolete
        MSP patches are included in the orphaned count and size. Active .msi packages are always preserved.
    .EXAMPLE
        Get-MsiPatch

        Displays a summary of total, installed, and orphaned .msp and .msi files and their sizes.
    .EXAMPLE
        Get-MsiPatch -FileType Msi

        Audits only cached .msi product packages in %SystemRoot%\Installer.
    .EXAMPLE
        Get-MsiPatch -Verbose

        Displays the summary while logging the classification of each .msp and .msi file.
    .EXAMPLE
        Get-MsiPatch | Format-Table

        Displays the summary in a compact table view.
    .EXAMPLE
        Get-MsiPatch -IncludeSuperseded | ConvertTo-Json

        Exports machine-readable summary metrics (including exact byte counts and .msp/.msi breakdowns) as JSON.
    .OUTPUTS
        MSIPatches.Summary
    .NOTES
        Requires Windows and an elevated (Administrator) PowerShell session.
        Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).
    #>
    [CmdletBinding()]
    [OutputType('MSIPatches.Summary')]
    param(
        [ValidateSet('All', 'Msp', 'Msi')]
        [string]$FileType = 'All',

        [switch]$IncludeSuperseded
    )

    Confirm-SupportedEnvironment -Cmdlet $PSCmdlet

    $installerPath = Get-InstallerDirectory
    $allFiles = @(Get-InstallerPatchFile -InstallerPath $installerPath -FileType $FileType)
    $registeredSet = Get-RegisteredMsiPatchSet -FileType $FileType -IncludeSuperseded:$IncludeSuperseded

    [long]$totalBytes = 0
    [long]$installedBytes = 0
    [long]$orphanedBytes = 0
    [int]$installedCount = 0
    [int]$orphanedCount = 0

    [int]$totalMspCount = 0
    [long]$totalMspBytes = 0
    [int]$installedMspCount = 0
    [long]$installedMspBytes = 0
    [int]$orphanedMspCount = 0
    [long]$orphanedMspBytes = 0

    [int]$totalMsiCount = 0
    [long]$totalMsiBytes = 0
    [int]$installedMsiCount = 0
    [long]$installedMsiBytes = 0
    [int]$orphanedMsiCount = 0
    [long]$orphanedMsiBytes = 0

    $totalCount = $allFiles.Count
    $processed = 0
    $progressSupported = ($ProgressPreference -ne 'SilentlyContinue')

    try {
        foreach ($file in $allFiles) {
            $processed++
            $isMsi = [string]::Equals($file.Extension, '.msi', [System.StringComparison]::OrdinalIgnoreCase)
            $totalBytes += $file.Length

            if ($isMsi) {
                $totalMsiCount++
                $totalMsiBytes += $file.Length
            }
            else {
                $totalMspCount++
                $totalMspBytes += $file.Length
            }

            if ($registeredSet.Contains($file.Name)) {
                Write-Verbose "Installed/Registered: $($file.Name) ($(Format-ByteSize -Bytes $file.Length))"
                $installedCount++
                $installedBytes += $file.Length
                if ($isMsi) {
                    $installedMsiCount++
                    $installedMsiBytes += $file.Length
                }
                else {
                    $installedMspCount++
                    $installedMspBytes += $file.Length
                }
            }
            else {
                Write-Verbose "Orphaned: $($file.Name) ($(Format-ByteSize -Bytes $file.Length))"
                $orphanedCount++
                $orphanedBytes += $file.Length
                if ($isMsi) {
                    $orphanedMsiCount++
                    $orphanedMsiBytes += $file.Length
                }
                else {
                    $orphanedMspCount++
                    $orphanedMspBytes += $file.Length
                }
            }

            if ($progressSupported -and $totalCount -gt 0 -and (($processed % 50) -eq 0 -or $processed -eq $totalCount)) {
                $percent = [int](($processed / $totalCount) * 100)
                try {
                    Write-Progress -Activity 'Scanning Windows Installer cache' -Status "$processed of $totalCount files checked" -PercentComplete $percent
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
                Write-Progress -Activity 'Scanning Windows Installer cache' -Completed
            }
            catch [System.Management.Automation.Host.HostException] {
                Write-Verbose 'Skipped clearing progress bar in non-interactive console host.'
            }
        }
    }

    [PSCustomObject]@{
        PSTypeName              = 'MSIPatches.Summary'
        InstallerPath           = $installerPath
        FileType                = $FileType
        TotalPatchCount         = $totalCount
        TotalPatchSizeBytes     = $totalBytes
        TotalPatchSize          = Format-ByteSize -Bytes $totalBytes
        InstalledPatchCount     = $installedCount
        InstalledPatchSizeBytes = $installedBytes
        InstalledPatchSize      = Format-ByteSize -Bytes $installedBytes
        OrphanedPatchCount      = $orphanedCount
        OrphanedPatchSizeBytes  = $orphanedBytes
        OrphanedPatchSize       = Format-ByteSize -Bytes $orphanedBytes
        TotalMspCount           = $totalMspCount
        TotalMspSizeBytes       = $totalMspBytes
        TotalMspSize            = Format-ByteSize -Bytes $totalMspBytes
        InstalledMspCount       = $installedMspCount
        InstalledMspSizeBytes   = $installedMspBytes
        InstalledMspSize        = Format-ByteSize -Bytes $installedMspBytes
        OrphanedMspCount        = $orphanedMspCount
        OrphanedMspSizeBytes    = $orphanedMspBytes
        OrphanedMspSize         = Format-ByteSize -Bytes $orphanedMspBytes
        TotalMsiCount           = $totalMsiCount
        TotalMsiSizeBytes       = $totalMsiBytes
        TotalMsiSize            = Format-ByteSize -Bytes $totalMsiBytes
        InstalledMsiCount       = $installedMsiCount
        InstalledMsiSizeBytes   = $installedMsiBytes
        InstalledMsiSize        = Format-ByteSize -Bytes $installedMsiBytes
        OrphanedMsiCount        = $orphanedMsiCount
        OrphanedMsiSizeBytes    = $orphanedMsiBytes
        OrphanedMsiSize         = Format-ByteSize -Bytes $orphanedMsiBytes
        IncludeSuperseded       = $IncludeSuperseded.IsPresent
        ScannedAtUtc            = [System.DateTime]::UtcNow
    }
}
