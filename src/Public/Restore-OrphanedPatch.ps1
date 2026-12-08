function Restore-OrphanedPatch {
    <#
    .SYNOPSIS
        Restores previously backed up .msp and .msi files back to the Windows Installer cache.
    .DESCRIPTION
        Moves backed up .msp and .msi files from the specified backup directory back into $env:SystemRoot\Installer.

        When msipatches-manifest.json is present in the backup directory, each file's SHA-256 hash is
        verified before restoration to guard against corruption or tampering (unless -SkipHashVerification
        is specified). Existing files in the Windows Installer directory are never overwritten unless -Force
        is provided.
    .PARAMETER BackupLocation
        Directory containing the backed up .msp and/or .msi files.
    .PARAMETER FileType
        Controls which backed up file types are restored: All (.msp and .msi, default),
        Msp (.msp patches only), or Msi (.msi packages only).
    .PARAMETER FileName
        Optional filename filter(s) (supports wildcards) to restore only specific .msp or .msi file(s).
    .PARAMETER Force
        Overwrites existing files in the Windows Installer directory if a file with the same name exists.
    .PARAMETER SkipHashVerification
        Skips SHA-256 hash verification against msipatches-manifest.json before restoring.
    .PARAMETER PassThru
        Outputs a structured MSIPatches.RestoreResult object for each restored file.
    .EXAMPLE
        Restore-OrphanedPatch -BackupLocation D:\MspBackup

        Verifies SHA-256 hashes (if a manifest exists) and restores all .msp and .msi files from D:\MspBackup.
    .EXAMPLE
        Restore-OrphanedPatch -BackupLocation D:\MspBackup -FileType Msi -WhatIf

        Previews restoring only backed up .msi files without modifying the filesystem.
    .EXAMPLE
        Restore-OrphanedPatch -BackupLocation D:\MspBackup -FileName '1a2b3c.msp' -PassThru

        Restores a single specific .msp patch and outputs its restoration record.
    .OUTPUTS
        MSIPatches.RestoreResult (only when -PassThru is specified)
    .NOTES
        Requires Windows and an elevated (Administrator) PowerShell session.
        Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    [OutputType('MSIPatches.RestoreResult')]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [Alias('Path', 'LiteralPath')]
        [string]$BackupLocation,

        [ValidateSet('All', 'Msp', 'Msi')]
        [string]$FileType = 'All',

        [ValidateNotNullOrEmpty()]
        [string[]]$FileName,

        [switch]$Force,

        [switch]$SkipHashVerification,

        [switch]$PassThru
    )

    Confirm-SupportedEnvironment -Cmdlet $PSCmdlet

    $installerPath = Get-InstallerDirectory

    if (-not (Test-Path -LiteralPath $BackupLocation -PathType Container)) {
        $dirEx = [System.IO.DirectoryNotFoundException]::new(
            "Backup directory '$BackupLocation' does not exist or is inaccessible."
        )
        $errorRecord = [System.Management.Automation.ErrorRecord]::new(
            $dirEx,
            'BackupLocationNotFound',
            [System.Management.Automation.ErrorCategory]::ObjectNotFound,
            $BackupLocation
        )
        $PSCmdlet.ThrowTerminatingError($errorRecord)
    }

    $resolvedBackup = (Resolve-Path -LiteralPath $BackupLocation -ErrorAction Stop).ProviderPath
    $backupFiles = @(Get-InstallerPatchFile -InstallerPath $resolvedBackup -FileType $FileType)

    if ($PSBoundParameters.ContainsKey('FileName')) {
        $backupFiles = @(foreach ($file in $backupFiles) {
                $matched = $false
                foreach ($pattern in $FileName) {
                    if ($file.Name -like $pattern) {
                        $matched = $true
                        break
                    }
                }
                if ($matched) {
                    $file
                }
            })
    }

    if ($backupFiles.Count -eq 0) {
        Write-Warning "No matching .msp or .msi installer files were found in '$resolvedBackup'."
        return
    }

    $manifest = Read-BackupManifest -BackupDirectory $resolvedBackup
    $manifestEntries = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)

    if ($null -ne $manifest -and $null -ne $manifest.entries) {
        foreach ($entry in @($manifest.entries)) {
            if (-not [string]::IsNullOrWhiteSpace($entry.fileName)) {
                $manifestEntries[$entry.fileName] = $entry
            }
        }
    }
    elseif (-not $SkipHashVerification) {
        Write-Verbose "No msipatches-manifest.json found in '$resolvedBackup'; restoring without hash verification."
    }

    $manifestDirty = $false

    foreach ($file in $backupFiles) {
        $hasManifestEntry = $manifestEntries.ContainsKey($file.Name)
        $hashVerified = $false
        $actualHash = $null

        if ($hasManifestEntry -and (-not $SkipHashVerification)) {
            $expectedHash = [string]$manifestEntries[$file.Name].sha256
            if (-not [string]::IsNullOrWhiteSpace($expectedHash)) {
                $actualHash = Get-PatchFileHash -LiteralPath $file.FullName
                if (-not [string]::Equals($actualHash, $expectedHash, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $hashEx = [System.IO.InvalidDataException]::new(
                        "SHA-256 verification failed for '$($file.FullName)'. Expected '$expectedHash', got '$actualHash'. Refusing to restore."
                    )
                    $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                        $hashEx,
                        'BackupHashMismatch',
                        [System.Management.Automation.ErrorCategory]::InvalidData,
                        $file.FullName
                    )
                    $PSCmdlet.WriteError($errorRecord)
                    continue
                }
                $hashVerified = $true
                Write-Verbose "Verified SHA-256 for '$($file.Name)'."
            }
        }

        $targetPath = Join-Path -Path $installerPath -ChildPath $file.Name

        if ((Test-Path -LiteralPath $targetPath -PathType Leaf) -and (-not $Force)) {
            $existsEx = [System.IO.IOException]::new(
                "Target patch '$targetPath' already exists in the Windows Installer directory. Specify -Force to overwrite."
            )
            $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                $existsEx,
                'TargetPatchExists',
                [System.Management.Automation.ErrorCategory]::ResourceExists,
                $targetPath
            )
            $PSCmdlet.WriteError($errorRecord)
            continue
        }

        if ($PSCmdlet.ShouldProcess($file.FullName, "Restore installer file to '$targetPath'")) {
            try {
                $sizeBytes = $file.Length
                Move-Item -LiteralPath $file.FullName -Destination $targetPath -Force:$Force -ErrorAction Stop
                $restoredAtUtc = [System.DateTime]::UtcNow

                Write-Verbose "Restored '$($file.FullName)' -> '$targetPath' ($(Format-ByteSize -Bytes $sizeBytes))."

                if ($hasManifestEntry) {
                    [void]$manifestEntries.Remove($file.Name)
                    $manifestDirty = $true
                }

                if ($PassThru) {
                    [PSCustomObject]@{
                        PSTypeName    = 'MSIPatches.RestoreResult'
                        FileName      = $file.Name
                        SourcePath    = $file.FullName
                        TargetPath    = $targetPath
                        SizeBytes     = [long]$sizeBytes
                        Size          = Format-ByteSize -Bytes $sizeBytes
                        Sha256        = $actualHash
                        HashVerified  = $hashVerified
                        RestoredAtUtc = $restoredAtUtc
                    }
                }
            }
            catch {
                $PSCmdlet.WriteError($_)
            }
        }
    }

    if ($manifestDirty -and ($null -ne $manifest)) {
        try {
            $remainingEntries = @($manifestEntries.Values)
            Write-BackupManifest -BackupDirectory $resolvedBackup -InstallerPath $installerPath -Entries $remainingEntries
            Write-Verbose "Updated backup manifest; $($remainingEntries.Count) entry(ies) remaining."
        }
        catch {
            $PSCmdlet.WriteError($_)
        }
    }
}
