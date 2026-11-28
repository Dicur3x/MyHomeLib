[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Win32', 'Win64')]
    [string]$Platform,

    [string]$SqliteDll,

    [switch]$Copy,

    [switch]$Force,

    # Validate only files shipped by the catalogue-only distribution.
    [switch]$CoreOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-PeArchitecture {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $resolvedPath = (Resolve-Path -LiteralPath $Path).Path
    $stream = [System.IO.File]::Open(
        $resolvedPath,
        [System.IO.FileMode]::Open,
        [System.IO.FileAccess]::Read,
        [System.IO.FileShare]::ReadWrite
    )
    $reader = [System.IO.BinaryReader]::new($stream)

    try {
        if ($stream.Length -lt 64) {
            throw "Файл слишком мал и не является PE: $resolvedPath"
        }

        if ($reader.ReadUInt16() -ne 0x5A4D) {
            throw "Не найден заголовок MZ: $resolvedPath"
        }

        $stream.Position = 0x3C
        $peOffset = $reader.ReadInt32()
        if (($peOffset -lt 0) -or (($peOffset + 6) -gt $stream.Length)) {
            throw "Некорректное смещение PE-заголовка: $resolvedPath"
        }

        $stream.Position = $peOffset
        if ($reader.ReadUInt32() -ne 0x00004550) {
            throw "Не найден заголовок PE: $resolvedPath"
        }

        $machine = $reader.ReadUInt16()
    }
    finally {
        $reader.Dispose()
        $stream.Dispose()
    }

    switch ($machine) {
        0x014C { return 'Win32' }
        0x8664 { return 'Win64' }
        default { throw ('Неподдерживаемая PE-архитектура 0x{0:X4}: {1}' -f $machine, $resolvedPath) }
    }
}

function Assert-Architecture {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string]$Expected
    )

    $actual = Get-PeArchitecture -Path $Path
    if ($actual -ne $Expected) {
        throw "Архитектура '$Path' — $actual, а требуется $Expected."
    }

    Write-Host "[OK] $Path ($actual)"
}

function Copy-CheckedFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Source,

        [Parameter(Mandatory = $true)]
        [string]$Destination
    )

    $sourcePath = (Resolve-Path -LiteralPath $Source).Path
    $destinationPath = [System.IO.Path]::GetFullPath($Destination)

    if ($sourcePath -ieq $destinationPath) {
        Write-Host "[OK] Файл уже находится в папке запуска: $destinationPath"
        return
    }

    if (Test-Path -LiteralPath $destinationPath) {
        $sourceHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $sourcePath).Hash
        $destinationHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $destinationPath).Hash

        if ($sourceHash -eq $destinationHash) {
            Write-Host "[OK] Файл назначения уже совпадает по SHA-256: $destinationPath"
            return
        }

        if (-not ($Copy -and $Force)) {
            throw "Файл назначения уже существует и отличается. Для явного обновления используйте -Copy -Force: $destinationPath"
        }

        [System.IO.File]::Copy($sourcePath, $destinationPath, $true)
        Write-Host "[REPLACED] $destinationPath"
        return
    }

    if (-not $Copy) {
        Write-Host "[CHECK] Можно скопировать '$sourcePath' в '$destinationPath'. Добавьте -Copy."
        return
    }

    [System.IO.File]::Copy($sourcePath, $destinationPath, $false)
    Write-Host "[COPIED] $destinationPath"
}

function Assert-HomeLibreBrand {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string]$InternalName,

        [Parameter(Mandatory = $true)]
        [string]$ProductName
    )

    $info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
    $expected = @{
        ProductName = $ProductName
        InternalName = $InternalName
        OriginalFilename = [System.IO.Path]::GetFileName($Path)
        LegalCopyright = 'Copyright (c) 2008-2026 Oleksiy Penkov'
    }
    foreach ($field in $expected.Keys) {
        if ($info.$field -cne $expected[$field]) {
            throw "Invalid $field in '$Path': expected '$($expected[$field])', got '$($info.$field)'. Rebuild this project."
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($info.LegalTrademarks)) {
        throw "Unexpected LegalTrademarks in '$Path': '$($info.LegalTrademarks)'."
    }
    Write-Host "[OK] $ProductName product metadata: $Path"
}

