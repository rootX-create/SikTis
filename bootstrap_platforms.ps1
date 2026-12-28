$ErrorActionPreference = 'Stop'
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw 'Flutter SDK is not on PATH. Install Flutter 3.41+ first.'
}

$root = (Get-Location).Path
if (-not (Test-Path (Join-Path $root 'pubspec.yaml')) -or -not (Test-Path (Join-Path $root 'lib/main.dart'))) {
    throw 'Run this script from the ROOTX app/ directory.'
}

$platforms = if ($env:ROOTX_FLUTTER_PLATFORMS) { $env:ROOTX_FLUTTER_PLATFORMS } else { 'android,windows' }
$targets = $platforms.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }
foreach ($platform in $targets) {
    if (Test-Path (Join-Path $root $platform)) {
        throw "Refusing to overwrite existing $platform folder. Back it up or integrate the generated runner manually."
    }
}

$temp = Join-Path ([System.IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString())
$generated = Join-Path $temp 'rootx_app'
New-Item -ItemType Directory -Force -Path $temp | Out-Null
try {
    flutter create --platforms=$platforms --org dev.rootx --project-name rootx_app $generated
    foreach ($platform in $targets) {
        Copy-Item -Recurse (Join-Path $generated $platform) (Join-Path $root $platform)
    }

    if ($targets -contains 'android') {
        $kotlinDir = Join-Path $root 'android/app/src/main/kotlin/dev/rootx/rootx_app'
        New-Item -ItemType Directory -Force -Path $kotlinDir | Out-Null
        Copy-Item (Join-Path $root 'native/android/MainActivity.kt') (Join-Path $kotlinDir 'MainActivity.kt') -Force
        Copy-Item (Join-Path $root 'native/android/AndroidManifest.xml') (Join-Path $root 'android/app/src/main/AndroidManifest.xml') -Force
    }

    Write-Host "Generated Flutter runners: $platforms"
    Write-Host 'Next: flutter pub get; flutter analyze; flutter test'
}
finally {
    if (Test-Path $temp) { Remove-Item -Recurse -Force $temp }
}
