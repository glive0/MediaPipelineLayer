#requires -Version 5.1
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$mediaRoot = Join-Path $projectRoot 'media'
$labEvidence = Join-Path $projectRoot 'Labs/MPL-LAB-001-Base-Media/evidence'
$expectedVersion = '9.1-full_build-www.gyan.dev'
$durationSeconds = 1800
$fontFile = 'C:\Windows\Fonts\consola.ttf'

$ffmpeg = (Get-Command ffmpeg.exe -CommandType Application -ErrorAction Stop).Source
$ffprobe = (Get-Command ffprobe.exe -CommandType Application -ErrorAction Stop).Source
if ((Split-Path -Parent $ffmpeg) -ne (Split-Path -Parent $ffprobe)) {
    throw "FFmpeg and FFprobe must come from the same existing installation. Found '$ffmpeg' and '$ffprobe'."
}
if (-not (Test-Path -LiteralPath $fontFile)) {
    throw "Required font '$fontFile' was not found; no font substitution will be made."
}

New-Item -ItemType Directory -Force -Path $labEvidence | Out-Null
foreach ($directory in @('fixtures/h264-aac', 'fixtures/h264-opus')) {
    New-Item -ItemType Directory -Force -Path (Join-Path $mediaRoot $directory) | Out-Null
}

$outputs = @(
    (Join-Path $mediaRoot 'fixtures/h264-aac/source.mkv'),
    (Join-Path $mediaRoot 'fixtures/h264-opus/source.mkv')
)
$temporaryOutputs = @(
    (Join-Path $mediaRoot 'fixtures/h264-aac/source.partial.mkv'),
    (Join-Path $mediaRoot 'fixtures/h264-opus/source.partial.mkv')
)
foreach ($path in $outputs + $temporaryOutputs) {
    if (Test-Path -LiteralPath $path) {
        throw "Refusing to overwrite existing media file '$path'."
    }
}

$ffmpegVersion = (& $ffmpeg -version 2>&1 | Out-String).TrimEnd()
$ffmpegExit = $LASTEXITCODE
$ffprobeVersion = (& $ffprobe -version 2>&1 | Out-String).TrimEnd()
$ffprobeExit = $LASTEXITCODE
if ($ffmpegExit -ne 0 -or $ffprobeExit -ne 0) {
    throw "Could not read the installed FFmpeg/FFprobe version (FFmpeg=$ffmpegExit, FFprobe=$ffprobeExit)."
}
if ($ffmpegVersion -notmatch '(?m)^ffmpeg version 9\.1-full_build-www\.gyan\.dev\b' -or
    $ffprobeVersion -notmatch '(?m)^ffprobe version 9\.1-full_build-www\.gyan\.dev\b') {
    throw "Expected FFmpeg/FFprobe $expectedVersion. Found another build; no substitution will be made."
}

$encoderOutput = (& $ffmpeg -hide_banner -encoders 2>&1 | Out-String)
$filterOutput = (& $ffmpeg -hide_banner -filters 2>&1 | Out-String)
foreach ($encoder in @('libx264', 'aac', 'libopus')) {
    if ($encoderOutput -notmatch ('(?m)^\s*\S+\s+' + [regex]::Escape($encoder) + '\s')) {
        throw "Required encoder '$encoder' is unavailable in '$ffmpeg'."
    }
}
foreach ($filter in @('testsrc2', 'drawtext', 'drawbox', 'sine', 'volume', 'amix')) {
    if ($filterOutput -notmatch ('(?m)^\s*\S{2}\s+' + [regex]::Escape($filter) + '\s')) {
        throw "Required filter '$filter' is unavailable in '$ffmpeg'."
    }
}

$encoding = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText((Join-Path $labEvidence 'ffmpeg-version.txt'), $ffmpegVersion + "`n", $encoding)
[IO.File]::WriteAllText((Join-Path $labEvidence 'ffprobe-version.txt'), $ffprobeVersion + "`n", $encoding)
[IO.File]::WriteAllText((Join-Path $labEvidence 'ffmpeg-capabilities.txt'),
    "FFmpeg: $ffmpeg`nFFprobe: $ffprobe`n`nEncoders:`n$encoderOutput`nFilters:`n$filterOutput", $encoding)

