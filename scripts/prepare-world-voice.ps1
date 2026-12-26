# Private Android builds only. Generate authored lines offline with Windows SAPI.
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    New-Item -ItemType Directory -Force -Path build,android/app/src/main/res/raw | Out-Null
    dart tool/world/lines.dart
    if ($LASTEXITCODE) { throw 'Could not export dialogue' }
    $lines = Get-Content build/world-lines.json -Raw -Encoding UTF8 | ConvertFrom-Json
    $voice = New-Object -ComObject SAPI.SpVoice
    $voice.Voice = $voice.GetVoices('Language=411').Item(0)
    $voice.Rate = -1
    $wav = Join-Path (Resolve-Path build) 'world-line.wav'
    foreach ($line in $lines.psobject.Properties) {
        $stream = New-Object -ComObject SAPI.SpFileStream
        $stream.Open($wav, 3)
        try {
            $voice.AudioOutputStream = $stream
            $null = $voice.Speak($line.Value, 0)
        } finally { $stream.Close() }
        $dest = "android/app/src/main/res/raw/$($line.Name).mp3"
        ffmpeg -nostdin -loglevel error -y -i $wav -ac 1 -b:a 64k $dest
        if ($LASTEXITCODE) { throw "Could not encode $dest" }
    }
    Write-Output "Generated $(@($lines.psobject.Properties).Count) private clips"
} finally { Pop-Location }
