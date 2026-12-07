# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-12-07

### Added
- Native Win32 `msi.dll` P/Invoke engine (`MsiEnumPatchesExW` and `MsiGetPatchInfoExW`) querying all install contexts (`Machine`, `UserManaged`, `UserUnmanaged`) and all users (`s-1-1-0`).
- Cross-check against `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\UserData\*\Patches\*` registry keys to guard against false-positive orphan detection.
- Full dual-edition compatibility for **PowerShell 7.4+ (Core)** and **Windows PowerShell 5.1 (Desktop)**.
- Optional `-IncludeSuperseded` switch on `Get-MsiPatch` and `Get-OrphanedPatch`.
- JSON backup manifest (`msipatches-manifest.json`) with SHA-256 hashes written atomically by `Move-OrphanedPatch` and verified before restore by `Restore-OrphanedPatch`.
- `-Force`, `-PassThru`, `-SkipManifest` on `Move-OrphanedPatch`, and `-FileName`, `-Force`, `-SkipHashVerification`, `-PassThru` on `Restore-OrphanedPatch`.
- Numeric `*SizeBytes` properties on `MSIPatches.Summary` alongside custom views in `MSIPatches.Format.ps1xml`.
- Modern `src/` module layout, `build.ps1` pipeline, `PSScriptAnalyzerSettings.psd1`, Pester 5 mocked unit/interop test suite, and GitHub Actions CI/Release workflows.

### Changed
- Minimum supported PowerShell version raised from 3.0 to 5.1 (Desktop) / 7.4+ (Core).
- Replaced hardcoded `C:\Windows\Installer` with dynamic `%SystemRoot%\Installer` resolution.
- Replaced O(N²) directory rescanning with single-pass O(N) enumeration including Hidden/System files (`-Force`).
- Replaced interactive `Read-Host` prompts and bare `break` statements with proper `ShouldProcess` and typed terminating/non-terminating `ErrorRecord` objects.
- Replaced `-Path` with `-LiteralPath` in filesystem operations to handle wildcard characters safely.

### Removed
- External dependency on the legacy `MSI` (`psmsi`) module.
- Legacy AppVeyor CI configuration (`appveyor.yml`) and Pester 3 test scripts.

### Fixed
- Case-sensitive `.Contains()` bug that could misclassify installed patches as orphaned when `LocalPackage` casing differed from the filename on disk.
- Progress bar remaining stuck at 66% after `Get-MsiPatch` completed.
- Hardcoded `-Verbose` on internal `Move-Item` calls.

## [1.0.22] - 2018-02-23
- Last v1.x release based on Windows PowerShell 3.0+ and the external `MSI` module.
