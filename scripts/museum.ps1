[CmdletBinding()]
param(
    [string] $Serial,
    [string] $FlutterRoot = 'D:\SDK\flutter-3.35.7'
)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
$mapped = $false
try {
    $dart = Join-Path $FlutterRoot 'bin\cache\dart-sdk\bin\dart.exe'
    $pin = (Get-Content -Raw '.flutter-version').Trim()
    $sdk = Get-Content -Raw (Join-Path $FlutterRoot 'bin\cache\flutter.version.json') | ConvertFrom-Json
    if ($sdk.frameworkVersion -ne $pin) { throw "Expected Flutter $pin" }
    $devices = @(adb devices -l | ForEach-Object {
        if ($_ -notmatch '^emulator-|^\S+:' -and $_ -match '^(\S+)\s+device\s+') { $Matches[1] }
    })
    if (!$Serial -and $devices.Count -eq 1) { $Serial = $devices[0] }
    if (!$Serial -or $Serial -notin $devices) { throw 'Check adb devices and specify -Serial for one authorized USB phone.' }
    $previous = adb -s $Serial reverse --list
    if ($LASTEXITCODE -or ($previous -match '\stcp:38765\s')) { throw 'Unable to reserve USB port. Check existing mappings.' }
    if (!(Test-Path 'build')) { New-Item -ItemType Directory -Path build | Out-Null }
    & $dart compile js --no-source-maps tool/museum/main.dart -o build/museum.js
    if ($LASTEXITCODE) { throw 'Web build failed.' }
    adb -s $Serial reverse --no-rebind tcp:38765 tcp:38765
    if ($LASTEXITCODE) { throw 'USB mapping failed.' }
    $mapped = $true
    Write-Host 'Ctrl+C to stop Bunly Web and release the USB port.'
    node tool/museum/server.mjs
    if ($LASTEXITCODE) { throw 'Web server stopped. Check port 38765.' }
} finally {
    if ($mapped) {
        $current = adb -s $Serial reverse --list
        if ($current -match '\stcp:38765 tcp:38765\s*$') {
            adb -s $Serial reverse --remove tcp:38765
        }
    }
    Pop-Location
}
