# MSIPatches

[![CI](https://github.com/kDylanHayes/MSIPatches/actions/workflows/ci.yml/badge.svg)](https://github.com/kDylanHayes/MSIPatches/actions/workflows/ci.yml)
[![PowerShell Gallery](https://img.shields.io/powershellgallery/v/MSIPatches?label=PowerShell%20Gallery)](https://www.powershellgallery.com/packages/MSIPatches)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207.4%2B-blue.svg)](https://learn.microsoft.com/powershell/)

Safely audit, detect, back up, and restore orphaned Windows Installer (`.msp`) patch files from `%SystemRoot%\Installer` using native Win32 `msi.dll` APIs—with **zero external module dependencies**, full **PowerShell 7.4+ (Core) & Windows PowerShell 5.1 (Desktop)** support, and **SHA-256 manifest verification**.

---

## Why v2.0?

Over time, `%SystemRoot%\Installer` can accumulate gigabytes of unregistered `.msp` patch files left behind by Microsoft Office, SQL Server, Visual Studio, and enterprise MSI deployments.

`MSIPatches` v2.0 modernizes the original 2018 module to 2027 PowerShell engineering standards:

- **Zero external dependencies**: Replaces the legacy Windows-PowerShell-only `MSI` (`psmsi`) module with direct Win32 `msi.dll` P/Invoke (`MsiEnumPatchesExW` & `MsiGetPatchInfoExW`) across all install contexts (`Machine`, `UserManaged`, `UserUnmanaged`) and all users (`s-1-1-0`).
- **PowerShell 7.4+ & 5.1 dual support**: Works natively on modern PowerShell 7 (Core) and Windows PowerShell 5.1 (Desktop) on Windows.
- **Safety-first detection**:
  - Cross-checks native `msi.dll` results with `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\UserData\*\Patches\*` by default so active or referenced patches are never falsely flagged.
  - Fixes case-sensitive filename comparison bugs via `OrdinalIgnoreCase` `HashSet[string]` lookups.
  - Includes hidden/system `.msp` files (`-Force`) and resolves `%SystemRoot%\Installer` dynamically instead of hardcoding `C:\Windows\Installer`.
  - Optional `-IncludeSuperseded` switch for administrators who explicitly want to reclaim superseded/obsolete patches.
- **Fast O(N) scanning**: Single-pass filesystem enumeration instead of repeated O(N²) directory scans.
- **Automation-safe backup & restore**:
  - Eliminates interactive `Read-Host` prompts; uses idiomatic `ShouldProcess` (`-WhatIf`, `-Confirm`), `-Force`, `-PassThru`, and `-LiteralPath`.
  - Records a JSON backup manifest (`msipatches-manifest.json`) with SHA-256 hashes on `Move-OrphanedPatch`, and verifies SHA-256 integrity on `Restore-OrphanedPatch` before moving files back.
  - Refuses to overwrite existing files or move non-`.msp` files unless `-Force` is explicitly specified.
- **Structured output & custom views**: Numeric `*SizeBytes` properties for scripting/JSON/Intune telemetry alongside human-readable `Format.ps1xml` views.

---

## Requirements

- **OS**: Windows (x64 / ARM64)
- **PowerShell**: PowerShell 7.4+ (Core) or Windows PowerShell 5.1 (Desktop)
- **Privileges**: Elevated (Administrator) PowerShell session

---

## Installation

### PowerShell Gallery (Recommended — PSResourceGet)

```powershell
Install-PSResource -Name MSIPatches -Scope CurrentUser
```

### Legacy PowerShellGet

```powershell
Install-Module -Name MSIPatches -Scope CurrentUser
```

### From Source

```powershell
git clone https://github.com/kDylanHayes/MSIPatches.git
cd MSIPatches

# Run directly from source
Import-Module .\src\MSIPatches.psd1 -Force

# Or run full lint, Pester 5 test suite, and build compiled module into .\output\MSIPatches\
.\build.ps1 -Bootstrap -Task All
```

---

## Quick Start

### 1. Audit `%SystemRoot%\Installer`

```powershell
Get-MsiPatch
```

```text
InstallerPath       : C:\Windows\Installer
TotalPatchCount     : 142
TotalPatchSize      : 6.84 GB
InstalledPatchCount : 96
InstalledPatchSize  : 4.12 GB
OrphanedPatchCount  : 46
OrphanedPatchSize   : 2.72 GB
IncludeSuperseded   : False
```

Export exact byte metrics for monitoring or Intune remediation scripts:

```powershell
Get-MsiPatch | ConvertTo-Json
```

### 2. List Orphaned `.msp` Files

```powershell
Get-OrphanedPatch
```

Optionally include superseded/obsolete patches:

```powershell
Get-OrphanedPatch -IncludeSuperseded
```

### 3. Preview & Move Orphaned Patches to Backup

Always preview with `-WhatIf` first:

```powershell
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -WhatIf
```

Move orphaned patches and write `D:\MspBackup\msipatches-manifest.json` with SHA-256 hashes:

```powershell
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -PassThru
```

### 4. Restore Backed-Up Patches (with SHA-256 Verification)

```powershell
# Restore all backed-up patches (verifies SHA-256 hashes automatically)
Restore-OrphanedPatch -BackupLocation D:\MspBackup -PassThru

# Restore only specific patch(es)
Restore-OrphanedPatch -BackupLocation D:\MspBackup -FileName '1a2b3c*.msp' -WhatIf
```

> **Tip**: Moving orphaned patches to a temporary backup location for a few weeks before deleting them is strongly recommended over piping directly to `Remove-Item`.

---

## Commands

| Command | Description | Docs |
| --- | --- | --- |
| `Get-MsiPatch` | Audits `%SystemRoot%\Installer` and returns an `MSIPatches.Summary` object. | [docs/Get-MsiPatch.md](docs/Get-MsiPatch.md) |
| `Get-OrphanedPatch` | Streams `[System.IO.FileInfo]` objects for orphaned `.msp` files. | [docs/Get-OrphanedPatch.md](docs/Get-OrphanedPatch.md) |
| `Move-OrphanedPatch` | Moves orphaned `.msp` files to a backup directory with SHA-256 manifest tracking. | [docs/Move-OrphanedPatch.md](docs/Move-OrphanedPatch.md) |
| `Restore-OrphanedPatch` | Verifies SHA-256 hashes and restores `.msp` files to `%SystemRoot%\Installer`. | [docs/Restore-OrphanedPatch.md](docs/Restore-OrphanedPatch.md) |

---

## Development & Testing

All unit tests run safely against `TestDrive:` mocks and do **not** require Administrator privileges or touch `C:\Windows\Installer`.

```powershell
# Install local Pester 5 + PSScriptAnalyzer into .tools/modules and run everything
.\build.ps1 -Bootstrap -Task All

# Run individual tasks
.\build.ps1 -Task Analyze
.\build.ps1 -Task Test
.\build.ps1 -Task Build
```

See [CONTRIBUTING.md](CONTRIBUTING.md) and [CHANGELOG.md](CHANGELOG.md) for details.

---

## License

MIT License — see [LICENSE](LICENSE). Originally created by [Mark Kerry](https://github.com/markkerry/MSIPatches).