function Write-FileHash {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    if (Test-Path -LiteralPath $Path) {
        $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash
        Write-Host "SHA-256  $hash  $Path"
    }
}

function Get-HelpManifest {
    param([Parameter(Mandatory = $true)][string]$Root)

    if (-not (Test-Path -LiteralPath $Root -PathType Container)) { return }
    $rootItem = Get-Item -LiteralPath $Root -Force
    if ($rootItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        throw "Help directory must not be a link: $Root"
    }
    $prefix = $rootItem.FullName.TrimEnd('\') + '\'
    foreach ($item in Get-ChildItem -LiteralPath $Root -Recurse -Force | Sort-Object FullName) {
        if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            throw "Help must not contain links: $($item.FullName)"
        }
        if (-not $item.PSIsContainer) {
            $relative = $item.FullName.Substring($prefix.Length).ToLowerInvariant()
            $hash = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash
            "$relative`t$hash"
        }
    }
}

$repositoryRoot = Split-Path -Parent $PSScriptRoot

if ($Force -and (-not $Copy)) {
    throw "Параметр -Force разрешён только вместе с -Copy."
}

$programDirectory = Join-Path $repositoryRoot 'Program'
$outputSubdirectory = if ($Platform -eq 'Win32') { 'Out\Bin' } else { 'Out\Bin64' }
$outputDirectory = Join-Path $programDirectory $outputSubdirectory
$exePath = Join-Path $outputDirectory 'HomeLibre.exe'
$sqliteDestination = Join-Path $outputDirectory 'sqlite3.dll'
$zstdDestination = Join-Path $outputDirectory 'libzstd.dll'
$sevenZipDestination = Join-Path $outputDirectory 'tools\7zip\7za.exe'
$jpegXlDestination = Join-Path $outputDirectory 'tools\jpeg-xl\djxl.exe'
$webpDestination = Join-Path $outputDirectory 'tools\webp\libwebp.dll'
$alReaderDestination = Join-Path $outputDirectory 'Readers\AlReader\AlReader2.exe'
$sumatraDestination = Join-Path $outputDirectory 'Readers\SumatraPDF\SumatraPDF.exe'

if (-not (Test-Path -LiteralPath $exePath -PathType Leaf)) {
    throw "Сначала соберите $Platform Release: не найден '$exePath'."
}

