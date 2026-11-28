[CmdletBinding()]
param([Parameter(Mandatory=$true)][ValidateSet('Win32','Win64')][string]$Platform,
      [string]$OutputDirectory)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$repository=Split-Path -Parent $PSScriptRoot
$framework=Join-Path $env:WINDIR 'Microsoft.NET/Framework/v4.0.30319'
$wpf=Join-Path $framework 'WPF'
$bin=if($Platform -eq 'Win64'){'Bin64'}else{'Bin'}
$architecture=if($Platform -eq 'Win64'){'x64'}else{'x86'}
$source=Join-Path $repository 'Utils/HomeLibreXps/HomeLibreXps.cs'
$runtime=if($OutputDirectory){[IO.Path]::GetFullPath($OutputDirectory)}else{Join-Path $repository "Program/Out/$bin/tools/images"}
[IO.Directory]::CreateDirectory($runtime) | Out-Null
$target=Join-Path $runtime 'HomeLibreImages.exe'
$references=@('WindowsBase.dll','PresentationCore.dll','PresentationFramework.dll') | ForEach-Object { '/reference:'+(Join-Path $wpf $_) }
& (Join-Path $framework 'csc.exe') /nologo /target:exe /optimize+ /define:HOMELIB_IMAGES_ONLY "/platform:$architecture" "/out:$target" /reference:System.Xaml.dll /reference:System.Drawing.dll /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll @references $source
if($LASTEXITCODE -ne 0){throw 'Image processor compilation failed.'}
$manifest=[ordered]@{version=1;platform=$Platform;gif_static_api=1;gif_stream_api=1;source_sha256=(Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash.ToLowerInvariant();sha256=(Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant();processor='Images only; no XPS document reader'}
$manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $runtime 'RUNTIME.json') -Encoding UTF8
Copy-Item -LiteralPath (Join-Path $repository 'LICENSE') -Destination (Join-Path $runtime 'HomeLibreImages-MIT.txt') -Force
& $target --version
if($LASTEXITCODE -ne 0){throw 'Image processor startup failed.'}
