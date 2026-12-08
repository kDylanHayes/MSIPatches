---
external help file: MSIPatches-help.xml
Module Name: MSIPatches
online version: https://github.com/kDylanHayes/MSIPatches/blob/master/docs/Restore-OrphanedPatch.md
schema: 2.0.0
---

# Restore-OrphanedPatch

## SYNOPSIS
Restores previously backed up `.msp` and `.msi` files back to the Windows Installer cache.

## SYNTAX

```powershell
Restore-OrphanedPatch [-BackupLocation] <String> [-FileType <String>] [-FileName <String[]>] [-Force]
 [-SkipHashVerification] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION
Moves backed up `.msp` and `.msi` files from the specified backup directory back into `%SystemRoot%\Installer`.

When `msipatches-manifest.json` is present in the backup directory, each file's SHA-256 hash is verified prior to restoration to detect corruption or tampering (unless `-SkipHashVerification` is passed). Existing files in `%SystemRoot%\Installer` are not overwritten unless `-Force` is specified.

## EXAMPLES

### Example 1: Restore all backed up `.msp` and `.msi` files
```powershell
Restore-OrphanedPatch -BackupLocation D:\MspBackup
```

Verifies SHA-256 hashes (when a manifest exists) and moves all `.msp` and `.msi` files back into `%SystemRoot%\Installer`.

### Example 2: Restore only `.msi` files with wildcard filter
```powershell
Restore-OrphanedPatch -BackupLocation D:\MspBackup -FileType Msi -PassThru
```

Restores backed up `.msi` files and returns `MSIPatches.RestoreResult` records.

### Example 3: Preview restoration without moving files
```powershell
Restore-OrphanedPatch -BackupLocation D:\MspBackup -WhatIf
```

Shows which files would be restored without modifying the filesystem.

## PARAMETERS

### -BackupLocation
Directory containing the backed up `.msp` and/or `.msi` files.

```yaml
Type: String
Parameter Sets: (All)
Aliases: Path, LiteralPath

Required: True
Position: 0
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -FileType
Controls which backed up file types are restored: `All` (`.msp` and `.msi`, default), `Msp` (`.msp` patches only), or `Msi` (`.msi` packages only).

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

### -FileName
Optional filename filter(s) (supporting wildcards) to restore only specific `.msp` or `.msi` files.

```yaml
Type: String[]
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: True
```

### -Force
Overwrites existing `.msp` or `.msi` files in `%SystemRoot%\Installer` if a file with the same name already exists.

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

### -PassThru
Outputs a structured `MSIPatches.RestoreResult` object for each restored patch.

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

### -SkipHashVerification
Skips SHA-256 verification against `msipatches-manifest.json` before restoring files.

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

### None

## OUTPUTS

### MSIPatches.RestoreResult

## NOTES
Requires Windows and an elevated (Administrator) PowerShell session. Compatible with PowerShell 7.4+ (Core) and Windows PowerShell 5.1 (Desktop).

## RELATED LINKS

[Get-MsiPatch](Get-MsiPatch.md)
[Get-OrphanedPatch](Get-OrphanedPatch.md)
[Move-OrphanedPatch](Move-OrphanedPatch.md)