& (Join-Path $PSScriptRoot 'check-release-source.ps1')
$releaseIdentity = Get-Content -LiteralPath (Join-Path $repositoryRoot 'Installer\Release.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$exeInfo = Get-Item -LiteralPath $exePath
& (Join-Path $PSScriptRoot 'check-executable.ps1') -Path $exePath -Platform $Platform -ExpectedVersion $releaseIdentity.version
$updateSource = Get-Content -LiteralPath (Join-Path $repositoryRoot 'Program\Units\unit_ProgramUpdates.pas') -Raw -Encoding UTF8
if ($updateSource -notmatch "PROGRAM_RELEASE_VERSION\s*=\s*'([^']+)'") {
    throw 'Не найдена версия для проверки релизов приложения.'
}
if ($exeInfo.VersionInfo.ProductVersion -ne $Matches[1]) {
    throw 'Версия проверки релизов не совпадает с ProductVersion собранного EXE.'
}
$expectedRelease = $Matches[1]
if ($expectedRelease -cne $releaseIdentity.release) { throw 'Release metadata disagrees with the native update tag.' }
& (Join-Path $PSScriptRoot 'check-release-identity.ps1') -RuntimeDirectory $outputDirectory `
    -Release $expectedRelease -Version $releaseIdentity.version -Platform $Platform
if ($exeInfo.Length -eq 0) {
    throw "EXE имеет нулевой размер и не является успешной сборкой: $exePath"
}

Assert-Architecture -Path $exePath -Expected $Platform

if ([string]::IsNullOrWhiteSpace($SqliteDll)) {
    if (-not (Test-Path -LiteralPath $sqliteDestination -PathType Leaf)) {
        throw "Не найдена обязательная sqlite3.dll. Укажите доверенный файл через -SqliteDll, сначала без -Copy."
    }

    Assert-Architecture -Path $sqliteDestination -Expected $Platform
}
else {
    Assert-Architecture -Path $SqliteDll -Expected $Platform
    Copy-CheckedFile -Source $SqliteDll -Destination $sqliteDestination

    if (Test-Path -LiteralPath $sqliteDestination -PathType Leaf) {
        Assert-Architecture -Path $sqliteDestination -Expected $Platform
    }
}

$sqliteManifest = Get-Content -LiteralPath (Join-Path $repositoryRoot 'Installer/SQLITE_RUNTIME.json') -Raw | ConvertFrom-Json
$sqlitePin = $sqliteManifest.$Platform.dll_sha256
if ((Test-Path -LiteralPath $sqliteDestination -PathType Leaf) -and
    ((Get-FileHash -LiteralPath $sqliteDestination -Algorithm SHA256).Hash -ine $sqlitePin)) {
    throw "SQLite не соответствует закреплённой версии $($sqliteManifest.version). Подготовьте официальный runtime через scripts/prepare-sqlite-runtime.py --platform $Platform --copy."
}
Write-Host "[OK] SQLite $($sqliteManifest.version), official pinned SHA-256"

foreach ($licenseName in @('LICENSE', 'NOTICE')) {
    Copy-CheckedFile -Source (Join-Path $repositoryRoot $licenseName) `
        -Destination (Join-Path $outputDirectory $licenseName)
}

