# MSIPatches

[![CI](https://github.com/kDylanHayes/MSIPatches/actions/workflows/ci.yml/badge.svg)](https://github.com/kDylanHayes/MSIPatches/actions/workflows/ci.yml)
[![PowerShell Gallery](https://img.shields.io/powershellgallery/v/MSIPatches?label=PowerShell%20Gallery)](https://www.powershellgallery.com/packages/MSIPatches)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207.4%2B-blue.svg)](https://learn.microsoft.com/powershell/)

Safely audit, back up, and restore orphaned Windows Installer (`.msp` and `.msi`) files from `C:\Windows\Installer` to reclaim disk space—**without breaking installed software**.

- **No Git or third-party modules required**: Uses built-in Windows Installer APIs (`msi.dll`) directly.
- **Works on any modern Windows machine**: Supports built-in **Windows PowerShell 5.1** and **PowerShell 7.4+** on Windows 10/11 and Windows Server.
- **Covers `.msp` patches and `.msi` packages**: Catches orphaned files left behind by Google Chrome, Microsoft Edge, Adobe Acrobat, Microsoft Office, SQL Server, Visual Studio, and enterprise MSI apps.
- **Safe by default**: Cross-checks both Windows Installer (`msi.dll`) and the Registry so active apps are never flagged, previews actions with `-WhatIf`, and writes SHA-256 checksums so backups can be verified and restored cleanly.

---

## Requirements

- **OS**: Windows 10 / 11 or Windows Server (x64 / ARM64)
- **PowerShell**: Windows PowerShell 5.1 (built into Windows) or PowerShell 7.4+
- **Privileges**: **Administrator** PowerShell session (*Right-click PowerShell → Run as Administrator*)

---

## Getting Started (No Git Required)

### Option 1: Fastest — Copy & Paste into Administrator PowerShell

Open **Windows PowerShell** (or **PowerShell 7**) **as Administrator** and run:

```powershell
# 1. Allow local scripts for this PowerShell window only (does not change system policy)
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force

# 2. Download, extract, and unblock MSIPatches straight from GitHub
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$zip  = "$env:TEMP\MSIPatches.zip"
$dest = "C:\Tools\MSIPatches"
Invoke-WebRequest -Uri "https://github.com/kDylanHayes/MSIPatches/archive/refs/heads/master.zip" -OutFile $zip
Expand-Archive -Path $zip -DestinationPath $dest -Force
Get-ChildItem -Path $dest -Recurse | Unblock-File

# 3. Import the module
Import-Module "$dest\MSIPatches-master\src\MSIPatches.psd1" -Force

# 4. Run a safe, read-only audit
Get-MsiPatch
```

---

### Option 2: Download ZIP from GitHub in Your Browser

1. Click the green **Code** button at the top of this GitHub page → **Download ZIP**.
2. Extract `MSIPatches-master.zip` to a folder (for example `C:\Tools\MSIPatches-master`).
   > **Tip:** Right-click the ZIP → **Properties** → check **Unblock** (if present) → **OK** before extracting, or run the `Unblock-File` command below.
3. Open **Windows PowerShell** (or **PowerShell 7**) **as Administrator**.
4. Navigate to the folder containing `src\`, unblock the downloaded files, allow scripts for this session, and import using `.\`:

```powershell
# Navigate to the extracted folder (if Windows nested it, cd into the inner MSIPatches-master folder)
cd "C:\Tools\MSIPatches-master"

# Remove Windows "downloaded from the internet" block & bypass execution policy for this window only
Get-ChildItem -Recurse | Unblock-File
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force

# Import using .\ (required for local files not in PSModulePath)
Import-Module .\src\MSIPatches.psd1 -Force
```

> **If you already `cd`'d into the `src` folder**, run `Import-Module .\MSIPatches.psd1 -Force` (note the leading `.\` — `Import-Module MSIPatches.psd1` without `.\` will fail).

---

### Option 3: Install Permanently (All PowerShell Sessions)

If you prefer to install from the PowerShell Gallery so `Get-MsiPatch` is always available without importing manually:

```powershell
# PowerShell 7+ (PSResourceGet)
Install-PSResource -Name MSIPatches -Scope CurrentUser

# Or Windows PowerShell 5.1 (PowerShellGet)
Install-Module -Name MSIPatches -Scope CurrentUser
```

Or install permanently offline from a downloaded ZIP by copying the contents of `src\` into `C:\Program Files\WindowsPowerShell\Modules\MSIPatches\` (after running `Unblock-File`).

---

## Step-by-Step Sysadmin Workflow

### Step 1: Audit `C:\Windows\Installer` (Read-Only)

Run a read-only scan to see how much space is in use and how much is orphaned:

```powershell
Get-MsiPatch
```

Example output:

```text
InstallerPath       : C:\Windows\Installer
FileType            : All
TotalPatchCount     : 180
TotalPatchSize      : 9.20 GB
InstalledPatchCount : 120
InstalledPatchSize  : 5.40 GB
OrphanedPatchCount  : 60
OrphanedPatchSize   : 3.80 GB
OrphanedMspCount    : 46
OrphanedMspSize     : 2.72 GB
OrphanedMsiCount    : 14
OrphanedMsiSize     : 1.08 GB
IncludeSuperseded   : False
```

> **Seeing `OrphanedPatchCount : 0` even though `C:\Windows\Installer` is huge?**
> By default, Windows keeps older *superseded* and *obsolete* `.msp` patches registered so patches can be uninstalled later. Run `Get-MsiPatch -IncludeSuperseded` to see how much space is held by superseded/obsolete `.msp` patches (active `.msi` product packages are always protected).

You can also filter to only `.msi` packages or only `.msp` patches:

```powershell
Get-MsiPatch -FileType Msi
Get-MsiPatch -FileType Msp
Get-MsiPatch -IncludeSuperseded
```

---

### Step 2: Inspect the Orphaned Files

List orphaned files before moving anything:

```powershell
# List all orphaned .msp and .msi files
Get-OrphanedPatch

# Show largest orphaned files first
Get-OrphanedPatch |
    Sort-Object Length -Descending |
    Format-Table Name, @{ Name = 'SizeMB'; Expression = { [math]::Round($_.Length / 1MB, 1) } }, LastWriteTime -AutoSize

# Filter to only .msi packages, only .msp patches, or include superseded .msp patches
Get-OrphanedPatch -FileType Msi
Get-OrphanedPatch -FileType Msp
Get-OrphanedPatch -IncludeSuperseded
```

---

### Step 3: Dry-Run Preview (`-WhatIf`)

Always preview what will be moved before touching `C:\Windows\Installer`:

```powershell
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -WhatIf
```

*(Change `D:\MspBackup` to any drive/folder with enough free space—an external drive, secondary volume, or network share.)*

---

### Step 4: Move Orphaned Files to a Backup Folder

Move orphaned files out of `C:\Windows\Installer` and automatically record SHA-256 hashes in `msipatches-manifest.json`:

```powershell
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -PassThru
```

To also move superseded/obsolete `.msp` patches:

```powershell
Get-OrphanedPatch -IncludeSuperseded | Move-OrphanedPatch -Destination D:\MspBackup -PassThru
```

> **Best Practice:** Keep the backup folder for 2–4 weeks (through a Patch Tuesday cycle). If all software updates, repairs, and uninstalls work normally, you can safely delete `D:\MspBackup`. Avoid piping directly to `Remove-Item`.

---

### Step 5: Restore If Ever Needed (Automatic SHA-256 Verification)

If an installer or repair ever asks for a moved `.msi`/`.msp` file, restore everything (or just specific files) back to `C:\Windows\Installer`:

```powershell
# Preview what would be restored
Restore-OrphanedPatch -BackupLocation D:\MspBackup -WhatIf

# Restore all backed-up files (verifies SHA-256 hashes automatically)
Restore-OrphanedPatch -BackupLocation D:\MspBackup -PassThru

# Restore only .msi files or specific filenames
Restore-OrphanedPatch -BackupLocation D:\MspBackup -FileType Msi -PassThru
Restore-OrphanedPatch -BackupLocation D:\MspBackup -FileName '1a2b3c*.msp' -PassThru
```

---

## Troubleshooting Common Errors

| Error / Prompt | Cause | Fix |
| --- | --- | --- |
| `MSIPatches.Format.ps1xml cannot be loaded. The file ... is not digitally signed. You cannot run this script on the current system.` | PowerShell's Execution Policy blocks unsigned scripts/format files downloaded from the internet. | Run both commands in your Admin PowerShell window before importing:<br>`Get-ChildItem -Recurse \| Unblock-File`<br>`Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force` |
| `Security warning: Run only scripts that you trust... Do you want to run MSIPatches.Format.ps1xml?` | Windows tagged the extracted GitHub ZIP files with Mark-of-the-Web. | Run `Get-ChildItem -Recurse \| Unblock-File` inside the extracted `MSIPatches-master` folder, then re-run `Import-Module`. |
| `The specified module 'MSIPatches.psd1' was not loaded because no valid module file was found` | `Import-Module` needs a path prefix (`.\`) for local `.psd1` files not installed in `$env:PSModulePath`. | Run `Import-Module .\src\MSIPatches.psd1 -Force` (from the repo root) or `Import-Module .\MSIPatches.psd1 -Force` (from inside `src\`). |
| `This command requires an elevated (Administrator) PowerShell session` | PowerShell was opened as a standard user. | Close the window, right-click **Windows PowerShell** (or **PowerShell**), and select **Run as Administrator**. |
| `OrphanedPatchCount : 0` on a large `C:\Windows\Installer` folder | All cached files are still registered with Windows Installer, or space is held by superseded `.msp` patches. | Run `Get-MsiPatch -IncludeSuperseded` to check superseded/obsolete `.msp` patches. |

---

## Automation, RMM & Intune Examples

All commands are non-interactive (no `Read-Host` prompts) and return structured objects with exact byte counts for monitoring or remediation scripts:

```powershell
# Export machine-readable audit metrics (bytes + .msp/.msi breakdown) as JSON
Get-MsiPatch | ConvertTo-Json

# Compact table view
Get-MsiPatch | Format-Table

# Non-interactive cleanup in an RMM / Scheduled Task script
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -Confirm:$false -PassThru
```

---

## Command Reference

| Command | Description | Docs |
| --- | --- | --- |
| `Get-MsiPatch` | Audits `%SystemRoot%\Installer` (`.msp` and `.msi`) and returns an `MSIPatches.Summary` object. | [docs/Get-MsiPatch.md](docs/Get-MsiPatch.md) |
| `Get-OrphanedPatch` | Streams `[System.IO.FileInfo]` objects for orphaned `.msp` and `.msi` files. | [docs/Get-OrphanedPatch.md](docs/Get-OrphanedPatch.md) |
| `Move-OrphanedPatch` | Moves orphaned `.msp` and `.msi` files to a backup directory with SHA-256 manifest tracking. | [docs/Move-OrphanedPatch.md](docs/Move-OrphanedPatch.md) |
| `Restore-OrphanedPatch` | Verifies SHA-256 hashes and restores `.msp` and `.msi` files to `%SystemRoot%\Installer`. | [docs/Restore-OrphanedPatch.md](docs/Restore-OrphanedPatch.md) |

---

## How Safety Detection Works

- **Native Win32 `msi.dll` queries**: Calls `MsiEnumPatchesExW` / `MsiGetPatchInfoExW` (for `.msp` patches) and `MsiEnumProductsExW` / `MsiGetProductInfoExW` (for `.msi` products) across all install contexts (`Machine`, `UserManaged`, `UserUnmanaged`) and all users (`s-1-1-0`).
- **Registry cross-check**: Unions native API results with `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\UserData\*\Patches\*` and `UserData\*\Products\*\InstallProperties` (`LocalPackage`) so active or referenced packages are never misclassified.
- **Hidden/system file & path safety**: Resolves `%SystemRoot%\Installer` dynamically, scans hidden/system files (`-Force`), uses case-insensitive lookups, uses `-LiteralPath`, and refuses to overwrite existing files or move non-`.msp`/`.msi` files unless `-Force` is explicitly specified.

---

<details>
<summary><strong>For Developers & Contributors (Git, Pester Tests, Build Pipeline)</strong></summary>

```powershell
git clone https://github.com/kDylanHayes/MSIPatches.git
cd MSIPatches

# Install local Pester + PSScriptAnalyzer into .tools/modules and run Clean, Analyze, Test, Build
.\build.ps1 -Bootstrap -Task All

# Run individual tasks
.\build.ps1 -Task Analyze
.\build.ps1 -Task Test
.\build.ps1 -Task Build
```

All unit tests run safely against `TestDrive:` mocks and do not require Administrator privileges or touch `C:\Windows\Installer`. See [CONTRIBUTING.md](CONTRIBUTING.md) and [CHANGELOG.md](CHANGELOG.md) for details.

</details>

---

## License

MIT License — see [LICENSE](LICENSE). Originally created by [Mark Kerry](https://github.com/markkerry/MSIPatches).
