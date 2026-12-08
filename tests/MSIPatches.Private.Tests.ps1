BeforeAll {
    $script:ProjectRoot = Split-Path -Path $PSScriptRoot -Parent
    $script:ManifestPath = Join-Path -Path $script:ProjectRoot -ChildPath 'src\MSIPatches.psd1'

    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

AfterAll {
    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
}

Describe 'Private Helpers' {
    Context 'Format-ByteSize' {
        It 'Formats <Bytes> bytes as <Expected>' -TestCases @(
            @{ Bytes = 0; Expected = '0 B' }
            @{ Bytes = 512; Expected = '512 B' }
            @{ Bytes = 1024; Expected = '1.00 KB' }
            @{ Bytes = 1572864; Expected = '1.50 MB' }
            @{ Bytes = 2147483648; Expected = '2.00 GB' }
            @{ Bytes = 1099511627776; Expected = '1.00 TB' }
            @{ Bytes = -1024; Expected = '-1.00 KB' }
        ) {
            param($Bytes, $Expected)
            InModuleScope 'MSIPatches' -Parameters @{ Bytes = $Bytes; Expected = $Expected } {
                Format-ByteSize -Bytes $Bytes | Should -Be $Expected
            }
        }
    }

    Context 'Get-RegisteredMsiPatchSet' {
        It 'Normalizes .msp and .msi paths to filenames and compares case-insensitively by default' {
            InModuleScope 'MSIPatches' {
                Mock Get-NativeRegisteredPatchPath {
                    return @(
                        'C:\WINDOWS\Installer\1A2B3C.MSP'
                        'C:\Windows\Installer\1a2b3c.msp'
                        '  C:\Windows\Installer\4d5e6f.msp  '
                        ''
                    )
                }
                Mock Get-RegistryRegisteredPatchPath {
                    return @('C:\Windows\Installer\regOnly.msp')
                }
                Mock Get-NativeRegisteredProductPath {
                    return @(
                        'C:\WINDOWS\Installer\chrome.msi'
                        'C:\Windows\Installer\EDGE.MSI'
                    )
                }
                Mock Get-RegistryRegisteredProductPath {
                    return @('C:\Windows\Installer\acrobatRegOnly.msi')
                }

                $set = Get-RegisteredMsiPatchSet
                $set.Count | Should -Be 6
                $set.Contains('1a2b3c.msp') | Should -BeTrue
                $set.Contains('1A2B3C.MSP') | Should -BeTrue
                $set.Contains('4d5e6f.msp') | Should -BeTrue
                $set.Contains('REGONLY.MSP') | Should -BeTrue
                $set.Contains('CHROME.MSI') | Should -BeTrue
                $set.Contains('edge.msi') | Should -BeTrue
                $set.Contains('acrobatregonly.msi') | Should -BeTrue
                $set.Contains('orphan.msp') | Should -BeFalse
                $set.Contains('orphan.msi') | Should -BeFalse
            }
        }

        It 'Passes -AppliedOnly and skips patch registry union while keeping product registry union when -IncludeSuperseded is set' {
            InModuleScope 'MSIPatches' {
                Mock Get-NativeRegisteredPatchPath { return @('C:\Windows\Installer\active.msp') }
                Mock Get-RegistryRegisteredPatchPath { return @('C:\Windows\Installer\superseded.msp') }
                Mock Get-NativeRegisteredProductPath { return @('C:\Windows\Installer\chrome.msi') }
                Mock Get-RegistryRegisteredProductPath { return @('C:\Windows\Installer\edgeRegOnly.msi') }

                $set = Get-RegisteredMsiPatchSet -IncludeSuperseded

                Should -Invoke Get-NativeRegisteredPatchPath -Times 1 -ParameterFilter { $AppliedOnly -eq $true }
                Should -Invoke Get-RegistryRegisteredPatchPath -Times 0
                Should -Invoke Get-NativeRegisteredProductPath -Times 1
                Should -Invoke Get-RegistryRegisteredProductPath -Times 1
                $set.Contains('active.msp') | Should -BeTrue
                $set.Contains('superseded.msp') | Should -BeFalse
                $set.Contains('chrome.msi') | Should -BeTrue
                $set.Contains('edgeRegOnly.msi') | Should -BeTrue
            }
        }

        It 'Queries only patch sources when -FileType Msp is specified' {
            InModuleScope 'MSIPatches' {
                Mock Get-NativeRegisteredPatchPath { return @('C:\Windows\Installer\patch.msp') }
                Mock Get-RegistryRegisteredPatchPath { return @() }
                Mock Get-NativeRegisteredProductPath { return @('C:\Windows\Installer\product.msi') }
                Mock Get-RegistryRegisteredProductPath { return @() }

                $set = Get-RegisteredMsiPatchSet -FileType Msp

                Should -Invoke Get-NativeRegisteredPatchPath -Times 1
                Should -Invoke Get-NativeRegisteredProductPath -Times 0
                Should -Invoke Get-RegistryRegisteredProductPath -Times 0
                $set.Contains('patch.msp') | Should -BeTrue
                $set.Contains('product.msi') | Should -BeFalse
            }
        }

        It 'Queries only product sources when -FileType Msi is specified' {
            InModuleScope 'MSIPatches' {
                Mock Get-NativeRegisteredPatchPath { return @('C:\Windows\Installer\patch.msp') }
                Mock Get-RegistryRegisteredPatchPath { return @() }
                Mock Get-NativeRegisteredProductPath { return @('C:\Windows\Installer\product.msi') }
                Mock Get-RegistryRegisteredProductPath { return @('C:\Windows\Installer\regProduct.msi') }

                $set = Get-RegisteredMsiPatchSet -FileType Msi

                Should -Invoke Get-NativeRegisteredPatchPath -Times 0
                Should -Invoke Get-RegistryRegisteredPatchPath -Times 0
                Should -Invoke Get-NativeRegisteredProductPath -Times 1
                Should -Invoke Get-RegistryRegisteredProductPath -Times 1
                $set.Contains('product.msi') | Should -BeTrue
                $set.Contains('regProduct.msi') | Should -BeTrue
                $set.Contains('patch.msp') | Should -BeFalse
            }
        }
    }

    Context 'BackupManifest' {
        It 'Writes and reads msipatches-manifest.json as UTF-8 without BOM' {
            $backupDir = Join-Path -Path $TestDrive -ChildPath 'manifest-test'
            New-Item -Path $backupDir -ItemType Directory -Force | Out-Null

            InModuleScope 'MSIPatches' -Parameters @{ BackupDir = $backupDir } {
                Read-BackupManifest -BackupDirectory $BackupDir | Should -BeNullOrEmpty

                $entries = @(
                    [ordered]@{
                        fileName     = 'abc.msp'
                        originalPath = 'C:\Windows\Installer\abc.msp'
                        backupPath   = (Join-Path -Path $BackupDir -ChildPath 'abc.msp')
                        sizeBytes    = 4096
                        sha256       = 'DEADBEEF'
                        movedAtUtc   = '2026-12-07T00:00:00.0000000Z'
                    }
                )

                Write-BackupManifest -BackupDirectory $BackupDir -InstallerPath 'C:\Windows\Installer' -Entries $entries

                $manifestPath = Get-BackupManifestPath -BackupDirectory $BackupDir
                $rawBytes = [System.IO.File]::ReadAllBytes($manifestPath)
                # Ensure no UTF-8 BOM (0xEF, 0xBB, 0xBF)
                ($rawBytes[0] -eq 0xEF -and $rawBytes[1] -eq 0xBB -and $rawBytes[2] -eq 0xBF) | Should -BeFalse

                $parsed = Read-BackupManifest -BackupDirectory $BackupDir
                $parsed.schemaVersion | Should -Be 1
                $parsed.entryCount | Should -Be 1
                @($parsed.entries).Count | Should -Be 1
                @($parsed.entries)[0].fileName | Should -Be 'abc.msp'
                @($parsed.entries)[0].sha256 | Should -Be 'DEADBEEF'
            }
        }

        It 'Throws InvalidDataException when msipatches-manifest.json is corrupted' {
            $backupDir = Join-Path -Path $TestDrive -ChildPath 'corrupt-manifest'
            New-Item -Path $backupDir -ItemType Directory -Force | Out-Null
            Set-Content -Path (Join-Path -Path $backupDir -ChildPath 'msipatches-manifest.json') -Value '{ not valid json'

            InModuleScope 'MSIPatches' -Parameters @{ BackupDir = $backupDir } {
                { Read-BackupManifest -BackupDirectory $BackupDir } | Should -Throw '*Failed to parse backup manifest*'
            }
        }
    }
}
