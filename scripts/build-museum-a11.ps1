# Requires the pinned, already-cached Flutter, JDK 17 and Android toolchain.
[CmdletBinding()]
param([switch]$ResolveAndroidDependencies, [switch]$PublicPreview, [switch]$World, [switch]$WorldCheck)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $pin = (Get-Content -Raw '.flutter-version').Trim()
    $sdk = Get-Content -Raw (Join-Path $env:FLUTTER_ROOT 'bin/cache/flutter.version.json') | ConvertFrom-Json
    if ($sdk.frameworkVersion -ne $pin) { throw "Expected Flutter $pin" }
    # Flutter normally injects these ignored files during flutter build.
    # Direct Gradle builds on a fresh clone need the same pinned wrapper.
    $wrapper = Join-Path $env:FLUTTER_ROOT 'bin/cache/artifacts/gradle_wrapper'
    foreach ($file in 'gradlew.bat', 'gradle/wrapper/gradle-wrapper.jar') {
        $destination = Join-Path 'android' $file
        if (!(Test-Path -LiteralPath $destination)) {
            Copy-Item -LiteralPath (Join-Path $wrapper $file) -Destination $destination
        }
    }
    $output = New-Item -ItemType Directory -Force -Path 'build/bunly-a11'
    $java = New-Item -ItemType Directory -Force -Path "$output/java/io/flutter/plugins"
    # Exclude the development-only integration_test plugin in this copy.
    $source = Get-Content -Raw -Encoding UTF8 'android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java'
    $release = $source -replace '(?s)try \{[^{}]*dev\.flutter\.plugins\.integration_test\.[^{}]*\} catch \(Exception e\) \{[^{}]*\}', ''
    if ($release -match 'integration_test' -or $release -notmatch 'GeneratedPluginRegistrant') { throw 'Unexpected registrant' }
    [IO.File]::WriteAllText("$java/GeneratedPluginRegistrant.java", $release)
    $version = (Select-String -Path 'pubspec.yaml' -Pattern '^version: (.+)\+(\d+)$').Matches[0].Groups
    $options = @('APP_MODE=demo','BUNLY_TUTOR_PREVIEW=true')
    if ($WorldCheck) {
        if (!$World) { throw 'WorldCheck requires World' }
        $options += 'BUNLY_WORLD_CHECK=true'
    }
    if ($World) {
        npm.cmd run world:build
        if ($LASTEXITCODE) { throw 'World build failed' }
        $options += 'BUNLY_WORLD_PREVIEW=true'
    }
    if ($PublicPreview) {
        if (!(Test-Path 'build/tutor/models/vosk-model-small-ja-0.22/am/final.mdl')) {
            throw "Run scripts/prepare-tutor-voice.ps1 first"
        }
    } elseif ((Test-Path 'build/tutor/models/bunly-cinema.pcm') -and (Test-Path 'android/app/src/main/res/raw/bunly_dialog_cinema.mp3')) {
        $options += 'BUNLY_SAMPLE_PACK=true'
    }
    $defines = ($options | ForEach-Object {
        [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($_))
    }) -join ','
    Set-Location android
    $jdk = $env:JAVA_HOME.Replace('\','/')
    $resolution = @()
    if (!$ResolveAndroidDependencies) { $resolution += '--offline' }
    ./gradlew.bat @resolution --console=plain --no-daemon "-Dorg.gradle.java.home=$jdk" `
        '-Pandroid.builder.sdkDownload=false' '--max-workers=2' :app:assembleRelease `
        "-PbunlyWorld=$($World.IsPresent)" "-PbunlyPublic=$($PublicPreview.IsPresent)" "-PbunlyVersion=$($version[1].Value)" "-PbunlyCode=$($version[2].Value)" `
        "-Pdart-defines=$defines" '-Ptarget=lib/main.dart' '-Pbuild-mode=release' `
        '-Ptarget-platform=android-arm' '-Pkotlin.incremental=false' `
        --init-script '../scripts/a01-flutter-inputs.gradle' --init-script '../scripts/museum-a11.gradle'
    if ($LASTEXITCODE) { throw 'Bunly build failed' }
    Get-FileHash -Algorithm SHA256 "$output/app/outputs/apk/release/app-release.apk"
} finally {
    Pop-Location
}
