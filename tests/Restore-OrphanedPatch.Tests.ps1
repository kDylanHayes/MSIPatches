BeforeAll {
    $script:ProjectRoot = Split-Path -Path $PSScriptRoot -Parent
    $script:ManifestPath = Join-Path -Path $script:ProjectRoot -ChildPath 'src\MSIPatches.psd1'

    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

AfterAll {
    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
}

Describe 'Restore-OrphanedPatch' {
    BeforeEach {
        $runId = [guid]::NewGuid().ToString('N')
        $script:FakeInstaller = Join-Path -Path $TestDrive -ChildPath "Installer_$runId"
        $script:BackupDir = Join-Path -Path $TestDrive -ChildPath "Backup_$runId"
        New-Item -Path $script:FakeInstaller -ItemType Directory -Force | Out-Null

        Mock -ModuleName 'MSIPatches' Test-IsWindowsPlatform { return $true }
        Mock -ModuleName 'MSIPatches' Test-IsAdministrator { return $true }
        Mock -ModuleName 'MSIPatches' Get-InstallerDirectory { return $script:FakeInstaller }
    }

    It 'Verifies SHA-256 hashes, restores .msp and .msi files, updates the manifest, and supports -PassThru' {
        $p1 = Join-Path $script:FakeInstaller 'restore1.msp'
        $p2 = Join-Path $script:FakeInstaller 'restore2.msi'
        [System.IO.File]::WriteAllText($p1, 'alpha')
        [System.IO.File]::WriteAllText($p2, 'beta')

        Get-Item -LiteralPath $p1, $p2 | Move-OrphanedPatch -Destination $script:BackupDir

        $results = @(Restore-OrphanedPatch -BackupLocation $script:BackupDir -PassThru)

        $results.Count | Should -Be 2
        $results[0].PSObject.TypeNames[0] | Should -Be 'MSIPatches.RestoreResult'
        $results | ForEach-Object { $_.HashVerified | Should -BeTrue }
        Test-Path -LiteralPath $p1 | Should -BeTrue
        Test-Path -LiteralPath $p2 | Should -BeTrue

        $manifest = Get-Content -LiteralPath (Join-Path $script:BackupDir 'msipatches-manifest.json') -Raw | ConvertFrom-Json
        $manifest.entryCount | Should -Be 0
    }

    It 'Supports restoring only .msi or only .msp files via -FileType' {
        $p1 = Join-Path $script:FakeInstaller 'acrobat.msp'
        $p2 = Join-Path $script:FakeInstaller 'chrome.msi'
        [System.IO.File]::WriteAllText($p1, 'acrobat-patch')
        [System.IO.File]::WriteAllText($p2, 'chrome-pkg')

        Get-Item -LiteralPath $p1, $p2 | Move-OrphanedPatch -Destination $script:BackupDir

        Restore-OrphanedPatch -BackupLocation $script:BackupDir -FileType Msi

        Test-Path -LiteralPath $p2 | Should -BeTrue
        Test-Path -LiteralPath $p1 | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:BackupDir 'acrobat.msp') | Should -BeTrue
    }

    It 'Refuses to restore a tampered or corrupted backup file when SHA-256 verification fails' {
        $p1 = Join-Path $script:FakeInstaller 'tampered.msp'
        [System.IO.File]::WriteAllText($p1, 'original-good-bytes')
        Get-Item -LiteralPath $p1 | Move-OrphanedPatch -Destination $script:BackupDir

        # Corrupt the backed-up file
        $backedUpFile = Join-Path $script:BackupDir 'tampered.msp'
        [System.IO.File]::WriteAllText($backedUpFile, 'corrupted-bytes')

        $errors = @()
        Restore-OrphanedPatch -BackupLocation $script:BackupDir -ErrorVariable errors -ErrorAction SilentlyContinue

        $errors.Count | Should -Be 1
        $errors[0].FullyQualifiedErrorId | Should -Match 'BackupHashMismatch'
        Test-Path -LiteralPath $p1 | Should -BeFalse
        Test-Path -LiteralPath $backedUpFile | Should -BeTrue

        # Explicitly bypassing hash check should allow restore
        Restore-OrphanedPatch -BackupLocation $script:BackupDir -SkipHashVerification
        Test-Path -LiteralPath $p1 | Should -BeTrue
    }

    It 'Supports restoring specific files via -FileName wildcard filter' {
        $p1 = Join-Path $script:FakeInstaller 'office1.msp'
        $p2 = Join-Path $script:FakeInstaller 'sql1.msp'
        [System.IO.File]::WriteAllText($p1, 'office')
        [System.IO.File]::WriteAllText($p2, 'sql')

        Get-Item -LiteralPath $p1, $p2 | Move-OrphanedPatch -Destination $script:BackupDir

        Restore-OrphanedPatch -BackupLocation $script:BackupDir -FileName 'office*.msp'

        Test-Path -LiteralPath $p1 | Should -BeTrue
        Test-Path -LiteralPath $p2 | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:BackupDir 'sql1.msp') | Should -BeTrue
    }

    It 'Gracefully restores legacy backup folders that have no manifest file' {
        New-Item -Path $script:BackupDir -ItemType Directory -Force | Out-Null
        $legacyFile = Join-Path $script:BackupDir 'legacy.msp'
        [System.IO.File]::WriteAllText($legacyFile, 'legacy-data')

        $result = Restore-OrphanedPatch -BackupLocation $script:BackupDir -PassThru

        $result.FileName | Should -Be 'legacy.msp'
        $result.HashVerified | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $script:FakeInstaller 'legacy.msp') | Should -BeTrue
    }

    It 'Refuses to overwrite an existing patch in the Installer directory unless -Force is passed' {
        New-Item -Path $script:BackupDir -ItemType Directory -Force | Out-Null
        $existingTarget = Join-Path $script:FakeInstaller 'collision.msp'
        $backupFile = Join-Path $script:BackupDir 'collision.msp'
        [System.IO.File]::WriteAllText($existingTarget, 'existing')
        [System.IO.File]::WriteAllText($backupFile, 'from-backup')

        $errors = @()
        Restore-OrphanedPatch -BackupLocation $script:BackupDir -ErrorVariable errors -ErrorAction SilentlyContinue

        $errors.Count | Should -Be 1
        $errors[0].FullyQualifiedErrorId | Should -Match 'TargetPatchExists'
        Get-Content -LiteralPath $existingTarget -Raw | Should -Be 'existing'

        Restore-OrphanedPatch -BackupLocation $script:BackupDir -Force
        Get-Content -LiteralPath $existingTarget -Raw | Should -Be 'from-backup'
    }

    It 'Honors -WhatIf without moving files' {
        New-Item -Path $script:BackupDir -ItemType Directory -Force | Out-Null
        $backupFile = Join-Path $script:BackupDir 'preview.msp'
        [System.IO.File]::WriteAllText($backupFile, 'preview')

        Restore-OrphanedPatch -BackupLocation $script:BackupDir -WhatIf

        Test-Path -LiteralPath $backupFile | Should -BeTrue
        Test-Path -LiteralPath (Join-Path $script:FakeInstaller 'preview.msp') | Should -BeFalse
    }

    It 'Throws a terminating error when BackupLocation does not exist' {
        $missingDir = Join-Path -Path $TestDrive -ChildPath 'does-not-exist'

        { Restore-OrphanedPatch -BackupLocation $missingDir -ErrorAction Stop } | Should -Throw '*does not exist*'
    }
}
