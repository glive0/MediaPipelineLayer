#requires -Version 5.1
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$publisherScript = Join-Path $projectRoot 'publisher\publisher.ps1'
$configRoot = Join-Path $projectRoot 'publisher\configs'
$evidenceRoot = Join-Path $projectRoot 'Labs\MPL-LAB-003-Base-Publisher\evidence'
$mediaSource = Join-Path $projectRoot 'media\fixtures\h264-aac\source.mkv'
$ffmpegCommand = Get-Command ffmpeg.exe -CommandType Application -ErrorAction SilentlyContinue
if (-not $ffmpegCommand) {
    $ffmpegCommand = Get-Command ffmpeg -CommandType Application -ErrorAction Stop
}
$ffmpeg = $ffmpegCommand.Source
$ffprobeCommand = Get-Command ffprobe.exe -CommandType Application -ErrorAction SilentlyContinue
if (-not $ffprobeCommand) {
    $ffprobeCommand = Get-Command ffprobe -CommandType Application -ErrorAction Stop
}
$ffprobe = $ffprobeCommand.Source
$powershell = (Get-Command powershell.exe -CommandType Application -ErrorAction Stop).Source
$results = New-Object 'System.Collections.Generic.List[string]'
$results.Add('MPL-LAB-003 local validation results')
$results.Add(('Run time: {0}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')))
$results.Add(('FFmpeg: {0}' -f ((& $ffmpeg -version 2>&1 | Select-Object -First 1) -join '')))
$results.Add('Network/SRS ingestion: not attempted')

function Invoke-PublisherCli {
    param(
        [string]$Action,
        [string]$ConfigPath
    )

    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    Push-Location -LiteralPath ([IO.Path]::GetTempPath())
    try {
        $output = & $powershell -NoProfile -ExecutionPolicy Bypass -File $publisherScript -Action $Action -Config $ConfigPath 2>&1
        $exitCode = $LASTEXITCODE
    } finally {
        Pop-Location
        $ErrorActionPreference = $previousPreference
    }

    return [pscustomobject]@{
        ExitCode = $exitCode
        Output = (($output | ForEach-Object { $_.ToString() }) -join "`n")
    }
}

