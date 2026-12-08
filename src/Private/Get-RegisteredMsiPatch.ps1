$script:MsiInteropSource = @'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

namespace MSIPatches.Native
{
    public static class MsiInterop
    {
        private const uint ERROR_SUCCESS = 0;
        private const uint ERROR_MORE_DATA = 234;
        private const uint ERROR_NO_MORE_ITEMS = 259;
        private const uint ERROR_UNKNOWN_PRODUCT = 1605;
        private const uint ERROR_UNKNOWN_PROPERTY = 1608;
        private const uint ERROR_UNKNOWN_PATCH = 1647;

        public const uint MSIINSTALLCONTEXT_USERMANAGED = 1;
        public const uint MSIINSTALLCONTEXT_USERUNMANAGED = 2;
        public const uint MSIINSTALLCONTEXT_MACHINE = 4;
        public const uint MSIINSTALLCONTEXT_ALL = MSIINSTALLCONTEXT_USERMANAGED | MSIINSTALLCONTEXT_USERUNMANAGED | MSIINSTALLCONTEXT_MACHINE;

        public const uint MSIPATCHSTATE_APPLIED = 1;
        public const uint MSIPATCHSTATE_SUPERSEDED = 2;
        public const uint MSIPATCHSTATE_OBSOLETE = 4;
        public const uint MSIPATCHSTATE_ALL = MSIPATCHSTATE_APPLIED | MSIPATCHSTATE_SUPERSEDED | MSIPATCHSTATE_OBSOLETE;

        private const string EveryoneSid = "s-1-1-0";
        private const string InstallPropertyLocalPackage = "LocalPackage";

