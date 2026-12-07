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

    It 'Emits [System.IO.FileInfo] objects only for unregistered .msp files including hidden files' {
        $installedFile = Join-Path $script:FakeInstaller 'active.msp'
        $orphanVisible = Join-Path $script:FakeInstaller 'orphan_visible.msp'
        $orphanHidden = Join-Path $script:FakeInstaller 'orphan_hidden.msp'

        [System.IO.File]::WriteAllText($installedFile, 'active')
        [System.IO.File]::WriteAllText($orphanVisible, 'orphan1')
        [System.IO.File]::WriteAllText($orphanHidden, 'orphan2')
        [System.IO.File]::SetAttributes($orphanHidden, [System.IO.FileAttributes]::Hidden)

        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath { return @('C:\Windows\Installer\ACTIVE.MSP') }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }

        $orphans = @(Get-OrphanedPatch)

        $orphans.Count | Should -Be 2
        $orphans[0] | Should -BeOfType [System.IO.FileInfo]
        ($orphans.Name | Sort-Object) | Should -Be @('orphan_hidden.msp', 'orphan_visible.msp')
    }

    It 'Returns nothing when all .msp files are registered' {
        [System.IO.File]::WriteAllText((Join-Path $script:FakeInstaller 'only.msp'), 'active')

        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath { return @('C:\Windows\Installer\only.msp') }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }

        $orphans = @(Get-OrphanedPatch)
        $orphans.Count | Should -Be 0
    }
}