$capabilityLines = New-Object 'System.Collections.Generic.List[string]'
$capabilityLines.Add(('Captured: {0}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')))
$capabilityLines.Add(('Executable: {0}' -f $ffmpeg))
foreach ($section in @(
    @{ Name = 'Version'; Arguments = @('-version') },
    @{ Name = 'Protocols'; Arguments = @('-hide_banner', '-protocols') },
    @{ Name = 'Muxers'; Arguments = @('-hide_banner', '-muxers') },
    @{ Name = 'Encoders'; Arguments = @('-hide_banner', '-encoders') },
    @{ Name = 'WHIP muxer options'; Arguments = @('-hide_banner', '-h', 'muxer=whip') },
    @{ Name = 'TLS protocol options'; Arguments = @('-hide_banner', '-h', 'protocol=tls') },
    @{ Name = 'WHIP protocol help'; Arguments = @('-hide_banner', '-h', 'protocol=whip') }
)) {
    $capabilityLines.Add('')
    $capabilityLines.Add(('=== FFmpeg {0} ===' -f $section.Name))
    $sectionArguments = $section.Arguments
    (& $ffmpeg @sectionArguments 2>&1 | ForEach-Object { $capabilityLines.Add([string]$_) })
    if ($LASTEXITCODE -ne 0) {
        throw "Could not capture FFmpeg $($section.Name) capability output (exit $LASTEXITCODE)."
    }
}
$gstreamer = Get-Command gst-launch-1.0.exe -CommandType Application -ErrorAction SilentlyContinue
if (-not $gstreamer) {
    $gstreamer = Get-Command gst-launch-1.0 -CommandType Application -ErrorAction SilentlyContinue
}
$capabilityLines.Add('')
if ($gstreamer) {
    $capabilityLines.Add(('GStreamer executable: {0}' -f $gstreamer.Source))
    $gstInspect = Get-Command gst-inspect-1.0.exe -CommandType Application -ErrorAction SilentlyContinue
    if (-not $gstInspect) {
        $gstInspect = Get-Command gst-inspect-1.0 -CommandType Application -ErrorAction SilentlyContinue
    }
    if ($gstInspect) {
        $sinkOutput = & $gstInspect.Source whipclientsink 2>&1
        $capabilityLines.Add(('whipclientsink inspection: {0}' -f ($sinkOutput -join ' ')))
    } else {
        $capabilityLines.Add('gst-inspect-1.0 executable: not found on PATH')
    }
} else {
    $capabilityLines.Add('GStreamer executable: not found on PATH')
}
$capabilityLines.Add('')
$capabilityLines.Add('=== FFprobe version ===')
$ffprobeVersion = & $ffprobe -version 2>&1
if ($LASTEXITCODE -ne 0) {
    throw "Could not capture FFprobe version (exit $LASTEXITCODE)."
}
$ffprobeVersion | ForEach-Object { $capabilityLines.Add([string]$_) }
$capabilityLines.Add('')
$capabilityLines.Add('=== Canonical Media-02 WHIP source codecs ===')
$whipSource = Join-Path $projectRoot 'media\fixtures\h264-opus\source.mkv'
$whipSourceCodecs = & $ffprobe -v error -show_entries 'stream=codec_type,codec_name' -of json $whipSource 2>&1
if ($LASTEXITCODE -ne 0) {
    throw "Could not capture Media-02 codec metadata (exit $LASTEXITCODE)."
}
$whipSourceCodecs | ForEach-Object { $capabilityLines.Add([string]$_) }

foreach ($protocol in @('rtmp', 'rtmps', 'srt')) {
    $config = Join-Path $configRoot ($protocol + '.json')
    $validation = Invoke-PublisherCli -Action 'validate' -ConfigPath $config
    $expectedMuxer = if ($protocol -eq 'srt') { 'mpegts' } else { 'flv' }
    if ($validation.ExitCode -ne 0 -or
        $validation.Output -notmatch ('Configuration valid; adapter available: FFmpeg; protocol: ' + $protocol + '; output muxer: ' + $expectedMuxer) -or
        $validation.Output -notmatch ('Output destination \(query omitted\): ' + [regex]::Escape($(if ($protocol -eq 'srt') { 'srt://srs.example.invalid:9000' } elseif ($protocol -eq 'rtmps') { 'rtmps://srs.example.invalid:443/live/replace-me' } else { 'rtmp://srs.example.invalid:1935/live/replace-me' })))) {
        throw "$protocol configuration validation failed (exit $($validation.ExitCode)):`n$($validation.Output)"
    }
    $results.Add(('{0} configuration/capability validation: PASS (invoked outside repository; no network connection)' -f $protocol.ToUpperInvariant()))
}

$whipConfig = Join-Path $configRoot 'whip.json'
$whipValidation = Invoke-PublisherCli -Action 'validate' -ConfigPath $whipConfig
if ($whipValidation.ExitCode -ne 0 -or
    $whipValidation.Output -notmatch 'protocol: whip; output muxer: whip' -or
    $whipValidation.Output -notmatch 'https://srs\.example\.invalid:1985/rtc/v1/whip/' -or
    $whipValidation.Output -notmatch 'handshakeTimeoutMs=5000; packetSize=1200; timeout=30s; bearerTokenConfigured=false; tlsVerify=true') {
    throw "WHIP configuration/capability validation failed (exit $($whipValidation.ExitCode)):`n$($whipValidation.Output)"
}
$whipHelp = (& $ffmpeg -hide_banner -h muxer=whip 2>&1 | Out-String)
if ($LASTEXITCODE -ne 0 -or $whipHelp -notmatch 'Default video codec: h264' -or $whipHelp -notmatch 'Default audio codec: opus' -or $whipHelp -notmatch 'handshake_timeout' -or $whipHelp -notmatch 'authorization') {
    throw 'FFmpeg WHIP muxer codec/authentication/handshake capabilities did not match the implementation assumptions.'
}
$results.Add('WHIP FFmpeg muxer and H.264/Opus config validation: PASS (no network connection)')

