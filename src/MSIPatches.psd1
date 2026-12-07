@{
    # Script module or binary module file associated with this manifest.
    RootModule           = 'MSIPatches.psm1'

    # Version number of this module.
    ModuleVersion        = '2.0.0'

    # Supported PSEditions
    CompatiblePSEditions = @('Core', 'Desktop')

    # ID used to uniquely identify this module
    GUID                 = '9032af8d-9799-4820-8504-709942f09862'

    # Author of this module
    Author               = 'Mark Kerry'

    # Company or vendor of this module
    CompanyName          = 'Community'

    # Copyright statement for this module
    Copyright            = '(c) 2018-2027 Mark Kerry and contributors. MIT License.'

    # Description of the functionality provided by this module
    Description          = 'Safely audit, detect, back up, and restore orphaned Windows Installer (.msp) patches using native msi.dll APIs with SHA-256 manifest verification.'

    # Minimum version of the PowerShell engine required by this module
    PowerShellVersion    = '5.1'

    # Format files (.ps1xml) to be loaded when importing this module
    FormatsToProcess     = @('MSIPatches.Format.ps1xml')

    # Functions to export from this module
    FunctionsToExport    = @(
        'Get-MsiPatch'
        'Get-OrphanedPatch'
        'Move-OrphanedPatch'
        'Restore-OrphanedPatch'
    )

    # Cmdlets to export from this module
    CmdletsToExport      = @()

    # Variables to export from this module
    VariablesToExport    = @()

    # Aliases to export from this module
    AliasesToExport      = @()

    # Private data to pass to the module specified in RootModule
    PrivateData          = @{
        PSData = @{
            Tags         = @(
                'Windows'
                'MSI'
                'MSP'
                'Patches'
                'WindowsInstaller'
                'DiskSpace'
                'Cleanup'
                'PSEdition_Core'
                'PSEdition_Desktop'
            )
            LicenseUri   = 'https://github.com/kDylanHayes/MSIPatches/blob/master/LICENSE'
            ProjectUri   = 'https://github.com/kDylanHayes/MSIPatches'
            ReleaseNotes = 'v2.0.0: Native msi.dll P/Invoke engine (zero external dependencies), PowerShell 7.4+ and 5.1 dual support, case-insensitive O(N) scanning, structured objects with Format.ps1xml views, and SHA-256 JSON backup/restore manifests.'
        }
    }
}
