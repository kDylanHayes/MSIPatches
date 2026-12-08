BeforeAll {
    $script:ProjectRoot = Split-Path -Path $PSScriptRoot -Parent
    $script:ManifestPath = Join-Path -Path $script:ProjectRoot -ChildPath 'src\MSIPatches.psd1'

    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

AfterAll {
    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
}

Describe 'Get-OrphanedPatch' {
    BeforeEach {
        $script:FakeInstaller = Join-Path -Path $TestDrive -ChildPath ("Installer_" + [guid]::NewGuid().ToString('N'))
        New-Item -Path $script:FakeInstaller -ItemType Directory -Force | Out-Null

        Mock -ModuleName 'MSIPatches' Test-IsWindowsPlatform { return $true }
        Mock -ModuleName 'MSIPatches' Test-IsAdministrator { return $true }
        Mock -ModuleName 'MSIPatches' Get-InstallerDirectory { return $script:FakeInstaller }
    }

    It 'Emits [System.IO.FileInfo] objects for unregistered .msp and .msi files including hidden files' {
        $installedPatch = Join-Path $script:FakeInstaller 'active.msp'
        $installedProduct = Join-Path $script:FakeInstaller 'chrome.msi'
        $orphanVisible = Join-Path $script:FakeInstaller 'orphan_visible.msp'
        $orphanHidden = Join-Path $script:FakeInstaller 'orphan_hidden.msp'
        $orphanMsi = Join-Path $script:FakeInstaller 'edge_orphan.msi'
        $ignoredMst = Join-Path $script:FakeInstaller 'transform.mst'

        [System.IO.File]::WriteAllText($installedPatch, 'active')
        [System.IO.File]::WriteAllText($installedProduct, 'chrome')
        [System.IO.File]::WriteAllText($orphanVisible, 'orphan1')
        [System.IO.File]::WriteAllText($orphanHidden, 'orphan2')
        [System.IO.File]::WriteAllText($orphanMsi, 'orphan3')
        [System.IO.File]::WriteAllText($ignoredMst, 'ignore')
        [System.IO.File]::SetAttributes($orphanHidden, [System.IO.FileAttributes]::Hidden)

        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath { return @('C:\Windows\Installer\ACTIVE.MSP') }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredProductPath { return @('C:\Windows\Installer\CHROME.MSI') }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredProductPath { return @() }

        $orphans = @(Get-OrphanedPatch)

        $orphans.Count | Should -Be 3
        $orphans[0] | Should -BeOfType [System.IO.FileInfo]
        ($orphans.Name | Sort-Object) | Should -Be @('edge_orphan.msi', 'orphan_hidden.msp', 'orphan_visible.msp')

        $msiOnly = @(Get-OrphanedPatch -FileType Msi)
        $msiOnly.Name | Should -Be @('edge_orphan.msi')

        $mspOnly = @(Get-OrphanedPatch -FileType Msp)
        ($mspOnly.Name | Sort-Object) | Should -Be @('orphan_hidden.msp', 'orphan_visible.msp')
    }

    It 'Returns nothing when all .msp and .msi files are registered' {
        [System.IO.File]::WriteAllText((Join-Path $script:FakeInstaller 'only.msp'), 'active')
        [System.IO.File]::WriteAllText((Join-Path $script:FakeInstaller 'acrobat.msi'), 'active-msi')

        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath { return @('C:\Windows\Installer\only.msp') }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredProductPath { return @('C:\Windows\Installer\acrobat.msi') }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredProductPath { return @() }

        $orphans = @(Get-OrphanedPatch)
        $orphans.Count | Should -Be 0
    }
}