$helpSource = Join-Path $programDirectory 'Help'
$helpDestination = Join-Path $outputDirectory 'Help'
$sourceHelpManifest = @(Get-HelpManifest -Root $helpSource)
if ($sourceHelpManifest.Count -eq 0) {
    throw "Help source is empty or missing: $helpSource"
}
$runtimeHelpManifest = @(Get-HelpManifest -Root $helpDestination)
if (@(Compare-Object $sourceHelpManifest $runtimeHelpManifest).Count -gt 0) {
    if ((-not $Copy) -or (($runtimeHelpManifest.Count -gt 0) -and (-not $Force))) {
        throw 'Runtime Help differs from Program/Help. Refresh it with -Copy -Force before packaging.'
    }
    # copy_help.cmd mirrors the tree. Its destination must be this platform's
    # generated runtime directory, never a profile or caller-supplied folder.
    $expectedOutput = [System.IO.Path]::GetFullPath((Join-Path $repositoryRoot ('Program\' + $outputSubdirectory)))
    if ([System.IO.Path]::GetFullPath($outputDirectory) -ine $expectedOutput) {
        throw "Refusing to mirror Help outside the runtime directory: $outputDirectory"
    }
    & (Join-Path $programDirectory 'copy_help.cmd') $outputDirectory
    if ($LASTEXITCODE -ne 0) { throw 'copy_help.cmd failed.' }
    $runtimeHelpManifest = @(Get-HelpManifest -Root $helpDestination)
    if (@(Compare-Object $sourceHelpManifest $runtimeHelpManifest).Count -gt 0) {
        throw 'Runtime Help does not match Program/Help after copying.'
    }
}
Write-Host "[OK] Help source manifest and SHA-256 match ($($sourceHelpManifest.Count) files)."

$requiredRuntimeFiles = @(
    (Join-Path $outputDirectory 'LICENSE'),
    (Join-Path $outputDirectory 'NOTICE'),
    (Join-Path $outputDirectory 'Icons\MHLIcons.dll'),
    (Join-Path $outputDirectory 'Help\index.html'),
    (Join-Path $outputDirectory 'HomeLibreUpdater.exe')
)
if (-not $CoreOnly) {
    $requiredRuntimeFiles += @(
    (Join-Path $outputDirectory 'tools\fonts\manifest.json'),
    $zstdDestination,
    (Join-Path $outputDirectory 'MHLMcpServer.exe'),
    (Join-Path $outputDirectory 'tools\doc\HomeLibreDoc.exe'),
    (Join-Path $outputDirectory 'tools\djvu\HomeLibreDjvu.exe'),
    (Join-Path $outputDirectory 'tools\djvu\HomeLibreDjvu-source\HomeLibreDjvu.dpr'),
    (Join-Path $outputDirectory 'tools\djvu\HomeLibreDjvu-source\unit_DjvuRecovery.pas'),
    $sevenZipDestination,
    (Join-Path $outputDirectory 'tools\7zip\License.txt'),
    $jpegXlDestination,
    (Join-Path $outputDirectory 'tools\jpeg-xl\licenses\LICENSE.libjxl'),
    $webpDestination,
    (Join-Path $outputDirectory 'tools\webp\COPYING.txt'),
    (Join-Path $outputDirectory 'tools\webp\PATENTS.txt'),
    (Join-Path $outputDirectory 'tools\webp\AUTHORS.txt'),
    (Join-Path $outputDirectory 'tools\pdfium\pdfium.dll'),
    (Join-Path $outputDirectory 'tools\pdfium\LICENSE'),
    (Join-Path $outputDirectory 'tools\pdfium\licenses\pdfium.txt'),
    (Join-Path $outputDirectory 'tools\pdfium\RUNTIME.json'),
    (Join-Path $outputDirectory 'tools\pdfium\NOTICE.txt'),
    $alReaderDestination,
    $sumatraDestination,
    (Join-Path $outputDirectory 'Readers\SumatraPDF\COPYING.txt'),
    (Join-Path $outputDirectory 'Readers\SumatraPDF\COPYING.BSD.txt'),
    (Join-Path $outputDirectory 'Readers\SumatraPDF\AUTHORS.txt')
    )
}
foreach ($requiredFile in $requiredRuntimeFiles) {
    if (-not (Test-Path -LiteralPath $requiredFile -PathType Leaf)) {
        throw "Неполная сборка: отсутствует '$requiredFile'. Соберите проекты по порядку из BUILDING.md."
    }
}

Assert-Architecture -Path (Join-Path $outputDirectory 'Icons\MHLIcons.dll') -Expected $Platform
Assert-Architecture -Path (Join-Path $outputDirectory 'HomeLibreUpdater.exe') -Expected $Platform
Assert-HomeLibreBrand -Path (Join-Path $outputDirectory 'Icons\MHLIcons.dll') -InternalName 'MHLIcons' -ProductName 'HomeLibre'
if (-not $CoreOnly) {
    Assert-Architecture -Path $zstdDestination -Expected $Platform
    Assert-Architecture -Path (Join-Path $outputDirectory 'MHLMcpServer.exe') -Expected $Platform
    Assert-HomeLibreBrand -Path (Join-Path $outputDirectory 'MHLMcpServer.exe') -InternalName 'MHLMcpServer' -ProductName 'HomeLibre'
    Assert-Architecture -Path $sevenZipDestination -Expected $Platform
    Assert-Architecture -Path (Join-Path $outputDirectory 'tools\7zip\7z.exe') -Expected $Platform
    Assert-Architecture -Path (Join-Path $outputDirectory 'tools\7zip\7z.dll') -Expected $Platform
    # DjVuLibre is a separate persistent x86 decoder process on both platforms, with its own
    # x86 dependencies. None of these DLLs is loaded into HomeLibre.
    foreach ($djvuName in @('HomeLibreDjvu.exe','ddjvu.exe','djvused.exe','libdjvulibre.dll','libjpeg.dll','libtiff.dll','libz.dll')) {
        Assert-Architecture -Path (Join-Path $outputDirectory "tools\djvu\$djvuName") -Expected 'Win32'
    }
    & (Join-Path $PSScriptRoot 'prepare-raster-runtime.ps1') -Platform $Platform | Out-Host
    & (Join-Path $PSScriptRoot 'prepare-reader-fonts.ps1') -Platform $Platform -Copy:$Copy | Out-Host
    # The official static djxl build must match the package architecture so the
    # Win32 distribution also restores JPEG XL images on 32-bit Windows.
    Assert-Architecture -Path $jpegXlDestination -Expected $Platform
    Assert-Architecture -Path $webpDestination -Expected $Platform
    Assert-Architecture -Path (Join-Path $outputDirectory 'tools\pdfium\pdfium.dll') -Expected $Platform
    & (Join-Path $PSScriptRoot 'prepare-pdf-worker.ps1') -Platform $Platform | Out-Host
    & (Join-Path $PSScriptRoot 'prepare-doc-runtime.ps1') -Platform $Platform | Out-Host
    Assert-Architecture -Path (Join-Path $outputDirectory 'tools\pdfium\HomeLibrePDF.exe') -Expected $Platform
    & (Join-Path $PSScriptRoot 'prepare-kindle-runtime.ps1') -Platform $Platform | Out-Host
    Assert-Architecture -Path (Join-Path $outputDirectory 'tools\kindle\python\python.exe') -Expected $Platform
    & (Join-Path $PSScriptRoot 'prepare-book-converter.ps1') -Platform $Platform -Copy:$Copy | Out-Host
    & (Join-Path $PSScriptRoot 'prepare-office-runtime.ps1') -Platform $Platform -Copy:$Copy | Out-Host
    $pdfiumManifest = Get-Content -LiteralPath (Join-Path $repositoryRoot 'Installer\PDFIUM_RUNTIME.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ((Get-FileHash -LiteralPath (Join-Path $outputDirectory 'tools\pdfium\pdfium.dll')).Hash -ine $pdfiumManifest.$Platform.dll_sha256) {
        throw 'PDFium runtime differs from Installer/PDFIUM_RUNTIME.json. Run scripts/prepare-pdfium.ps1.'
    }
    # AlReader is distributed as one Win32 portable executable for both packages;
    # SumatraPDF must match the HomeLibre package architecture.
    Assert-Architecture -Path $alReaderDestination -Expected 'Win32'
    Assert-Architecture -Path $sumatraDestination -Expected $Platform

}

$genreSourceDirectory = Join-Path $repositoryRoot 'Installer\GenreLists'
foreach ($genreFile in Get-ChildItem -LiteralPath $genreSourceDirectory -Filter '*.glst' -File) {
    Copy-CheckedFile -Source $genreFile.FullName -Destination (Join-Path $outputDirectory $genreFile.Name)
}

Write-Host ''
Write-Host 'Проверенные файлы:'
Write-FileHash -Path $exePath
Write-FileHash -Path $sqliteDestination
if (-not $CoreOnly) { Write-FileHash -Path $zstdDestination }
Write-FileHash -Path (Join-Path $outputDirectory 'Icons\MHLIcons.dll')
if (-not $CoreOnly) {
    Write-FileHash -Path (Join-Path $outputDirectory 'MHLMcpServer.exe')
    Write-FileHash -Path $sevenZipDestination
    Write-FileHash -Path $jpegXlDestination
    Write-FileHash -Path $webpDestination
    Write-FileHash -Path $alReaderDestination
    Write-FileHash -Path $sumatraDestination
}
