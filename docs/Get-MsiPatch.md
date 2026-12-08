---
external help file: MSIPatches-help.xml
Module Name: MSIPatches
online version: https://github.com/kDylanHayes/MSIPatches/blob/master/docs/Get-MsiPatch.md
schema: 2.0.0
---

# Get-MsiPatch

## SYNOPSIS
Audits the Windows Installer cache and summarizes installed versus orphaned `.msp` and `.msi` files.

## SYNTAX

```powershell
Get-MsiPatch [-FileType <String>] [-IncludeSuperseded] [<CommonParameters>]
```

## DESCRIPTION
Scans `%SystemRoot%\Installer` in a single pass and compares cached `.msp` patch files and `.msi` product packages against Windows Installer registrations via the native `msi.dll` Win32 API (`MsiEnumPatchesExW` / `MsiGetPatchInfoExW` and `MsiEnumProductsExW` / `MsiGetProductInfoExW`) across all install contexts and users.

By default, both `.msp` patches and `.msi` product packages (covering applications such as Google Chrome, Microsoft Edge, Adobe Acrobat, Microsoft Office, and SQL Server) are audited. All registered patch states (`Applied`, `Superseded`, and `Obsolete`) plus Windows Installer `UserData\*\Patches\*` and `UserData\*\Products\*\InstallProperties` registry references are treated as registered to maximize safety. Pass `-IncludeSuperseded` to classify superseded and obsolete `.msp` patches as orphaned/reclaimable, or pass `-FileType` (`All`, `Msp`, `Msi`) to filter the scan.

## EXAMPLES

### Example 1: Display combined `.msp` and `.msi` summary
```powershell
Get-MsiPatch
```

Displays a summary of total, installed, and orphaned `.msp` and `.msi` files and their sizes.

### Example 2: Audit only `.msi` product packages
```powershell
Get-MsiPatch -FileType Msi
```

Audits only cached `.msi` product packages in `%SystemRoot%\Installer`.

### Example 3: Display compact table output
```powershell
Get-MsiPatch | Format-Table
```

Displays the summary in a table layout.

### Example 4: Export exact byte metrics as JSON
```powershell
Get-MsiPatch -IncludeSuperseded | ConvertTo-Json
```

Outputs the `MSIPatches.Summary` object including exact byte counts and `.msp`/`.msi` breakdowns for telemetry or remediation scripts.

## PARAMETERS

### -FileType
Controls which Windows Installer cache file types are audited: `All` (`.msp` and `.msi`, default), `Msp` (`.msp` patches only), or `Msi` (`.msi` packages only).

```yaml
Type: String
Parameter Sets: (All)
Aliases:
Accepted values: All, Msp, Msi

Required: False
Position: Named
Default value: All
Accept pipeline input: False
Accept wildcard characters: False
```

### -IncludeSuperseded
When specified, only actively `Applied` `.msp` patches are treated as installed; `Superseded` and `Obsolete` `.msp` patches are included in the orphaned count and size. Active `.msi` packages are always preserved.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: `-Debug`, `-ErrorAction`, `-ErrorVariable`, `-InformationAction`, `-InformationVariable`, `-OutVariable`, `-OutBuffer`, `-PipelineVariable`, `-Verbose`, `-WarningAction`, and `-WarningVariable`.

## INPUTS

### None

## OUTPUTS

### MSIPatches.Summary

## NOTES
Requires Windows and an elevated (Administrator) PowerShell session. Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).

## RELATED LINKS

[Get-OrphanedPatch](Get-OrphanedPatch.md)
[Move-OrphanedPatch](Move-OrphanedPatch.md)
[Restore-OrphanedPatch](Restore-OrphanedPatch.md)
