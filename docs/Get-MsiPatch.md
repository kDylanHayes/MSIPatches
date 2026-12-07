---
external help file: MSIPatches-help.xml
Module Name: MSIPatches
online version: https://github.com/kDylanHayes/MSIPatches/blob/master/docs/Get-MsiPatch.md
schema: 2.0.0
---

# Get-MsiPatch

## SYNOPSIS
Audits the Windows Installer cache and summarizes installed versus orphaned `.msp` patch files.

## SYNTAX

```powershell
Get-MsiPatch [-IncludeSuperseded] [<CommonParameters>]
```

## DESCRIPTION
Scans `%SystemRoot%\Installer` in a single pass and compares each `.msp` file against patches registered with Windows Installer via the native `msi.dll` Win32 API (`MsiEnumPatchesExW` and `MsiGetPatchInfoExW`) across all install contexts and users.

By default, all registered patch states (`Applied`, `Superseded`, and `Obsolete`) plus Windows Installer `UserData\*\Patches\*` registry references are treated as registered to maximize safety. Pass `-IncludeSuperseded` to classify superseded and obsolete patches as orphaned/reclaimable.

## EXAMPLES

### Example 1: Display patch summary
```powershell
Get-MsiPatch
```

Displays a summary of total, installed, and orphaned `.msp` patches and their sizes.

### Example 2: Display compact table output
```powershell
Get-MsiPatch | Format-Table
```

Displays the summary in a table layout.

### Example 3: Export exact byte metrics as JSON
```powershell
Get-MsiPatch -IncludeSuperseded | ConvertTo-Json
```

Outputs the `MSIPatches.Summary` object including exact byte counts for telemetry or remediation scripts.

## PARAMETERS

### -IncludeSuperseded
When specified, only actively `Applied` patches are treated as installed; `Superseded` and `Obsolete` patches are included in the orphaned count and size.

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
