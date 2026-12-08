BeforeAll {
    $script:ProjectRoot = Split-Path -Path $PSScriptRoot -Parent
    $script:ManifestPath = Join-Path -Path $script:ProjectRoot -ChildPath 'src\MSIPatches.psd1'

    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

AfterAll {
    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
}

Describe 'Move-OrphanedPatch' {
    BeforeEach {
        $runId = [guid]::NewGuid().ToString('N')
        $script:FakeInstaller = Join-Path -Path $TestDrive -ChildPath "Installer_$runId"
        $script:BackupDir = Join-Path -Path $TestDrive -ChildPath "Backup_$runId"
        New-Item -Path $script:FakeInstaller -ItemType Directory -Force | Out-Null

        Mock -ModuleName 'MSIPatches' Test-IsWindowsPlatform { return $true }
        Mock -ModuleName 'MSIPatches' Test-IsAdministrator { return $true }
        Mock -ModuleName 'MSIPatches' Get-InstallerDirectory { return $script:FakeInstaller }
    }

    It 'Moves piped .msp and .msi files, creates backup directory, writes SHA-256 manifest, and supports -PassThru' {
        $p1 = Join-Path $script:FakeInstaller 'patch1.msp'
        $p2 = Join-Path $script:FakeInstaller 'patch[2].msp'
        $p3 = Join-Path $script:FakeInstaller 'chrome_orphan.msi'
        [System.IO.File]::WriteAllText($p1, 'payload-one')
        [System.IO.File]::WriteAllText($p2, 'payload-two')
        [System.IO.File]::WriteAllText($p3, 'payload-three')
        $expectedHash1 = (Get-FileHash -LiteralPath $p1 -Algorithm SHA256).Hash
        $expectedHash3 = (Get-FileHash -LiteralPath $p3 -Algorithm SHA256).Hash

        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredPatchPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-NativeRegisteredProductPath { return @() }
        Mock -ModuleName 'MSIPatches' Get-RegistryRegisteredProductPath { return @() }

        $results = @(Get-OrphanedPatch | Move-OrphanedPatch -Destination $script:BackupDir -PassThru)

        $results.Count | Should -Be 3
        $results[0].PSObject.TypeNames[0] | Should -Be 'MSIPatches.MoveResult'
        Test-Path -LiteralPath $p1 | Should -BeFalse
        Test-Path -LiteralPath $p2 | Should -BeFalse
        Test-Path -LiteralPath $p3 | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:BackupDir 'patch1.msp') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:BackupDir 'patch[2].msp') | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:BackupDir 'chrome_orphan.msi') | Should -BeTrue

        $manifestPath = Join-Path $script:BackupDir 'msipatches-manifest.json'
        Test-Path -LiteralPath $manifestPath | Should -BeTrue
        $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
        $manifest.entryCount | Should -Be 3
        $entry1 = @($manifest.entries) | Where-Object { $_.fileName -eq 'patch1.msp' }
        $entry1.sha256 | Should -Be $expectedHash1
        $entry3 = @($manifest.entries) | Where-Object { $_.fileName -eq 'chrome_orphan.msi' }
        $entry3.sha256 | Should -Be $expectedHash3
    }

    It 'Honors -WhatIf without creating destination, moving files, or writing a manifest' {
        $p1 = Join-Path $script:FakeInstaller 'dryrun.msp'
        [System.IO.File]::WriteAllText($p1, 'keep-me')

        Get-Item -LiteralPath $p1 | Move-OrphanedPatch -Destination $script:BackupDir -WhatIf

        Test-Path -LiteralPath $p1 | Should -BeTrue
        Test-Path -LiteralPath $script:BackupDir | Should -BeFalse
    }

    It 'Protects against overwriting an existing backup file unless -Force is specified' {
        New-Item -Path $script:BackupDir -ItemType Directory -Force | Out-Null
        $src = Join-Path $script:FakeInstaller 'dup.msp'
        $dst = Join-Path $script:BackupDir 'dup.msp'
        [System.IO.File]::WriteAllText($src, 'new-content')
        [System.IO.File]::WriteAllText($dst, 'old-content')

        $errors = @()
        Get-Item -LiteralPath $src | Move-OrphanedPatch -Destination $script:BackupDir -ErrorVariable errors -ErrorAction SilentlyContinue

        $errors.Count | Should -Be 1
        $errors[0].FullyQualifiedErrorId | Should -Match 'DestinationFileExists'
        Test-Path -LiteralPath $src | Should -BeTrue
        Get-Content -LiteralPath $dst -Raw | Should -Be 'old-content'

        # Now force overwrite
        Get-Item -LiteralPath $src | Move-OrphanedPatch -Destination $script:BackupDir -Force
        Test-Path -LiteralPath $src | Should -BeFalse
        Get-Content -LiteralPath $dst -Raw | Should -Be 'new-content'
    }

    It 'Refuses to move unsupported non-.msp/.msi files unless -Force is specified' {
        $otherFile = Join-Path $script:FakeInstaller 'important.mst'
        [System.IO.File]::WriteAllText($otherFile, 'do-not-move')

        $errors = @()
        Get-Item -LiteralPath $otherFile | Move-OrphanedPatch -Destination $script:BackupDir -ErrorVariable errors -ErrorAction SilentlyContinue

        $errors.Count | Should -Be 1
        $errors[0].FullyQualifiedErrorId | Should -Match 'UnexpectedFileExtension'
        Test-Path -LiteralPath $otherFile | Should -BeTrue
    }

    It 'Merges new entries into an existing backup manifest on subsequent runs' {
        $p1 = Join-Path $script:FakeInstaller 'first.msp'
        $p2 = Join-Path $script:FakeInstaller 'second.msp'
        [System.IO.File]::WriteAllText($p1, 'one')
        [System.IO.File]::WriteAllText($p2, 'two')

        Get-Item -LiteralPath $p1 | Move-OrphanedPatch -Destination $script:BackupDir
        Get-Item -LiteralPath $p2 | Move-OrphanedPatch -Destination $script:BackupDir

        $manifest = Get-Content -LiteralPath (Join-Path $script:BackupDir 'msipatches-manifest.json') -Raw | ConvertFrom-Json
        $manifest.entryCount | Should -Be 2
        (@($manifest.entries).fileName | Sort-Object) | Should -Be @('first.msp', 'second.msp')
    }
}
