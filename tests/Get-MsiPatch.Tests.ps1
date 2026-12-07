BeforeAll {
    $script:ProjectRoot = Split-Path -Path $PSScriptRoot -Parent
    $script:ManifestPath = Join-Path -Path $script:ProjectRoot -ChildPath 'src\MSIPatches.psd1'

    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

AfterAll {
    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
}

Describe 'Get-MsiPatch' {
    BeforeEach {
        $script:FakeInstaller = Join-Path -Path $TestDrive -ChildPath ("Installer_" + [guid]::NewGuid().ToString('N'))
        New-Item -Path $script:FakeInstaller -ItemType Directory -Force | Out-Null

        Mock -ModuleName 'MSIPatches' Test-IsWindowsPlatform { return $true }
        Mock -ModuleName 'MSIPatches' Test-IsAdministrator { return $true }
        Mock -ModuleName 'MSIPatches' Get-InstallerDirectory { return $script:FakeInstaller }
    }

    It 'Summarizes installed vs orphaned patches with exact byte sizes and case-insensitive matching' {
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'installed_lower.msp'), (New-Object byte[] 1024))
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'Installed_Mixed.MSP'), (New-Object byte[] 2048))
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'orphan1.msp'), (New-Object byte[] 4096))
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'orphan2.msp'), (New-Object byte[] 1024))
        # Non-.msp files must be ignored
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'product.msi'), (New-Object byte[] 8192))

        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath {
            return @(
                'C:\WINDOWS\Installer\INSTALLED_LOWER.MSP'
                'C:\Windows\Installer\installed_mixed.msp'
            )
        }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }

        $result = Get-MsiPatch

        $result.PSObject.TypeNames[0] | Should -Be 'MSIPatches.Summary'
        $result.InstallerPath | Should -Be $script:FakeInstaller
        $result.TotalPatchCount | Should -Be 4
        $result.TotalPatchSizeBytes | Should -Be 8192
        $result.TotalPatchSize | Should -Be '8.00 KB'
        $result.InstalledPatchCount | Should -Be 2
        $result.InstalledPatchSizeBytes | Should -Be 3072
        $result.InstalledPatchSize | Should -Be '3.00 KB'
        $result.OrphanedPatchCount | Should -Be 2
        $result.OrphanedPatchSizeBytes | Should -Be 5120
        $result.OrphanedPatchSize | Should -Be '5.00 KB'
        $result.IncludeSuperseded | Should -BeFalse
    }

    It 'Returns zero counts and 0 B sizes when the installer folder has no .msp files' {
        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }

        $result = Get-MsiPatch

        $result.TotalPatchCount | Should -Be 0
        $result.TotalPatchSizeBytes | Should -Be 0
        $result.TotalPatchSize | Should -Be '0 B'
        $result.OrphanedPatchCount | Should -Be 0
        $result.OrphanedPatchSize | Should -Be '0 B'
    }

    It 'Throws a terminating error when not running elevated' {
        Mock -ModuleName 'MSIPatches' Test-IsAdministrator { return $false }

        { Get-MsiPatch -ErrorAction Stop } | Should -Throw '*Administrator*'
    }

    It 'Throws a terminating error on non-Windows platforms' {
        Mock -ModuleName 'MSIPatches' Test-IsWindowsPlatform { return $false }

        { Get-MsiPatch -ErrorAction Stop } | Should -Throw '*requires Windows*'
    }
}
