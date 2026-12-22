# Optional local asset pack. Run before the Android build with an approved download.
$ErrorActionPreference = 'Stop'
$base = Join-Path $PSScriptRoot '../build/tutor'
$pack = 'vosk-model-small-ja-0.22'
$models = Join-Path $base 'models'
$target = Join-Path $models $pack
$archive = Join-Path $base 'ja.zip'
$hash = 'EFA092D280153A77615E9E0C7D7283E93E600DE3D19D3BEC686C57EF19D52EAC'
New-Item -ItemType Directory -Force -Path $models | Out-Null
if (!(Test-Path -LiteralPath $archive)) {
    Invoke-WebRequest -Uri "https://alphacephei.com/vosk/models/$pack.zip" -OutFile $archive
}
if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $hash) {
    throw 'Unexpected Vosk model archive. Check its source and version.'
}
if (!(Test-Path -LiteralPath $target)) {
    [System.IO.Compression.ZipFile]::ExtractToDirectory($archive, $models)
}
foreach ($file in 'am/final.mdl','graph/Gr.fst','graph/HCLr.fst','conf/model.conf','ivector/final.ie') {
    if (!(Test-Path -LiteralPath (Join-Path $target $file))) { throw "Incomplete pack: $file" }
}
$version = Join-Path $target 'uuid'
if (!(Test-Path -LiteralPath $version)) { Set-Content -LiteralPath $version -Value 'ja-0.22' -Encoding ascii }
Write-Output "Ready: $pack (Apache-2.0)"

# Optional diagnostic clip. Never read from a microphone or a learner's files.
$sample = Join-Path $PSScriptRoot '../android/app/src/main/res/raw/bunly_dialog_cinema.mp3'
$pcm = Join-Path $models 'bunly-cinema.pcm'
if ((Get-Command ffmpeg.exe -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath $sample)) {
    & ffmpeg.exe -v error -nostdin -y -i $sample -f s16le -ac 1 -ar 16000 $pcm
    if ($LASTEXITCODE -ne 0) { throw 'Could not prepare voice check' }
}
