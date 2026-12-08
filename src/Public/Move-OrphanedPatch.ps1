function Move-OrphanedPatch {
    <#
    .SYNOPSIS
        Safely moves orphaned .msp and .msi installer cache files to a backup directory with SHA-256 manifest tracking.
    .DESCRIPTION
        Accepts [System.IO.FileInfo] objects (typically from Get-OrphanedPatch) via the pipeline and moves
        each .msp or .msi file to the specified backup directory.

        Unlike interactive scripts, Move-OrphanedPatch is fully automation-safe: it honors -WhatIf and
        -Confirm via ShouldProcess, avoids overwriting existing backup files unless -Force is specified,
        and maintains a JSON manifest (msipatches-manifest.json) with SHA-256 hashes so Restore-OrphanedPatch
        can verify file integrity before restoring.
    .PARAMETER Item
        The .msp or .msi file to move. Accepts pipeline input by value or property name (FullName, Path, LiteralPath).
    .PARAMETER Destination
        Backup directory path where orphaned .msp and .msi files will be moved. Created automatically if missing.
    .PARAMETER Force
        Allows overwriting existing files in the destination directory and moving unsupported file extensions if explicitly passed.
    .PARAMETER SkipManifest
        Skips computing SHA-256 hashes and writing msipatches-manifest.json in the destination directory.
    .PARAMETER PassThru
        Outputs a structured MSIPatches.MoveResult object for each moved file.
    .EXAMPLE
        Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup

        Moves all orphaned .msp and .msi files to D:\MspBackup and writes a SHA-256 backup manifest.
    .EXAMPLE
        Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -WhatIf

        Previews which files would be moved without modifying the filesystem.
    .EXAMPLE
        Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -Force -PassThru

        Moves all orphaned patches, overwrites any existing backups with matching names, and outputs move records.
    .OUTPUTS
        MSIPatches.MoveResult (only when -PassThru is specified)
    .NOTES
        Requires Windows and an elevated (Administrator) PowerShell session.
        Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    [OutputType('MSIPatches.MoveResult')]
    param(
        [Parameter(Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('FullName', 'Path', 'LiteralPath')]
        [System.IO.FileInfo]$Item,

        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]$Destination,

        [switch]$Force,

        [switch]$SkipManifest,

        [switch]$PassThru
    )

    begin {
        Confirm-SupportedEnvironment -Cmdlet $PSCmdlet

        $installerPath = Get-InstallerDirectory
        $destinationExists = Test-Path -LiteralPath $Destination -PathType Container

        if (-not $destinationExists) {
            if ($PSCmdlet.ShouldProcess($Destination, 'Create backup directory')) {
                try {
                    New-Item -Path $Destination -ItemType Directory -Force -ErrorAction Stop | Out-Null
                    $destinationExists = $true
                    Write-Verbose "Created backup directory '$Destination'."
                }
                catch {
                    $PSCmdlet.ThrowTerminatingError($_)
                }
            }
        }

        $resolvedDestination = if ($destinationExists) {
            (Resolve-Path -LiteralPath $Destination -ErrorAction Stop).ProviderPath
        }
        else {
            $Destination
        }

        $manifestEntries = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $manifestDirty = $false

        if ($destinationExists -and (-not $SkipManifest)) {
            $existingManifest = Read-BackupManifest -BackupDirectory $resolvedDestination
            if ($null -ne $existingManifest -and $null -ne $existingManifest.entries) {
                foreach ($entry in @($existingManifest.entries)) {
                    if (-not [string]::IsNullOrWhiteSpace($entry.fileName)) {
                        $manifestEntries[$entry.fileName] = $entry
                    }
                }
            }
        }
    }

    process {
        $sourcePath = $Item.FullName

        if (-not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) {
            $notFoundEx = [System.IO.FileNotFoundException]::new("Patch file not found: '$sourcePath'.", $sourcePath)
            $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                $notFoundEx,
                'SourcePatchNotFound',
                [System.Management.Automation.ErrorCategory]::ObjectNotFound,
                $sourcePath
            )
            $PSCmdlet.WriteError($errorRecord)
            return
        }

        if ((-not $Force) -and (-not (Test-SupportedInstallerFile -Extension $Item.Extension -FileType 'All'))) {
            $invalidExtEx = [System.ArgumentException]::new(
                "Refusing to move unsupported file '$sourcePath' (expected .msp or .msi). Specify -Force to override.",
                'Item'
            )
            $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                $invalidExtEx,
                'UnexpectedFileExtension',
                [System.Management.Automation.ErrorCategory]::InvalidArgument,
                $sourcePath
            )
            $PSCmdlet.WriteError($errorRecord)
            return
        }

        $targetPath = Join-Path -Path $resolvedDestination -ChildPath $Item.Name

        if ($destinationExists -and (Test-Path -LiteralPath $targetPath -PathType Leaf) -and (-not $Force)) {
            $existsEx = [System.IO.IOException]::new(
                "Destination file '$targetPath' already exists. Specify -Force to overwrite."
            )
            $errorRecord = [System.Management.Automation.ErrorRecord]::new(
                $existsEx,
                'DestinationFileExists',
                [System.Management.Automation.ErrorCategory]::ResourceExists,
                $targetPath
            )
            $PSCmdlet.WriteError($errorRecord)
            return
        }

        if ($PSCmdlet.ShouldProcess($sourcePath, "Move orphaned installer file to '$targetPath'")) {
            try {
                $sizeBytes = (Get-Item -LiteralPath $sourcePath -Force -ErrorAction Stop).Length
                $sha256 = $null

                if (-not $SkipManifest) {
                    $sha256 = Get-PatchFileHash -LiteralPath $sourcePath
                }

                Move-Item -LiteralPath $sourcePath -Destination $targetPath -Force:$Force -ErrorAction Stop
                $movedAtUtc = [System.DateTime]::UtcNow

                Write-Verbose "Moved '$sourcePath' -> '$targetPath' ($(Format-ByteSize -Bytes $sizeBytes))."

                if (-not $SkipManifest) {
                    $manifestEntries[$Item.Name] = [ordered]@{
                        fileName     = $Item.Name
                        originalPath = $sourcePath
                        backupPath   = $targetPath
                        sizeBytes    = [long]$sizeBytes
                        sha256       = $sha256
                        movedAtUtc   = $movedAtUtc.ToString('o')
                    }
                    $manifestDirty = $true
                }

                if ($PassThru) {
                    [PSCustomObject]@{
                        PSTypeName      = 'MSIPatches.MoveResult'
                        FileName        = $Item.Name
                        SourcePath      = $sourcePath
                        DestinationPath = $targetPath
                        SizeBytes       = [long]$sizeBytes
                        Size            = Format-ByteSize -Bytes $sizeBytes
                        Sha256          = $sha256
                        MovedAtUtc      = $movedAtUtc
                    }
                }
            }
            catch {
                $PSCmdlet.WriteError($_)
            }
        }
    }

    end {
        if ($manifestDirty -and (-not $SkipManifest) -and $destinationExists) {
            try {
                $orderedEntries = @($manifestEntries.Values)
                Write-BackupManifest -BackupDirectory $resolvedDestination -InstallerPath $installerPath -Entries $orderedEntries
                Write-Verbose "Updated backup manifest with $($orderedEntries.Count) entry(ies)."
            }
            catch {
                $PSCmdlet.WriteError($_)
            }
        }
    }
}
