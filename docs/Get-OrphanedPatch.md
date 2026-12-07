---
external help file: MSIPatches-help.xml
Module Name: MSIPatches
online version: https://github.com/kDylanHayes/MSIPatches/blob/master/docs/Get-OrphanedPatch.md
schema: 2.0.0
---

# Get-OrphanedPatch

## SYNOPSIS
Lists orphaned `.msp` patch files in the Windows Installer cache.

## SYNTAX

```powershell
Get-OrphanedPatch [-IncludeSuperseded] [<CommonParameters>]
```

## DESCRIPTION
Scans `%SystemRoot%\Installer` and emits `[System.IO.FileInfo]` objects for `.msp` files that are not registered with Windows Installer. Output objects can be piped directly to `Move-OrphanedPatch`, `Measure-Object`, or `Remove-Item`.

## EXAMPLES

### Example 1: List orphaned patches
```powershell
Get-OrphanedPatch
```

Lists all unregistered `.msp` files in `%SystemRoot%\Installer`.

### Example 2: Preview moving orphaned patches to backup
```powershell
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -WhatIf
```

Previews moving all orphaned `.msp` files to `D:\MspBackup` without modifying the filesystem.

### Example 3: Calculate total orphaned byte size
```powershell
Get-OrphanedPatch | Measure-Object -Property Length -Sum
```

Calculates the exact total byte size of all orphaned patches.

## PARAMETERS

### -IncludeSuperseded
When specified, only actively `Applied` patches are treated as registered; `Superseded` and `Obsolete` patches are also emitted as orphaned.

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

### System.IO.FileInfo

## NOTES
Requires Windows and an elevated (Administrator) PowerShell session. Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).

## RELATED LINKS

[Get-MsiPatch](Get-MsiPatch.md)
[Move-OrphanedPatch](Move-OrphanedPatch.md)
[Restore-OrphanedPatch](Restore-OrphanedPatch.md)
