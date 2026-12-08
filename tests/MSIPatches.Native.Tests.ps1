BeforeAll {
    $script:ProjectRoot = Split-Path -Path $PSScriptRoot -Parent
    $script:ManifestPath = Join-Path -Path $script:ProjectRoot -ChildPath 'src\MSIPatches.psd1'

    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

AfterAll {
    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
}

Describe 'Native msi.dll Interop Engine' {
    It 'Compiles MSIPatches.Native.MsiInterop cleanly and is idempotent on re-initialization' {
        InModuleScope 'MSIPatches' {
            { Initialize-MsiInterop } | Should -Not -Throw
            { Initialize-MsiInterop } | Should -Not -Throw

            $type = 'MSIPatches.Native.MsiInterop' -as [type]
            $type | Should -Not -BeNullOrEmpty
            $patchMethods = @($type.GetMethods() | Where-Object { $_.Name -eq 'GetRegisteredPatchLocalPackages' })
            $patchMethods.Count | Should -BeGreaterOrEqual 2
            $productMethods = @($type.GetMethods() | Where-Object { $_.Name -eq 'GetRegisteredProductLocalPackages' })
            $productMethods.Count | Should -BeGreaterOrEqual 2
        }
    }

    It 'Invokes native MsiEnumPatchesExW and MsiGetPatchInfoExW for Machine context without parameter or marshaling errors' {
        InModuleScope 'MSIPatches' {
            Initialize-MsiInterop
            $machineContext = [MSIPatches.Native.MsiInterop]::MSIINSTALLCONTEXT_MACHINE
            try {
                $result = [MSIPatches.Native.MsiInterop]::GetRegisteredPatchLocalPackages($false, $null, $machineContext)
                ($null -ne $result) | Should -BeTrue
                $result.GetType().FullName | Should -Be 'System.String[]'
            }
            catch {
                # In restricted sandboxes where HKLM Installer keys are blocked, Win32 ERROR_ACCESS_DENIED (5) is expected;
                # parameter/marshaling bugs (e.g. ERROR_INVALID_PARAMETER 87) must still fail the test.
                $_.Exception.InnerException.NativeErrorCode | Should -Be 5
            }
        }
    }

    It 'Invokes native MsiEnumProductsExW and MsiGetProductInfoExW for Machine context without parameter or marshaling errors' {
        InModuleScope 'MSIPatches' {
            Initialize-MsiInterop
            $machineContext = [MSIPatches.Native.MsiInterop]::MSIINSTALLCONTEXT_MACHINE
            try {
                $result = [MSIPatches.Native.MsiInterop]::GetRegisteredProductLocalPackages($null, $machineContext)
                ($null -ne $result) | Should -BeTrue
                $result.GetType().FullName | Should -Be 'System.String[]'
            }
            catch {
                $_.Exception.InnerException.NativeErrorCode | Should -Be 5
            }
        }
    }

    It 'Enforces Windows elevation behavior for all-users MSIINSTALLCONTEXT_ALL patch and product queries' {
        InModuleScope 'MSIPatches' {
            Initialize-MsiInterop
            if (Test-IsAdministrator) {
                $patches = [MSIPatches.Native.MsiInterop]::GetRegisteredPatchLocalPackages($false)
                ($null -ne $patches) | Should -BeTrue
                $patches.GetType().FullName | Should -Be 'System.String[]'

                $products = [MSIPatches.Native.MsiInterop]::GetRegisteredProductLocalPackages()
                ($null -ne $products) | Should -BeTrue
                $products.GetType().FullName | Should -Be 'System.String[]'
            }
            else {
                try {
                    $patches = [MSIPatches.Native.MsiInterop]::GetRegisteredPatchLocalPackages($false)
                    ($null -ne $patches) | Should -BeTrue
                }
                catch {
                    # Non-elevated s-1-1-0 query returns Win32 ERROR_ACCESS_DENIED (5)
                    $_.Exception.InnerException.NativeErrorCode | Should -Be 5
                }

                try {
                    $products = [MSIPatches.Native.MsiInterop]::GetRegisteredProductLocalPackages()
                    ($null -ne $products) | Should -BeTrue
                }
                catch {
                    $_.Exception.InnerException.NativeErrorCode | Should -Be 5
                }
            }
        }
    }
}
