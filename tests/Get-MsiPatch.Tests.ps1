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

    It 'Summarizes installed vs orphaned .msp and .msi files by default with breakdowns and case-insensitive matching' {
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'installed_lower.msp'), (New-Object byte[] 1024))
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'Installed_Mixed.MSP'), (New-Object byte[] 2048))
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'orphan1.msp'), (New-Object byte[] 4096))
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'chrome_installed.msi'), (New-Object byte[] 8192))
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'edge_orphan.MSI'), (New-Object byte[] 2048))
        # Non-.msp/.msi files must be ignored
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'transform.mst'), (New-Object byte[] 16384))
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'readme.txt'), (New-Object byte[] 512))

        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath {
            return @(
                'C:\WINDOWS\Installer\INSTALLED_LOWER.MSP'
                'C:\Windows\Installer\installed_mixed.msp'
            )
        }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredProductPath {
            return @('C:\Windows\Installer\CHROME_INSTALLED.MSI')
        }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredProductPath { return @() }

        $result = Get-MsiPatch

        $result.PSObject.TypeNames[0] | Should -Be 'MSIPatches.Summary'
        $result.InstallerPath | Should -Be $script:FakeInstaller
        $result.FileType | Should -Be 'All'
        $result.TotalPatchCount | Should -Be 5
        $result.TotalPatchSizeBytes | Should -Be 17408
        $result.TotalPatchSize | Should -Be '17.00 KB'
        $result.InstalledPatchCount | Should -Be 3
        $result.InstalledPatchSizeBytes | Should -Be 11264
        $result.InstalledPatchSize | Should -Be '11.00 KB'
        $result.OrphanedPatchCount | Should -Be 2
        $result.OrphanedPatchSizeBytes | Should -Be 6144
        $result.OrphanedPatchSize | Should -Be '6.00 KB'

        $result.TotalMspCount | Should -Be 3
        $result.InstalledMspCount | Should -Be 2
        $result.OrphanedMspCount | Should -Be 1
        $result.OrphanedMspSizeBytes | Should -Be 4096
        $result.OrphanedMspSize | Should -Be '4.00 KB'

        $result.TotalMsiCount | Should -Be 2
        $result.InstalledMsiCount | Should -Be 1
        $result.OrphanedMsiCount | Should -Be 1
        $result.OrphanedMsiSizeBytes | Should -Be 2048
        $result.OrphanedMsiSize | Should -Be '2.00 KB'
        $result.IncludeSuperseded | Should -BeFalse
    }

    It 'Filters audit to only .msp or only .msi files when -FileType is specified' {
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'acrobat.msp'), (New-Object byte[] 1024))
        [System.IO.File]::WriteAllBytes((Join-Path $script:FakeInstaller 'chrome.msi'), (New-Object byte[] 4096))

        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredProductPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredProductPath { return @() }

        $mspOnly = Get-MsiPatch -FileType Msp
        $mspOnly.FileType | Should -Be 'Msp'
        $mspOnly.TotalPatchCount | Should -Be 1
        $mspOnly.OrphanedMspCount | Should -Be 1
        $mspOnly.OrphanedMsiCount | Should -Be 0

        $msiOnly = Get-MsiPatch -FileType Msi
        $msiOnly.FileType | Should -Be 'Msi'
        $msiOnly.TotalPatchCount | Should -Be 1
        $msiOnly.OrphanedMspCount | Should -Be 0
        $msiOnly.OrphanedMsiCount | Should -Be 1
        $msiOnly.OrphanedMsiSizeBytes | Should -Be 4096
    }

    It 'Returns zero counts and 0 B sizes when the installer folder has no .msp or .msi files' {
        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredProductPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredProductPath { return @() }

        $result = Get-MsiPatch

        $result.TotalPatchCount | Should -Be 0
        $result.TotalPatchSizeBytes | Should -Be 0
        $result.TotalPatchSize | Should -Be '0 B'
        $result.OrphanedPatchCount | Should -Be 0
        $result.OrphanedPatchSize | Should -Be '0 B'
        $result.OrphanedMspCount | Should -Be 0
        $result.OrphanedMsiCount | Should -Be 0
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
