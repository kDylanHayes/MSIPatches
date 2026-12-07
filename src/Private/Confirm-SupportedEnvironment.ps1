function Test-IsWindowsPlatform {
    <#
    .SYNOPSIS
        Returns $true when running on Windows across both PowerShell 5.1 (Desktop) and PowerShell 7+ (Core).
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    if ($PSVersionTable.PSEdition -eq 'Desktop') {
        return $true
    }

    return ($IsWindows -eq $true)
}

function Test-IsAdministrator {
    <#
    .SYNOPSIS
        Returns $true when the current process is running with elevated Administrator privileges.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    if (-not (Test-IsWindowsPlatform)) {
        return $false
    }

    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [System.Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Confirm-SupportedEnvironment {
    <#
    .SYNOPSIS
        Validates that the current host is running on Windows with Administrator elevation.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.Management.Automation.PSCmdlet]$Cmdlet
    )

    if (-not (Test-IsWindowsPlatform)) {
        $platform = if ($PSVersionTable.ContainsKey('Platform')) { $PSVersionTable.Platform } else { 'Win32NT' }
        $exception = [System.PlatformNotSupportedException]::new(
            'MSIPatches requires Windows because it queries the native Windows Installer API (msi.dll).'
        )
        $errorRecord = [System.Management.Automation.ErrorRecord]::new(
            $exception,
            'UnsupportedPlatform',
            [System.Management.Automation.ErrorCategory]::NotImplemented,
            $platform
        )
        $Cmdlet.ThrowTerminatingError($errorRecord)
    }

    if (-not (Test-IsAdministrator)) {
        $exception = [System.UnauthorizedAccessException]::new(
            'This command requires an elevated (Administrator) PowerShell session to inspect or modify the Windows Installer cache.'
        )
        $errorRecord = [System.Management.Automation.ErrorRecord]::new(
            $exception,
            'AdministratorPrivilegesRequired',
            [System.Management.Automation.ErrorCategory]::PermissionDenied,
            $null
        )
        $Cmdlet.ThrowTerminatingError($errorRecord)
    }
}
