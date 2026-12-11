[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$identity = Get-Content -LiteralPath (Join-Path $repositoryRoot 'Installer/Release.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if ($identity.format -ne 1 -or $identity.version -cnotmatch '^([0-9]+)\.([0-9]+)\.([0-9]+)\.([0-9]+)$') {
    throw 'Invalid release identity.'
}
$parts = @($Matches[1], $Matches[2], $Matches[3], $Matches[4])
foreach ($part in $parts) { if ([int]$part -gt 65535) { throw 'Release version exceeds the Windows version range.' } }
if ([int]$parts[0] -lt 3 -or [int]$parts[3] -eq 0) { throw 'A 3.x beta or final identity is required.' }
$base = $parts[0..2] -join '.'
$display = $parts[0..1] -join '.'
if ([int]$parts[2] -ne 0) { $display += '.' + $parts[2] }
$tag = $base
if ([int]$parts[3] -lt 65535) {
    $tag += '_pre1.' + $parts[3]
    $display += ' beta ' + $parts[3]
} elseif ([int]$parts[2] -eq 0) { $display += ' release' }
if ($identity.release -cne $tag -or $identity.display_version -cne $display) {
    throw 'Transport, numeric and display versions disagree.'
}
$source = Get-Content -LiteralPath (Join-Path $repositoryRoot 'Program/Units/unit_ProgramUpdates.pas') -Raw -Encoding UTF8
foreach ($pair in @(@('PROGRAM_RELEASE_VERSION', $tag), @('PROGRAM_FILE_VERSION', $identity.version))) {
    $pattern = '\b' + $pair[0] + "\s*=\s*'([^']+)';"
    if ($source -notmatch $pattern -or $Matches[1] -cne $pair[1]) {
        throw ('Native release constant disagrees: ' + $pair[0])
    }
}
# Unchanged modules can keep their published version when the catalogue and Reader are updated.
$componentsVersion = $identity.version
if ($identity.PSObject.Properties['components_version']) {
    $componentsVersion = $identity.components_version
}
if ($componentsVersion -cnotmatch '^([0-9]+)\.([0-9]+)\.([0-9]+)\.([1-9][0-9]*)$' -or
    [version]$componentsVersion -gt [version]$identity.version) {
    throw 'Invalid published component set version.'
}
$componentParts = @($Matches[1], $Matches[2], $Matches[3], $Matches[4])
foreach ($part in $componentParts) { if ([int]$part -gt 65535) { throw 'Component version exceeds the Windows version range.' } }
$componentTag = $componentParts[0..2] -join '.'
if ([int]$componentParts[3] -lt 65535) { $componentTag += '_pre1.' + $componentParts[3] }
$own = @('HomeLibReader','MHLMcpServer','BookProcessing','ImageProcessing','Kindle','LegacyBooks','LegacyOffice','XPS','KindleExport','FB2Export','KoboExport','EpubPdfExport','KfxExport','OPDSTls')
$componentOverrides = @{}
if ($identity.PSObject.Properties['component_versions']) {
    if ($identity.component_versions -isnot [pscustomobject]) { throw 'Invalid component version overrides.' }
    foreach ($entry in $identity.component_versions.PSObject.Properties) {
        if ($entry.Name -cnotin $own -or $entry.Name -ceq 'MHLMcpServer' -or
            $entry.Value -isnot [string] -or
            $entry.Value -cnotmatch '^([0-9]+\.){3}[1-9][0-9]*$' -or
            [version]$entry.Value -gt [version]$identity.version) {
            throw "Invalid separate component version: $($entry.Name)"
        }
        $componentOverrides[$entry.Name] = $entry.Value
    }
}
$readerVersion = if ($componentOverrides.ContainsKey('HomeLibReader')) {
    $componentOverrides['HomeLibReader']
} else { $identity.version }
$readerParts = $readerVersion.Split('.')
$readerTag = $readerParts[0..2] -join '.'
if ([int]$readerParts[3] -lt 65535) { $readerTag += '_pre1.' + $readerParts[3] }
$projects = @{
    'Program/HomeLibre.dproj' = $false
    'Utils/HomeLibreUpdater/HomeLibreUpdater.dproj' = $false
    'Utils/HomeLibreReader/HomeLibreReader.dproj' = $false
    'Utils/MHLMcpServer/MHLMcpServer.dproj' = $true
}
$applicationNames = @{
    'Program/HomeLibre.dproj' = 'HomeLibre'
    'Utils/HomeLibreUpdater/HomeLibreUpdater.dproj' = 'HomeLibreUpdater'
    'Utils/HomeLibreReader/HomeLibreReader.dproj' = 'HomeLibreReader'
}
foreach ($project in $projects.Keys) {
    $projectParts = $parts
    $projectVersion = $identity.version
    $projectTag = $tag
    if ($projects[$project]) {
        $projectParts = $componentParts
        $projectVersion = $componentsVersion
        $projectTag = $componentTag
    } elseif ($project -ceq 'Utils/HomeLibreReader/HomeLibreReader.dproj') {
        $projectParts = $readerParts
        $projectVersion = $readerVersion
        $projectTag = $readerTag
    }
    $expected = @{VerInfo_MajorVer=$projectParts[0]; VerInfo_MinorVer=$projectParts[1]; VerInfo_Release=$projectParts[2]; VerInfo_Build=$projectParts[3]}
    [xml]$xml = Get-Content -LiteralPath (Join-Path $repositoryRoot $project) -Raw -Encoding UTF8
    if ($applicationNames.ContainsKey($project)) {
        $applicationName = $applicationNames[$project]
        foreach ($property in @('ProjectName', 'SanitizedProjectName', 'MainSource')) {
            $expectedName = if ($property -eq 'MainSource') { "$applicationName.dpr" } else { $applicationName }
            $nodes = @($xml.SelectNodes("//*[local-name()='PropertyGroup']/*[local-name()='$property']"))
            if (-not $nodes.Count) { throw "Missing application identity in $project : $property" }
            foreach ($node in $nodes) {
                if ($node.InnerText -cne $expectedName) { throw "Obsolete application identity in $project : $property" }
            }
        }
    }
    foreach ($name in $expected.Keys) {
        $nodes = @($xml.SelectNodes("//*[local-name()='$name']"))
        if ($nodes.Count -eq 0) { throw "Missing numeric version property in $project : $name" }
        foreach ($node in $nodes) {
            if ($node.InnerText -cne $expected[$name]) { throw "Conflicting version override in $project : $name" }
        }
    }
    foreach ($keys in $xml.SelectNodes("//*[local-name()='VerInfo_Keys']")) {
        $values = @{}
        foreach ($entry in $keys.InnerText.Split(';')) {
            $pair = $entry.Split('=', 2)
            if ($pair.Count -eq 2) { $values[$pair[0]] = $pair[1] }
        }
        if ($values.FileVersion -cne $projectVersion -or $values.ProductVersion -cne $projectTag) {
            throw "Conflicting string version in $project"
        }
        if ($applicationNames.ContainsKey($project) -and
            ($values.InternalName -cne $applicationNames[$project] -or
             $values.OriginalFilename -cne ($applicationNames[$project] + '.exe'))) {
            throw "Obsolete executable identity in $project"
        }
    }
}
$feed = Get-Content -LiteralPath (Join-Path $repositoryRoot 'Installer/Components.json') -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($component in $own) {
    $packageVersion = if ($component -ceq 'HomeLibReader') { $readerVersion }
        elseif ($componentOverrides.ContainsKey($component)) { $componentOverrides[$component] }
        else { $componentsVersion }
    foreach ($platform in @('Win32','Win64')) {
        $rows = @($feed.components | Where-Object { $_.id -ceq $component -and $_.platform -ceq $platform })
        if ($rows.Count -ne 1 -or $rows[0].version -cne $packageVersion) {
            throw "First-party package version disagrees: $component / $platform"
        }
        $expectedArchive = "HomeLibRu-$component-$packageVersion-$platform.zip"
        $canonicalArchive = if ($component -ceq 'HomeLibReader') { "HomeLibreReader-$packageVersion-$platform.zip" }
            else { "HomeLibre-$component-$packageVersion-$platform.zip" }
        if ($rows[0].archive -cne $expectedArchive -and $rows[0].archive -cne $canonicalArchive) {
            throw "First-party archive identity disagrees: $component / $platform"
        }
        if (-not @($rows[0].history | Where-Object { $_.version -ceq $packageVersion }).Count) {
            throw "First-party package history lacks the current version: $component / $platform"
        }
    }
}
Write-Host "Verified release source: $display / $tag / $($identity.version)"
