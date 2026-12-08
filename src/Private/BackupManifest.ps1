function Get-BackupManifestPath {
    <#
    .SYNOPSIS
        Returns the full path to the JSON backup manifest inside a backup directory.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$BackupDirectory
    )

    return Join-Path -Path $BackupDirectory -ChildPath 'msipatches-manifest.json'
}

function Get-PatchFileHash {
    <#
    .SYNOPSIS
        Computes the uppercase SHA-256 hash of a file.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$LiteralPath
    )

    $hash = Get-FileHash -LiteralPath $LiteralPath -Algorithm SHA256 -ErrorAction Stop
    return $hash.Hash.ToUpperInvariant()
}

function Read-BackupManifest {
    <#
    .SYNOPSIS
        Reads and deserializes msipatches-manifest.json if present; returns $null when not found.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$BackupDirectory
    )

    $manifestPath = Get-BackupManifestPath -BackupDirectory $BackupDirectory
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        return $null
    }

    $rawContent = [System.IO.File]::ReadAllText($manifestPath, [System.Text.UTF8Encoding]::new($false))
    if ([string]::IsNullOrWhiteSpace($rawContent)) {
        return $null
    }

    try {
        return ($rawContent | ConvertFrom-Json -ErrorAction Stop)
    }
    catch {
        throw [System.IO.InvalidDataException]::new(
            "Failed to parse backup manifest at '$manifestPath': $($_.Exception.Message)",
            $_.Exception
        )
    }
}

function Write-BackupManifest {
    <#
    .SYNOPSIS
        Writes msipatches-manifest.json atomically using UTF-8 without BOM.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$BackupDirectory,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$InstallerPath,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Entries
    )

    $manifestPath = Get-BackupManifestPath -BackupDirectory $BackupDirectory
    $tempPath = "$manifestPath.tmp"

    $payload = [ordered]@{
        schemaVersion = 1
        moduleVersion = '2.1.0'
        computerName  = $env:COMPUTERNAME
        installerPath = $InstallerPath
        updatedAtUtc  = [System.DateTime]::UtcNow.ToString('o')
        entryCount    = $Entries.Count
        entries       = @($Entries)
    }

    $json = $payload | ConvertTo-Json -Depth 5
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)

    [System.IO.File]::WriteAllText($tempPath, $json, $utf8NoBom)
    Move-Item -LiteralPath $tempPath -Destination $manifestPath -Force -ErrorAction Stop
}
