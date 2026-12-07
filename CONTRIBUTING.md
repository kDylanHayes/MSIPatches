# Contributing to MSIPatches

Contributions are welcome! Please follow the guidelines below to keep the module safe, reliable, and compatible across PowerShell 7.4+ and Windows PowerShell 5.1.

## Development Setup

1. Clone the repository and open a PowerShell 7.4+ or Windows PowerShell 5.1 prompt on Windows.
2. Run the bootstrap build to install local copies of Pester 5 and PSScriptAnalyzer into `.tools/modules`:

   ```powershell
   .\build.ps1 -Bootstrap -Task All
   ```

## Coding Standards

- All code in `src/` and `build.ps1` must pass `PSScriptAnalyzer` with zero warnings or errors using `PSScriptAnalyzerSettings.psd1`.
- Maintain dual compatibility with **Windows PowerShell 5.1** and **PowerShell 7.4+** (avoid PS 7-only syntax like `??` or ternary `?:`, and keep embedded C# compatible with .NET Framework 4.8 + .NET 8+).
- Never touch the real `C:\Windows\Installer` directory in automated tests—use Pester 5 mocks and `TestDrive:`.
- Any state-changing command must implement `SupportsShouldProcess = $true` and honor `-WhatIf` and `-Confirm`.
- Update `docs/` and `CHANGELOG.md` whenever public parameters or behavior change.

## Pull Requests

- Run `.\build.ps1 -Task All` locally before opening a PR.
- Ensure CI passes on both PowerShell 7+ and Windows PowerShell 5.1 runners.
