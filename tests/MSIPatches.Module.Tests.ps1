BeforeAll {
    $script:ProjectRoot = Split-Path -Path $PSScriptRoot -Parent
    $script:SourceRoot = Join-Path -Path $script:ProjectRoot -ChildPath 'src'
    $script:ManifestPath = Join-Path -Path $script:SourceRoot -ChildPath 'MSIPatches.psd1'
    $script:FormatPath = Join-Path -Path $script:SourceRoot -ChildPath 'MSIPatches.Format.ps1xml'

    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

AfterAll {
    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
}

Describe 'MSIPatches Module Structure and Manifest' {
    It 'Passes Test-ModuleManifest validation' {
        $manifest = Test-ModuleManifest -Path $script:ManifestPath -ErrorAction Stop
        $manifest | Should -Not -BeNullOrEmpty
        $manifest.Version | Should -Be ([version]'2.1.0')
        $manifest.GUID | Should -Be ([guid]'9032af8d-9799-4820-8504-709942f09862')
    }

    It 'Declares dual Core and Desktop PSEdition compatibility with zero external module dependencies' {
        $manifest = Test-ModuleManifest -Path $script:ManifestPath -ErrorAction Stop
        $manifest.CompatiblePSEditions | Should -Contain 'Core'
        $manifest.CompatiblePSEditions | Should -Contain 'Desktop'
        $manifest.RequiredModules.Count | Should -Be 0
    }

    It 'Exports exactly the four expected public functions' {
        $exported = (Get-Command -Module 'MSIPatches' -CommandType Function).Name | Sort-Object
        $expected = @(
            'Get-MsiPatch'
            'Get-OrphanedPatch'
            'Move-OrphanedPatch'
            'Restore-OrphanedPatch'
        ) | Sort-Object

        $exported | Should -Be $expected
    }

    It 'Contains a valid Format.ps1xml file defining custom views' {
        Test-Path -LiteralPath $script:FormatPath -PathType Leaf | Should -BeTrue
        [xml]$xml = Get-Content -LiteralPath $script:FormatPath -Raw
        $viewNames = @($xml.Configuration.ViewDefinitions.View.Name)
        $viewNames | Should -Contain 'MSIPatches.Summary.List'
        $viewNames | Should -Contain 'MSIPatches.Summary.Table'
        $viewNames | Should -Contain 'MSIPatches.MoveResult.Table'
        $viewNames | Should -Contain 'MSIPatches.RestoreResult.Table'
    }

    It 'Includes the en-US about_MSIPatches help topic' {
        $aboutPath = Join-Path -Path $script:SourceRoot -ChildPath 'en-US\about_MSIPatches.help.txt'
        Test-Path -LiteralPath $aboutPath -PathType Leaf | Should -BeTrue
        $content = Get-Content -LiteralPath $aboutPath -Raw
        $content | Should -Match 'about_MSIPatches'
    }
}

Describe 'Comment-Based Help Completeness' {
    $commands = @(
        'Get-MsiPatch'
        'Get-OrphanedPatch'
        'Move-OrphanedPatch'
        'Restore-OrphanedPatch'
    )

    It 'Provides complete synopsis, description, and examples for <_>' -ForEach $commands {
        $help = Get-Help -Name $_ -Full
        $help.Synopsis | Should -Not -BeNullOrEmpty
        $help.Description | Should -Not -BeNullOrEmpty
        $help.Examples.Example.Count | Should -BeGreaterOrEqual 2
    }
}
