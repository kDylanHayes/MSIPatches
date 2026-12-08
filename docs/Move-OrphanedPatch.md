---
external help file: MSIPatches-help.xml
Module Name: MSIPatches
online version: https://github.com/kDylanHayes/MSIPatches/blob/master/docs/Move-OrphanedPatch.md
schema: 2.0.0
---

# Move-OrphanedPatch

## SYNOPSIS
Safely moves orphaned `.msp` and `.msi` installer cache files to a backup directory with SHA-256 manifest tracking.

## SYNTAX

```powershell
Move-OrphanedPatch -Item <FileInfo> [-Destination] <String> [-Force] [-SkipManifest] [-PassThru] [-WhatIf]
 [-Confirm] [<CommonParameters>]
```

## DESCRIPTION
Accepts `[System.IO.FileInfo]` objects via the pipeline (typically from `Get-OrphanedPatch`) and moves each `.msp` or `.msi` file to the specified backup directory.

Automatically creates the destination directory when missing, honors `-WhatIf` and `-Confirm`, protects against overwriting existing backup files or moving unsupported file extensions (anything other than `.msp` or `.msi`) unless `-Force` is specified, and records SHA-256 hashes in `msipatches-manifest.json` so `Restore-OrphanedPatch` can verify integrity before restoring.

## EXAMPLES

### Example 1: Move all orphaned `.msp` and `.msi` files to a backup folder
```powershell
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup
```

Moves all orphaned `.msp` and `.msi` files to `D:\MspBackup` and writes `msipatches-manifest.json`.

### Example 2: Dry-run preview
```powershell
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -WhatIf
```

Previews which files would be moved without modifying the filesystem.

### Example 3: Move with structured output
```powershell
Get-OrphanedPatch | Move-OrphanedPatch -Destination D:\MspBackup -PassThru
```

Moves orphaned patches and outputs `MSIPatches.MoveResult` objects.

## PARAMETERS

### -Destination
Backup directory path where orphaned `.msp` and `.msi` files will be moved. Created automatically if it does not exist.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: True
Position: 0
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Force
Overwrites existing files in the destination directory and permits moving unsupported file extensions when explicitly passed.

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

### -Item
The `.msp` or `.msi` file to move. Accepts pipeline input by value or property name (`FullName`, `Path`, `LiteralPath`).

```yaml
Type: FileInfo
Parameter Sets: (All)
Aliases: FullName, Path, LiteralPath

Required: True
Position: Named
Default value: None
Accept pipeline input: True (ByPropertyName, ByValue)
Accept wildcard characters: False
```

### -PassThru
Outputs a structured `MSIPatches.MoveResult` object for each moved patch.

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

### -SkipManifest
Skips computing SHA-256 hashes and updating `msipatches-manifest.json`.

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

### -Confirm
Prompts you for confirmation before running the cmdlet.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases: cf

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -WhatIf
Shows what would happen if the cmdlet runs. The cmdlet is not run.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases: wi

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters
This cmdlet supports the common parameters: `-Debug`, `-ErrorAction`, `-ErrorVariable`, `-InformationAction`, `-InformationVariable`, `-OutVariable`, `-OutBuffer`, `-PipelineVariable`, `-Verbose`, `-WarningAction`, and `-WarningVariable`.

## INPUTS

### System.IO.FileInfo

## OUTPUTS

### MSIPatches.MoveResult

## NOTES
Requires Windows and an elevated (Administrator) PowerShell session. Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).

## RELATED LINKS

[Get-MsiPatch](Get-MsiPatch.md)
[Get-OrphanedPatch](Get-OrphanedPatch.md)
[Restore-OrphanedPatch](Restore-OrphanedPatch.md)
