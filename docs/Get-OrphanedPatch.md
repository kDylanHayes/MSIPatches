---
external help file: MSIPatches-help.xml
Module Name: MSIPatches
online version: https://github.com/kDylanHayes/MSIPatches/blob/master/docs/Get-OrphanedPatch.md
schema: 2.0.0
---

# Get-OrphanedPatch

## SYNOPSIS
Lists orphaned `.msp` and `.msi` files in the Windows Installer cache.

## SYNTAX

```powershell
Get-OrphanedPatch [-FileType <String>] [-IncludeSuperseded] [<CommonParameters>]
```

## DESCRIPTION
Scans `%SystemRoot%\Installer` and emits `[System.IO.FileInfo]` objects for `.msp` patch files and `.msi` product packages that are not registered with Windows Installer. Output objects can be piped directly to `Move-OrphanedPatch`, `Measure-Object`, or `Remove-Item`.

## EXAMPLES

### Example 1: List all orphaned `.msp` and `.msi` files
```powershell
Get-OrphanedPatch
```

Lists all unregistered `.msp` and `.msi` files in `%SystemRoot%\Installer`.

### Example 2: List only orphaned `.msi` files
```powershell
Get-OrphanedPatch -FileType Msi
```

Lists only unregistered `.msi` product packages in `%SystemRoot%\Installer`.

### Example 3: Preview moving orphaned files to backup
```powershell
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -WhatIf
```

Previews moving all orphaned `.msp` and `.msi` files to `D:\MspBackup` without modifying the filesystem.

### Example 4: Calculate total orphaned byte size
```powershell
Get-OrphanedPatch | Measure-Object -Property Length -Sum
```

Calculates the exact total byte size of all orphaned installer cache files.

## PARAMETERS

### -FileType
Controls which Windows Installer cache file types are returned: `All` (`.msp` and `.msi`, default), `Msp` (`.msp` patches only), or `Msi` (`.msi` packages only).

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
When specified, only actively `Applied` `.msp` patches are treated as registered; `Superseded` and `Obsolete` `.msp` patches are also emitted as orphaned. Active `.msi` packages are always preserved.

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
