function Format-ByteSize {
    <#
    .SYNOPSIS
        Formats a byte count into a human-readable string using binary units (B, KB, MB, GB, TB).
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [long]$Bytes
    )

    if ($Bytes -lt 0) {
        return '-{0}' -f (Format-ByteSize -Bytes ([System.Math]::Abs($Bytes)))
    }

    $culture = [System.Globalization.CultureInfo]::InvariantCulture

    if ($Bytes -ge 1TB) {
        return [string]::Format($culture, '{0:N2} TB', $Bytes / 1TB)
    }
    if ($Bytes -ge 1GB) {
        return [string]::Format($culture, '{0:N2} GB', $Bytes / 1GB)
    }
    if ($Bytes -ge 1MB) {
        return [string]::Format($culture, '{0:N2} MB', $Bytes / 1MB)
    }
    if ($Bytes -ge 1KB) {
        return [string]::Format($culture, '{0:N2} KB', $Bytes / 1KB)
    }

    return [string]::Format($culture, '{0} B', $Bytes)
}