function Format-CommandLine {
    param([string]$Executable, [string[]]$Arguments)

    $quoted = foreach ($argument in $Arguments) {
        if ($argument -match '\s|["]') {
            '"' + $argument.Replace('"', '\"') + '"'
        } else {
            $argument
        }
    }
    return '& "' + $Executable + '" ' + ($quoted -join ' ')
}

function Invoke-LoggedFfmpeg {
    param(
        [string[]]$Arguments,
        [string]$LogPath,
        [string]$Description
    )

    Write-Output $Description
    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $logWriter = New-Object System.IO.StreamWriter($LogPath, $false, $encoding)
    try {
        & $ffmpeg @Arguments 2>&1 | ForEach-Object {
            $line = [string]$_
            $logWriter.WriteLine($line)
            $logWriter.Flush()
            Write-Output $line
        }
        $exitCode = $LASTEXITCODE
    } finally {
        $logWriter.Dispose()
        $ErrorActionPreference = $previousErrorAction
    }
    if ($exitCode -ne 0) {
        throw "$Description failed with FFmpeg exit code $exitCode. See '$LogPath'."
    }
}

function Get-ProbeData {
    param([string]$Path)

    $raw = & $ffprobe -v error -show_format -show_streams -of json $Path 2>&1 | Out-String
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        throw "FFprobe failed for '$Path' with exit code $exitCode."
    }
    return (ConvertFrom-Json $raw)
}