        [DllImport("msi.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        private static extern uint MsiEnumPatchesExW(
            string szProductCode,
            string szUserSid,
            uint dwContext,
            uint dwFilter,
            uint dwIndex,
            StringBuilder szPatchCode,
            StringBuilder szTargetProductCode,
            out uint pdwTargetProductContext,
            StringBuilder szTargetUserSid,
            ref uint pcchTargetUserSid);

        [DllImport("msi.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        private static extern uint MsiGetPatchInfoExW(
            string szPatchCode,
            string szProductCode,
            string szUserSid,
            uint dwContext,
            string szProperty,
            StringBuilder lpValue,
            ref uint pcchValue);

        [DllImport("msi.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        private static extern uint MsiEnumProductsExW(
            string szProductCode,
            string szUserSid,
            uint dwContext,
            uint dwIndex,
            StringBuilder szInstalledProductCode,
            out uint pdwInstalledContext,
            StringBuilder szSid,
            ref uint pcchSid);

        [DllImport("msi.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        private static extern uint MsiGetProductInfoExW(
            string szProductCode,
            string szUserSid,
            uint dwContext,
            string szProperty,
            StringBuilder szValue,
            ref uint pcchValue);

        public static string[] GetRegisteredPatchLocalPackages(bool appliedOnly)
        {
            return GetRegisteredPatchLocalPackages(appliedOnly, EveryoneSid, MSIINSTALLCONTEXT_ALL);
        }

        public static string[] GetRegisteredPatchLocalPackages(bool appliedOnly, string userSid, uint installContext)
        {
            string normalizedUserSid = string.IsNullOrEmpty(userSid) ? null : userSid;
            uint filter = appliedOnly ? MSIPATCHSTATE_APPLIED : MSIPATCHSTATE_ALL;
            var results = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            var patchCode = new StringBuilder(39);
            var productCode = new StringBuilder(39);
            uint sidCapacity = 128;
            var targetUserSid = new StringBuilder((int)sidCapacity);

            uint index = 0;
            while (true)
            {
                patchCode.Clear();
                productCode.Clear();
                targetUserSid.Clear();

                uint targetContext = 0;
                uint cchSid = (uint)targetUserSid.Capacity;

                uint status = MsiEnumPatchesExW(
                    null,
                    normalizedUserSid,
                    installContext,
                    filter,
                    index,
                    patchCode,
                    productCode,
                    out targetContext,
                    targetUserSid,
                    ref cchSid);

                if (status == ERROR_MORE_DATA)
                {
                    targetUserSid = new StringBuilder((int)cchSid + 1);
                    cchSid = (uint)targetUserSid.Capacity;
                    patchCode.Clear();
                    productCode.Clear();

                    status = MsiEnumPatchesExW(
                        null,
                        normalizedUserSid,
                        installContext,
                        filter,
                        index,
                        patchCode,
                        productCode,
                        out targetContext,
                        targetUserSid,
                        ref cchSid);
                }

                if (status == ERROR_NO_MORE_ITEMS)
                {
                    break;
                }

                if (status != ERROR_SUCCESS)
                {
                    throw new Win32Exception((int)status, "MsiEnumPatchesExW failed with Win32 error code " + status + ".");
                }

                string sidForQuery = (targetContext == MSIINSTALLCONTEXT_MACHINE || targetUserSid.Length == 0)
                    ? null
                    : targetUserSid.ToString();

                string localPackage = GetPatchLocalPackage(
                    patchCode.ToString(),
                    productCode.ToString(),
                    sidForQuery,
                    targetContext);

                if (!string.IsNullOrEmpty(localPackage))
                {
                    results.Add(localPackage);
                }

                index++;
            }

            var array = new string[results.Count];
            results.CopyTo(array);
            return array;
        }

        private static string GetPatchLocalPackage(string patchCode, string productCode, string userSid, uint context)
        {
            uint capacity = 512;
            var buffer = new StringBuilder((int)capacity);
            uint cch = capacity;

            uint status = MsiGetPatchInfoExW(
                patchCode,
                productCode,
                userSid,
                context,
                InstallPropertyLocalPackage,
                buffer,
                ref cch);

            if (status == ERROR_MORE_DATA)
            {
                buffer = new StringBuilder((int)cch + 1);
                cch = (uint)buffer.Capacity;

                status = MsiGetPatchInfoExW(
                    patchCode,
                    productCode,
                    userSid,
                    context,
                    InstallPropertyLocalPackage,
                    buffer,
                    ref cch);
            }

            if (status == ERROR_SUCCESS)
            {
                return buffer.ToString();
            }

            if (status == ERROR_UNKNOWN_PROPERTY || status == ERROR_UNKNOWN_PATCH)
            {
                return null;
            }

            return null;
        }

        public static string[] GetRegisteredProductLocalPackages()
        {
            return GetRegisteredProductLocalPackages(EveryoneSid, MSIINSTALLCONTEXT_ALL);
        }

        public static string[] GetRegisteredProductLocalPackages(string userSid, uint installContext)
        {
            string normalizedUserSid = string.IsNullOrEmpty(userSid) ? null : userSid;
            var results = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            var productCode = new StringBuilder(39);
            uint sidCapacity = 128;
            var targetUserSid = new StringBuilder((int)sidCapacity);

            uint index = 0;
            while (true)
            {
                productCode.Clear();
                targetUserSid.Clear();

                uint targetContext = 0;
                uint cchSid = (uint)targetUserSid.Capacity;

                uint status = MsiEnumProductsExW(
                    null,
                    normalizedUserSid,
                    installContext,
                    index,
                    productCode,
                    out targetContext,
                    targetUserSid,
                    ref cchSid);

                if (status == ERROR_MORE_DATA)
                {
                    targetUserSid = new StringBuilder((int)cchSid + 1);
                    cchSid = (uint)targetUserSid.Capacity;
                    productCode.Clear();

                    status = MsiEnumProductsExW(
                        null,
                        normalizedUserSid,
                        installContext,
                        index,
                        productCode,
                        out targetContext,
                        targetUserSid,
                        ref cchSid);
                }

                if (status == ERROR_NO_MORE_ITEMS)
                {
                    break;
                }

                if (status != ERROR_SUCCESS)
                {
                    throw new Win32Exception((int)status, "MsiEnumProductsExW failed with Win32 error code " + status + ".");
                }

                string sidForQuery = (targetContext == MSIINSTALLCONTEXT_MACHINE || targetUserSid.Length == 0)
                    ? null
                    : targetUserSid.ToString();

                string localPackage = GetProductLocalPackage(
                    productCode.ToString(),
                    sidForQuery,
                    targetContext);

                if (!string.IsNullOrEmpty(localPackage))
                {
                    results.Add(localPackage);
                }

                index++;
            }

            var array = new string[results.Count];
            results.CopyTo(array);
            return array;
        }

        private static string GetProductLocalPackage(string productCode, string userSid, uint context)
        {
            uint capacity = 512;
            var buffer = new StringBuilder((int)capacity);
            uint cch = capacity;

            uint status = MsiGetProductInfoExW(
                productCode,
                userSid,
                context,
                InstallPropertyLocalPackage,
                buffer,
                ref cch);

            if (status == ERROR_MORE_DATA)
            {
                buffer = new StringBuilder((int)cch + 1);
                cch = (uint)buffer.Capacity;

                status = MsiGetProductInfoExW(
                    productCode,
                    userSid,
                    context,
                    InstallPropertyLocalPackage,
                    buffer,
                    ref cch);
            }

            if (status == ERROR_SUCCESS)
            {
                return buffer.ToString();
            }

            if (status == ERROR_UNKNOWN_PROPERTY || status == ERROR_UNKNOWN_PRODUCT)
            {
                return null;
            }

            return null;
        }
    }
}
'@

function Initialize-MsiInterop {
    <#
    .SYNOPSIS
        Compiles and loads the native msi.dll P/Invoke interop type once per PowerShell session.
    #>
    [CmdletBinding()]
    param()

    if (-not ('MSIPatches.Native.MsiInterop' -as [type])) {
        Add-Type -TypeDefinition $script:MsiInteropSource -Language CSharp -ErrorAction Stop
    }
}

function Get-NativeRegisteredPatchPath {
    <#
    .SYNOPSIS
        Queries native msi.dll (MsiEnumPatchesExW / MsiGetPatchInfoExW) for registered patch LocalPackage paths.
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [switch]$AppliedOnly
    )

    Initialize-MsiInterop
    return [MSIPatches.Native.MsiInterop]::GetRegisteredPatchLocalPackages($AppliedOnly.IsPresent)
}

function Get-RegistryRegisteredPatchPath {
    <#
    .SYNOPSIS
        Cross-checks Windows Installer UserData patch registry keys for LocalPackage paths as an extra safety net.
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param()

    $registryPaths = [System.Collections.Generic.List[string]]::new()
    $userDataRoot = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\UserData'

    if (-not (Test-Path -LiteralPath $userDataRoot)) {
        return @()
    }

    $patchKeys = Get-ChildItem -Path "$userDataRoot\*\Patches\*" -ErrorAction SilentlyContinue
    foreach ($key in $patchKeys) {
        try {
            $localPackage = $key.GetValue('LocalPackage')
            if (-not [string]::IsNullOrWhiteSpace($localPackage)) {
                $registryPaths.Add([string]$localPackage)
            }
        }
        catch {
            Write-Verbose "Skipping unreadable patch registry key '$($key.Name)': $($_.Exception.Message)"
        }
    }

    return $registryPaths.ToArray()
}

function Get-NativeRegisteredProductPath {
    <#
    .SYNOPSIS
        Queries native msi.dll (MsiEnumProductsExW / MsiGetProductInfoExW) for registered product LocalPackage paths.
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param()

    Initialize-MsiInterop
    return [MSIPatches.Native.MsiInterop]::GetRegisteredProductLocalPackages()
}

function Get-RegistryRegisteredProductPath {
    <#
    .SYNOPSIS
        Cross-checks Windows Installer UserData product registry keys for LocalPackage paths as an extra safety net.
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param()

    $registryPaths = [System.Collections.Generic.List[string]]::new()
    $userDataRoot = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\UserData'

    if (-not (Test-Path -LiteralPath $userDataRoot)) {
        return @()
    }

    $installPropertyKeys = Get-Item -Path "$userDataRoot\*\Products\*\InstallProperties" -ErrorAction SilentlyContinue
    foreach ($key in $installPropertyKeys) {
        try {
            $localPackage = $key.GetValue('LocalPackage')
            if (-not [string]::IsNullOrWhiteSpace($localPackage)) {
                $registryPaths.Add([string]$localPackage)
            }
        }
        catch {
            Write-Verbose "Skipping unreadable product registry key '$($key.Name)': $($_.Exception.Message)"
        }
    }

    return $registryPaths.ToArray()
}

function Get-RegisteredMsiPatchSet {
    <#
    .SYNOPSIS
        Returns a case-insensitive HashSet of .msp and/or .msi filenames currently registered with Windows Installer.
    #>
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.HashSet[string]])]
    param(
        [ValidateSet('All', 'Msp', 'Msi')]
        [string]$FileType = 'All',

        [switch]$IncludeSuperseded
    )