$whipAuthConfig = Join-Path ([IO.Path]::GetTempPath()) ('mpl-whip-auth-' + [Guid]::NewGuid().ToString('N') + '.json')
try {
    $whipAuthObject = Get-Content -LiteralPath $whipConfig -Raw | ConvertFrom-Json
    $whipAuthObject.whip.bearerToken = 'test-secret-not-for-output'
    $whipAuthObject.whip.handshakeTimeoutMs = 7500
    $whipAuthObject.whip.packetSize = 1180
    $whipAuthObject.whip.timeout = '10s'
    $whipAuthObject | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $whipAuthConfig -Encoding UTF8
    $whipAuthValidation = Invoke-PublisherCli -Action 'validate' -ConfigPath $whipAuthConfig
    if ($whipAuthValidation.ExitCode -ne 0 -or
        $whipAuthValidation.Output -notmatch 'handshakeTimeoutMs=7500; packetSize=1180; timeout=10s; bearerTokenConfigured=true; tlsVerify=true' -or
        $whipAuthValidation.Output -match 'test-secret-not-for-output') {
        throw "WHIP option construction or bearer-token redaction failed:`n$($whipAuthValidation.Output)"
    }
    $results.Add('WHIP auth/handshake/packet-size option construction and validation-output token omission: PASS')
} finally {
    Remove-Item -LiteralPath $whipAuthConfig -Force -ErrorAction SilentlyContinue
}

$encodingConfig = Join-Path ([IO.Path]::GetTempPath()) ('mpl-encoding-' + [Guid]::NewGuid().ToString('N') + '.json')
try {
    $encodingObject = Get-Content -LiteralPath (Join-Path $configRoot 'rtmp.json') -Raw | ConvertFrom-Json
    $encodingObject.video.codec = 'libx264'
    $encodingObject.video | Add-Member -NotePropertyName bitrateKbps -NotePropertyValue 1800
    $encodingObject.video | Add-Member -NotePropertyName preset -NotePropertyValue 'ultrafast'
    $encodingObject.video | Add-Member -NotePropertyName width -NotePropertyValue 640
    $encodingObject.video | Add-Member -NotePropertyName height -NotePropertyValue 360
    $encodingObject.video | Add-Member -NotePropertyName frameRate -NotePropertyValue '25'
    $encodingObject.video | Add-Member -NotePropertyName pixelFormat -NotePropertyValue 'yuv420p'
    $encodingObject.audio.codec = 'aac'
    $encodingObject.audio | Add-Member -NotePropertyName bitrateKbps -NotePropertyValue 96
    $encodingObject.audio | Add-Member -NotePropertyName sampleRate -NotePropertyValue 48000
    $encodingObject.audio | Add-Member -NotePropertyName channels -NotePropertyValue 2
    $encodingObject | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $encodingConfig -Encoding UTF8
    $encodingValidation = Invoke-PublisherCli -Action 'validate' -ConfigPath $encodingConfig
    if ($encodingValidation.ExitCode -ne 0 -or $encodingValidation.Output -notmatch 'protocol: rtmp; output muxer: flv') {
        throw "Configurable H.264/AAC encoding settings did not validate:`n$($encodingValidation.Output)"
    }
    $results.Add('Configurable H.264/AAC video/audio settings: PASS (encoder capabilities checked)')
} finally {
    Remove-Item -LiteralPath $encodingConfig -Force -ErrorAction SilentlyContinue
}