function Write-FixtureMetadata {
    param(
        [string]$FixtureId,
        [string]$AudioCodec,
        [string]$OutputPath,
        [string]$Command
    )

    $item = Get-Item -LiteralPath $OutputPath
    $probe = Get-ProbeData -Path $OutputPath
    $metadata = [ordered]@{
        fixtureId = $FixtureId
        mediaPath = $OutputPath.Substring($projectRoot.Length + 1).Replace('\', '/')
        generatedAt = (Get-Date).ToString('o')
        validationStatus = 'Pending'
        ffmpeg = [ordered]@{
            version = $expectedVersion
            executable = $ffmpeg
        }
        generationCommand = $Command
        content = [ordered]@{
            video = 'FFmpeg testsrc2 with elapsed clock and periodic SYNC band'
            audio = 'Continuous 440 Hz signal plus 1200 Hz marker tone every 10 seconds'
            videoMarkerIntervalSeconds = 10
            audioMarkerIntervalSeconds = 10
            markerDurationSeconds = 0.25
        }
        targetSpecifications = [ordered]@{
            durationSeconds = $durationSeconds
            container = 'Matroska'
            videoCodec = 'H.264/AVC'
            videoProfile = 'High (fixture-only)'
            videoLevel = '3.1 (fixture-only)'
            resolution = '1280x720'
            frameRate = '30/1 CFR'
            videoBitrateTarget = '2500 kbps'
            gopFrames = 60
            bFrames = 0
            audioCodec = $AudioCodec
            audioSampleRateHz = 48000
            audioChannels = 2
            audioBitrateTarget = '128 kbps'
        }
        file = [ordered]@{
            name = [IO.Path]::GetFileName($OutputPath)
            sizeBytes = $item.Length
            sha256 = (Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256).Hash.ToLowerInvariant()
        }
        validation = $null
        ffprobe = $probe
    }
    $metadataPath = Join-Path (Split-Path -Parent $OutputPath) 'metadata.json'
    [IO.File]::WriteAllText($metadataPath, ($metadata | ConvertTo-Json -Depth 12) + "`n", $encoding)
}

$videoFilter = "drawtext=fontfile='C\:/Windows/Fonts/consola.ttf':text='%{pts\:hms}':x=20:y=20:fontsize=34:fontcolor=white:box=1:boxcolor=black@0.7,drawbox=x=0:y=660:w=iw:h=60:color=white@0.95:t=fill:enable='lt(mod(t,10),0.25)',drawtext=fontfile='C\:/Windows/Fonts/consola.ttf':text='SYNC %{eif\:t/10\:d}':x=30:y=665:fontsize=30:fontcolor=black:enable='lt(mod(t,10),0.25)'"
$audioFilter = "[1:a]volume=0.2[base];[2:a]volume='0.65*lt(mod(t,10),0.25)':eval=frame[marker];[base][marker]amix=inputs=2:duration=longest:normalize=0[a]"
$graph = '[0:v]' + $videoFilter + '[v];' + $audioFilter
$videoSource = "testsrc2=size=1280x720:rate=30:duration=$durationSeconds"
$baseTone = "sine=frequency=440:sample_rate=48000:duration=$durationSeconds"
$markerTone = "sine=frequency=1200:sample_rate=48000:duration=$durationSeconds"

$aacArgs = @(
    '-hide_banner', '-loglevel', 'error', '-y', '-stats_period', '30', '-progress', 'pipe:1', '-nostats',
    '-f', 'lavfi', '-i', $videoSource, '-f', 'lavfi', '-i', $baseTone, '-f', 'lavfi', '-i', $markerTone,
    '-filter_complex', $graph, '-map', '[v]', '-map', '[a]',
    '-c:v', 'libx264', '-preset', 'veryfast', '-profile:v', 'high', '-level:v', '3.1',
    '-g', '60', '-keyint_min', '60', '-sc_threshold', '0', '-bf', '0',
    '-x264-params', 'keyint=60:min-keyint=60:scenecut=0:bframes=0:open-gop=0:cabac=1:8x8dct=1',
    '-pix_fmt', 'yuv420p', '-fps_mode', 'cfr', '-r', '30',
    '-b:v', '2500k', '-maxrate', '2500k', '-bufsize', '5000k',
    '-c:a', 'aac', '-profile:a', 'aac_low', '-b:a', '128k', '-ac', '2',
    '-t', [string]$durationSeconds, '-f', 'matroska', $temporaryOutputs[0]
)
$opusAudioFilter = "[1:a]volume=0.2[base];[2:a]volume='0.65*lt(mod(t,10),0.25)':eval=frame[marker];[base][marker]amix=inputs=2:duration=longest:normalize=0[a]"
$opusArgs = @(
    '-hide_banner', '-loglevel', 'error', '-y', '-stats_period', '30', '-progress', 'pipe:1', '-nostats',
    '-i', $temporaryOutputs[0], '-f', 'lavfi', '-i', $baseTone, '-f', 'lavfi', '-i', $markerTone,
    '-filter_complex', $opusAudioFilter, '-map', '0:v:0', '-map', '[a]',
    '-c:v', 'copy', '-c:a', 'libopus', '-application', 'audio', '-frame_duration', '20',
    '-b:a', '128k', '-vbr', 'off', '-compression_level', '10', '-ac', '2',
    '-t', [string]$durationSeconds, '-f', 'matroska', $temporaryOutputs[1]
)

$commandLog = @(
    "FFmpeg: $ffmpeg"
    "FFprobe: $ffprobe"
    "FFmpeg build: $expectedVersion"
    ''
    'Media-01:'
    (Format-CommandLine -Executable $ffmpeg -Arguments $aacArgs)
    ''
    'Media-02 (video is stream-copied from Media-01):'
    (Format-CommandLine -Executable $ffmpeg -Arguments $opusArgs)
) -join "`n"
[IO.File]::WriteAllText((Join-Path $labEvidence 'generation-commands.txt'), $commandLog + "`n", $encoding)

try {
    Invoke-LoggedFfmpeg -Arguments $aacArgs -LogPath (Join-Path $labEvidence 'generate-h264-aac.log') -Description 'Generating Media-01 H.264 + AAC-LC'
    Invoke-LoggedFfmpeg -Arguments $opusArgs -LogPath (Join-Path $labEvidence 'generate-h264-opus.log') -Description 'Generating Media-02 H.264 + Opus'

    Move-Item -LiteralPath $temporaryOutputs[0] -Destination $outputs[0]
    Move-Item -LiteralPath $temporaryOutputs[1] -Destination $outputs[1]

    Write-FixtureMetadata -FixtureId 'Media-01' -AudioCodec 'AAC-LC' -OutputPath $outputs[0] -Command (Format-CommandLine -Executable $ffmpeg -Arguments $aacArgs)
    Write-FixtureMetadata -FixtureId 'Media-02' -AudioCodec 'Opus' -OutputPath $outputs[1] -Command (Format-CommandLine -Executable $ffmpeg -Arguments $opusArgs)
    Write-Output 'Both fixtures generated. Run media\validation\validate-media.ps1 before treating either fixture as validated.'
} finally {
    foreach ($path in $temporaryOutputs) {
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path -Force
        }
    }
}