    $registeredNames = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    if ($FileType -in @('All', 'Msp')) {
        $nativePaths = Get-NativeRegisteredPatchPath -AppliedOnly:$IncludeSuperseded
        foreach ($path in $nativePaths) {
            if (-not [string]::IsNullOrWhiteSpace($path)) {
                $leaf = [System.IO.Path]::GetFileName($path.Trim())
                if (-not [string]::IsNullOrWhiteSpace($leaf)) {
                    [void]$registeredNames.Add($leaf)
                }
            }
        }

        # Unless the caller explicitly opts into reclaiming superseded/obsolete patches,
        # union with UserData\*\Patches\* registry entries to prevent false-positive orphan detection.
        if (-not $IncludeSuperseded) {
            $registryPaths = Get-RegistryRegisteredPatchPath
            foreach ($path in $registryPaths) {
                if (-not [string]::IsNullOrWhiteSpace($path)) {
                    $leaf = [System.IO.Path]::GetFileName($path.Trim())
                    if (-not [string]::IsNullOrWhiteSpace($leaf)) {
                        [void]$registeredNames.Add($leaf)
                    }
                }
            }
        }
    }

    if ($FileType -in @('All', 'Msi')) {
        $nativeProductPaths = Get-NativeRegisteredProductPath
        foreach ($path in $nativeProductPaths) {
            if (-not [string]::IsNullOrWhiteSpace($path)) {
                $leaf = [System.IO.Path]::GetFileName($path.Trim())
                if (-not [string]::IsNullOrWhiteSpace($leaf)) {
                    [void]$registeredNames.Add($leaf)
                }
            }
        }

        # Products do not have a superseded state in Windows Installer; always union with
        # UserData\*\Products\*\InstallProperties registry entries to prevent false positives.
        $registryProductPaths = Get-RegistryRegisteredProductPath
        foreach ($path in $registryProductPaths) {
            if (-not [string]::IsNullOrWhiteSpace($path)) {
                $leaf = [System.IO.Path]::GetFileName($path.Trim())
                if (-not [string]::IsNullOrWhiteSpace($leaf)) {
                    [void]$registeredNames.Add($leaf)
                }
            }
        }
    }

    Write-Verbose "Identified $($registeredNames.Count) unique registered installer filename(s) for FileType '$FileType'."
    Write-Output -InputObject $registeredNames -NoEnumerate
}
