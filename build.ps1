<#
.SYNOPSIS
    Build, lint, test, and package script for the MSIPatches PowerShell module.
.PARAMETER Task
    One or more build tasks to execute: Clean, Analyze, Test, Build, All.
.PARAMETER Bootstrap
    Installs required build/test modules (Pester 5+, PSScriptAnalyzer) into .tools/modules via PSResourceGet.
.EXAMPLE
    .\build.ps1 -Task All
.EXAMPLE
    .\build.ps1 -Task Analyze, Test
#>
[CmdletBinding()]
param(
    [ValidateSet('Clean', 'Analyze', 'Test', 'Build', 'All')]
    [string[]]$Task = @('All'),

    [switch]$Bootstrap
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$projectRoot = $PSScriptRoot
$srcRoot = Join-Path -Path $projectRoot -ChildPath 'src'
$testsRoot = Join-Path -Path $projectRoot -ChildPath 'tests'
$outputRoot = Join-Path -Path $projectRoot -ChildPath 'output'
$toolsModules = Join-Path -Path $projectRoot -ChildPath '.tools\modules'
$analyzerSettings = Join-Path -Path $projectRoot -ChildPath 'PSScriptAnalyzerSettings.psd1'

if (Test-Path -LiteralPath $toolsModules -PathType Container) {
    $pathSep = [System.IO.Path]::PathSeparator
    if (($env:PSModulePath -split [regex]::Escape($pathSep)) -notcontains $toolsModules) {
        $env:PSModulePath = "$toolsModules$pathSep$env:PSModulePath"
    }
}

function Install-BuildDependency {
    [CmdletBinding()]
    param()

    if (-not (Test-Path -LiteralPath $toolsModules -PathType Container)) {
        New-Item -Path $toolsModules -ItemType Directory -Force | Out-Null
    }

    $pathSep = [System.IO.Path]::PathSeparator
    if (($env:PSModulePath -split [regex]::Escape($pathSep)) -notcontains $toolsModules) {
        $env:PSModulePath = "$toolsModules$pathSep$env:PSModulePath"
    }

    $required = @(
        @{ Name = 'Pester'; MinVersion = [version]'5.5.0' }
        @{ Name = 'PSScriptAnalyzer'; MinVersion = [version]'1.22.0' }
    )

    foreach ($dep in $required) {
        $existing = Get-Module -Name $dep.Name -ListAvailable |
            Where-Object { $_.Version -ge $dep.MinVersion } |
            Sort-Object -Property Version -Descending |
            Select-Object -First 1

        if ($null -eq $existing) {
            Write-Output "Installing $($dep.Name) (>= $($dep.MinVersion)) into $toolsModules..."
            if (Get-Command -Name 'Save-PSResource' -ErrorAction SilentlyContinue) {
                Save-PSResource -Name $dep.Name -Path $toolsModules -TrustRepository -Quiet -ErrorAction Stop
            }
            else {
                Save-Module -Name $dep.Name -Path $toolsModules -MinimumVersion $dep.MinVersion -Force -ErrorAction Stop
            }
        }
    }
}

function Invoke-CleanTask {
    [CmdletBinding()]
    param()

    Write-Output '==> [Clean] Removing build artifacts...'
    if (Test-Path -LiteralPath $outputRoot) {
        Remove-Item -LiteralPath $outputRoot -Recurse -Force
    }
}

function Invoke-AnalyzeTask {
    [CmdletBinding()]
    param()

    Write-Output '==> [Analyze] Running PSScriptAnalyzer...'
    Import-Module -Name 'PSScriptAnalyzer' -MinimumVersion '1.21.0' -ErrorAction Stop

    $targets = @(
        $srcRoot
        (Join-Path -Path $projectRoot -ChildPath 'build.ps1')
    )

    $findings = [System.Collections.Generic.List[object]]::new()
    foreach ($target in $targets) {
        $results = @(Invoke-ScriptAnalyzer -Path $target -Recurse -Settings $analyzerSettings)
        foreach ($item in $results) {
            $findings.Add($item)
        }
    }

    if ($findings.Count -gt 0) {
        $findings | Format-Table -Property Severity, RuleName, ScriptName, Line, Message -AutoSize | Out-String | Write-Output
        throw "PSScriptAnalyzer reported $($findings.Count) issue(s)."
    }

    Write-Output '    PSScriptAnalyzer passed with 0 issues.'
}

function Invoke-TestTask {
    [CmdletBinding()]
    param()

    Write-Output '==> [Test] Running Pester test suite...'
    Import-Module -Name 'Pester' -MinimumVersion '5.0.0' -ErrorAction Stop

    if (-not (Test-Path -LiteralPath $outputRoot -PathType Container)) {
        New-Item -Path $outputRoot -ItemType Directory -Force | Out-Null
    }

    $cimAvailable = $true
    try {
        $null = Get-CimInstance -ClassName 'Win32_OperatingSystem' -ErrorAction Stop
    }
    catch {
        $cimAvailable = $false
        Write-Verbose 'CIM/WMI unavailable in current host; skipping XML test report export.'
    }

    $config = New-PesterConfiguration
    $config.Run.Path = $testsRoot
    $config.Run.Exit = $false
    $config.Run.PassThru = $true
    $config.TestRegistry.Enabled = $false
    $config.Output.Verbosity = 'Detailed'
    $config.TestResult.Enabled = $cimAvailable
    $config.TestResult.OutputFormat = 'JUnitXml'
    $config.TestResult.OutputPath = Join-Path -Path $outputRoot -ChildPath 'test-results.xml'
    $config.CodeCoverage.Enabled = $true
    $config.CodeCoverage.Path = @(
        (Join-Path -Path $srcRoot -ChildPath 'Private\*.ps1')
        (Join-Path -Path $srcRoot -ChildPath 'Public\*.ps1')
    )
    $config.CodeCoverage.OutputFormat = 'JaCoCo'
    $config.CodeCoverage.OutputPath = Join-Path -Path $outputRoot -ChildPath 'coverage.xml'

    $result = Invoke-Pester -Configuration $config
    if ($result.FailedCount -gt 0) {
        throw "Pester reported $($result.FailedCount) failed test(s)."
    }

    Write-Output "    Pester passed: $($result.PassedCount) passed, $($result.SkippedCount) skipped."
}

function Invoke-BuildTask {
    [CmdletBinding()]
    param()

    Write-Output '==> [Build] Compiling MSIPatches release module...'
    $manifestData = Import-PowerShellDataFile -Path (Join-Path -Path $srcRoot -ChildPath 'MSIPatches.psd1')
    $version = $manifestData.ModuleVersion
    $moduleOutputDir = Join-Path -Path $outputRoot -ChildPath "MSIPatches\$version"

    if (Test-Path -LiteralPath $moduleOutputDir) {
        Remove-Item -LiteralPath $moduleOutputDir -Recurse -Force
    }
    New-Item -Path $moduleOutputDir -ItemType Directory -Force | Out-Null

    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine('# Compiled MSIPatches module - generated by build.ps1')
    [void]$sb.AppendLine('Set-StrictMode -Version Latest')
    [void]$sb.AppendLine('')

    $privateFiles = @(Get-ChildItem -LiteralPath (Join-Path -Path $srcRoot -ChildPath 'Private') -Filter '*.ps1' -File | Sort-Object -Property Name)
    $publicFiles = @(Get-ChildItem -LiteralPath (Join-Path -Path $srcRoot -ChildPath 'Public') -Filter '*.ps1' -File | Sort-Object -Property Name)

    foreach ($file in @($privateFiles + $publicFiles)) {
        [void]$sb.AppendLine("# region $($file.Name)")
        [void]$sb.AppendLine([System.IO.File]::ReadAllText($file.FullName, [System.Text.UTF8Encoding]::new($false)).TrimEnd())
        [void]$sb.AppendLine("# endregion $($file.Name)")
        [void]$sb.AppendLine('')
    }

    $exportedList = ($publicFiles | ForEach-Object { "'$($_.BaseName)'" }) -join ', '
    [void]$sb.AppendLine("Export-ModuleMember -Function @($exportedList)")

    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [System.IO.File]::WriteAllText((Join-Path -Path $moduleOutputDir -ChildPath 'MSIPatches.psm1'), $sb.ToString(), $utf8NoBom)

    Copy-Item -LiteralPath (Join-Path -Path $srcRoot -ChildPath 'MSIPatches.psd1') -Destination $moduleOutputDir -Force
    Copy-Item -LiteralPath (Join-Path -Path $srcRoot -ChildPath 'MSIPatches.Format.ps1xml') -Destination $moduleOutputDir -Force
    Copy-Item -LiteralPath (Join-Path -Path $srcRoot -ChildPath 'en-US') -Destination $moduleOutputDir -Recurse -Force
    Copy-Item -LiteralPath (Join-Path -Path $projectRoot -ChildPath 'LICENSE') -Destination $moduleOutputDir -Force

    $builtManifestPath = Join-Path -Path $moduleOutputDir -ChildPath 'MSIPatches.psd1'
    $null = Test-ModuleManifest -Path $builtManifestPath -ErrorAction Stop

    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force
    Import-Module -Name $builtManifestPath -Force -ErrorAction Stop
    $loadedCommands = @(Get-Command -Module 'MSIPatches')
    Get-Module -Name 'MSIPatches' -All | Remove-Module -Force

    Write-Output "    Built MSIPatches v$version -> $moduleOutputDir ($($loadedCommands.Count) exported commands verified)."
}

if ($Bootstrap) {
    Install-BuildDependency
}

$expandedTasks = if ($Task -contains 'All') {
    @('Clean', 'Analyze', 'Test', 'Build')
}
else {
    $Task
}

foreach ($currentTask in $expandedTasks) {
    switch ($currentTask) {
        'Clean' { Invoke-CleanTask }
        'Analyze' { Invoke-AnalyzeTask }
        'Test' { Invoke-TestTask }
        'Build' { Invoke-BuildTask }
    }
}