$invalidConfig = Join-Path ([IO.Path]::GetTempPath()) ('mpl-invalid-' + [Guid]::NewGuid().ToString('N') + '.json')
try {
    $invalidObject = Get-Content -LiteralPath (Join-Path $configRoot 'rtmp.json') -Raw | ConvertFrom-Json
    $invalidObject.video | Add-Member -NotePropertyName bitrateKbps -NotePropertyValue 1200
    $invalidObject | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $invalidConfig -Encoding UTF8
    $invalidValidation = Invoke-PublisherCli -Action 'validate' -ConfigPath $invalidConfig
    if ($invalidValidation.ExitCode -ne 2 -or $invalidValidation.Output -notmatch 'requires a video encoder') {
        throw "Invalid video setting did not return configuration exit code 2:`n$($invalidValidation.Output)"
    }
    $results.Add('Invalid copy/encode configuration diagnostic: PASS (exit 2)')
} finally {
    Remove-Item -LiteralPath $invalidConfig -Force -ErrorAction SilentlyContinue
}

$lifecycleConfig = Join-Path ([IO.Path]::GetTempPath()) ('mpl-lifecycle-' + [Guid]::NewGuid().ToString('N') + '.json')
try {
    Copy-Item -LiteralPath (Join-Path $configRoot 'rtmp.json') -Destination $lifecycleConfig
    $status = Invoke-PublisherCli -Action 'status' -ConfigPath $lifecycleConfig
    if ($status.ExitCode -ne 0 -or $status.Output -notmatch 'Status: stopped') {
        throw "No-session status check failed:`n$($status.Output)"
    }
    $stop = Invoke-PublisherCli -Action 'stop' -ConfigPath $lifecycleConfig
    if ($stop.ExitCode -ne 0 -or $stop.Output -notmatch 'already stopped') {
        throw "Idempotent stop check failed:`n$($stop.Output)"
    }
    $results.Add('Lifecycle no-session status/idempotent-stop checks: PASS')
} finally {
    Remove-Item -LiteralPath $lifecycleConfig -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path -LiteralPath $mediaSource -PathType Leaf)) {
    throw "Canonical Media-01 fixture not found at '$mediaSource'. Generate it using media\generation\generate-media.ps1 before running this test."
}

$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('mpl-publisher-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
try {
    foreach ($muxer in @('flv', 'mpegts')) {
        $outputPath = Join-Path $tempRoot ('smoke.' + $(if ($muxer -eq 'flv') { 'flv' } else { 'ts' }))
        & $ffmpeg -hide_banner -loglevel error -y -i $mediaSource -t 2 -map 0:v:0 -map 0:a:0 -c copy -f $muxer $outputPath 2>&1 | ForEach-Object {
            if ($_ -match 'error|failed') {
                throw "FFmpeg $muxer local muxer smoke test reported: $_"
            }
        }
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $outputPath -PathType Leaf) -or (Get-Item -LiteralPath $outputPath).Length -eq 0) {
            throw "FFmpeg $muxer local muxer smoke test failed with exit code $LASTEXITCODE."
        }
        $results.Add(('{0} local muxer smoke test: PASS (2-second local file; no network)' -f $muxer))
    }
} finally {
    Remove-Item -LiteralPath $tempRoot -Recurse -Force
}

$results.Add('SRS integration for RTMP, RTMPS, SRT, and WHIP: PENDING INFRASTRUCTURE')
New-Item -ItemType Directory -Force -Path $evidenceRoot | Out-Null
$resultPath = Join-Path $evidenceRoot 'local-validation.txt'
$results | Set-Content -LiteralPath $resultPath -Encoding UTF8
$capabilityPath = Join-Path $evidenceRoot 'client-capabilities.txt'
$capabilityLines | Set-Content -LiteralPath $capabilityPath -Encoding UTF8
$results | ForEach-Object { Write-Output $_ }
Write-Output ("Evidence saved to $resultPath")
