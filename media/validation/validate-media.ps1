#requires -Version 5.1
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$mediaRoot = Join-Path $projectRoot 'media'
$labRoot = Join-Path $projectRoot 'Labs/MPL-LAB-001-Base-Media'
$evidenceRoot = Join-Path $labRoot 'evidence'
$expectedVersion = '9.1-full_build-www.gyan.dev'
$targetDuration = 1800.0
$expectedFrameCount = 54000
$expectedMarkerCount = 180
$encoding = New-Object System.Text.UTF8Encoding($false)

$ffmpeg = (Get-Command ffmpeg.exe -CommandType Application -ErrorAction Stop).Source
$ffprobe = (Get-Command ffprobe.exe -CommandType Application -ErrorAction Stop).Source
if ((Split-Path -Parent $ffmpeg) -ne (Split-Path -Parent $ffprobe)) {
    throw "FFmpeg and FFprobe must come from the same existing installation. Found '$ffmpeg' and '$ffprobe'."
}
New-Item -ItemType Directory -Force -Path $evidenceRoot | Out-Null

$checks = New-Object 'System.Collections.Generic.List[object]'
$failures = New-Object 'System.Collections.Generic.List[string]'
$fixtureResults = New-Object 'System.Collections.Generic.List[object]'

function Invoke-CapturedTool {
    param([string]$Executable, [string[]]$Arguments)
    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = @(& $Executable @Arguments 2>&1)
        $exitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousErrorAction
    }
    return [pscustomobject]@{ lines = $lines; exitCode = $exitCode }
}

$versionResult = Invoke-CapturedTool -Executable $ffmpeg -Arguments @('-version')
$probeVersionResult = Invoke-CapturedTool -Executable $ffprobe -Arguments @('-version')
$version = $versionResult.lines -join "`n"
$probeVersion = $probeVersionResult.lines -join "`n"
if ($versionResult.exitCode -ne 0 -or $probeVersionResult.exitCode -ne 0 -or
    $version -notmatch '(?m)^ffmpeg version 9\.1-full_build-www\.gyan\.dev\b' -or
    $probeVersion -notmatch '(?m)^ffprobe version 9\.1-full_build-www\.gyan\.dev\b') {
    throw "Expected FFmpeg and FFprobe $expectedVersion; validation stopped rather than using another build."
}

function Add-Check {
    param([string]$Fixture, [string]$Name, [bool]$Passed, [string]$Actual, [string]$Expected)
    $script:checks.Add([pscustomobject]@{
        fixture = $Fixture
        check = $Name
        passed = $Passed
        actual = $Actual
        expected = $Expected
    })
    if (-not $Passed) {
        $script:failures.Add($Fixture + ' - ' + $Name + ' (actual: ' + $Actual + '; expected: ' + $Expected + ')')
    }
}

function Get-ProbeData {
    param([string]$Path)
    $result = Invoke-CapturedTool -Executable $script:ffprobe -Arguments @('-v', 'error', '-show_format', '-show_streams', '-of', 'json', $Path)
    if ($result.exitCode -ne 0) {
        throw "FFprobe failed for '$Path' with exit code $($result.exitCode)."
    }
    return (ConvertFrom-Json ($result.lines -join "`n"))
}

function Get-PacketStats {
    param([string]$Path, [string]$Selector, [double]$Duration)
    $totalBytes = [long]0
    $packetCount = 0
    $result = Invoke-CapturedTool -Executable $script:ffprobe -Arguments @('-v', 'error', '-select_streams', $Selector, '-show_packets', '-show_entries', 'packet=size', '-of', 'csv=p=0', $Path)
    if ($result.exitCode -ne 0) {
        throw "FFprobe packet read failed for '$Path' ($Selector), exit $($result.exitCode)."
    }
    foreach ($line in $result.lines) {
        $size = [long]0
        if ([long]::TryParse(([string]$line).Trim(), [ref]$size)) {
            $totalBytes += $size
            $packetCount++
        }
    }
    if ($packetCount -eq 0) {
        throw "FFprobe returned no packets for '$Path' ($Selector)."
    }
    return [pscustomobject]@{
        bytes = $totalBytes
        packets = $packetCount
        bitrateKbps = [math]::Round(($totalBytes * 8.0) / $Duration / 1000.0, 2)
    }
}

function Get-FrameMeasurements {
    param([string]$Path)
    $times = New-Object 'System.Collections.Generic.List[double]'
    $keyTimes = New-Object 'System.Collections.Generic.List[double]'
    $result = Invoke-CapturedTool -Executable $script:ffprobe -Arguments @(
        '-v', 'error', '-select_streams', 'v:0', '-show_frames',
        '-show_entries', 'frame=best_effort_timestamp_time,key_frame', '-of', 'compact=p=0:nk=0', $Path
    )
    if ($result.exitCode -ne 0) {
        throw "FFprobe frame read failed for '$Path', exit $($result.exitCode)."
    }
    foreach ($line in $result.lines) {
        $text = [string]$line
        $timeMatch = [regex]::Match($text, 'best_effort_timestamp_time=([0-9]+(?:\.[0-9]+)?)')
        if (-not $timeMatch.Success) {
            continue
        }
        $time = [double]::Parse($timeMatch.Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture)
        $times.Add($time)
        if ($text -match '(?:^|\|)key_frame=1(?:\||$)') {
            $keyTimes.Add($time)
        }
    }
    return [pscustomobject]@{ times = $times; keyTimes = $keyTimes }
}

function Get-VisualMarkers {
    param([string]$Path)
    $pts = New-Object 'System.Collections.Generic.List[double]'
    $luma = New-Object 'System.Collections.Generic.List[double]'
    $filter = "select='not(mod(n,30))',crop=1280:60:0:660,signalstats,metadata=mode=print"
    $result = Invoke-CapturedTool -Executable $script:ffmpeg -Arguments @(
        '-hide_banner', '-loglevel', 'info', '-i', $Path, '-an', '-vf', $filter,
        '-fps_mode', 'passthrough', '-f', 'null', 'NUL'
    )
    if ($result.exitCode -ne 0) {
        throw "Video marker scan failed for '$Path', exit $($result.exitCode)."
    }
    foreach ($line in $result.lines) {
        $text = [string]$line
        $timeMatch = [regex]::Match($text, 'pts_time[:=]([0-9]+(?:\.[0-9]+)?)')
        if ($timeMatch.Success) {
            $pts.Add([double]::Parse($timeMatch.Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture))
        }
        $lumaMatch = [regex]::Match($text, 'lavfi\.signalstats\.YAVG=([0-9]+(?:\.[0-9]+)?)')
        if ($lumaMatch.Success) {
            $luma.Add([double]::Parse($lumaMatch.Groups[1].Value, [Globalization.CultureInfo]::InvariantCulture))
        }
    }
    return [pscustomobject]@{ pts = $pts; luma = $luma }
}

function Get-AudioMarkers {
    param([string]$Path, [string]$FixtureId)
    $pcmPath = Join-Path $env:TEMP ("mpl-lab-001-" + $FixtureId + ".pcm")
    if (Test-Path -LiteralPath $pcmPath) {
        throw "Refusing to overwrite existing temporary analysis file '$pcmPath'."
    }
    try {
        $decodeResult = Invoke-CapturedTool -Executable $script:ffmpeg -Arguments @(
            '-hide_banner', '-loglevel', 'error', '-i', $Path, '-map', '0:a:0', '-vn', '-ac', '1', '-ar', '8000', '-f', 's16le', $pcmPath
        )
        if ($decodeResult.exitCode -ne 0) {
            throw "Audio marker decode failed for '$Path', exit $($decodeResult.exitCode)."
        }
        $rmsWindows = New-Object 'System.Collections.Generic.List[double]'
        $buffer = New-Object byte[] 1600
        $stream = [IO.File]::OpenRead($pcmPath)
        try {
            while (($read = $stream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $sumSquares = 0.0
                $sampleCount = [int]($read / 2)
                for ($offset = 0; $offset + 1 -lt $read; $offset += 2) {
                    $sample = [BitConverter]::ToInt16($buffer, $offset)
                    $sumSquares += [double]$sample * $sample
                }
                if ($sampleCount -gt 0) {
                    $rmsWindows.Add([math]::Sqrt($sumSquares / $sampleCount))
                }
            }
        } finally {
            $stream.Dispose()
        }
        if ($rmsWindows.Count -lt 100) {
            throw "Decoded audio is too short to assess markers in '$Path'."
        }

        $sorted = [double[]]$rmsWindows.ToArray()
        [array]::Sort($sorted)
        $baseline = $sorted[[int][math]::Floor($sorted.Length / 2)]
        $threshold = $baseline * 1.7
        $runs = New-Object 'System.Collections.Generic.List[object]'
        $runStart = -1
        $runEnd = -1
        for ($index = 0; $index -lt $rmsWindows.Count; $index++) {
            if ($rmsWindows[$index] -ge $threshold) {
                if ($runStart -lt 0) {
                    $runStart = $index
                } elseif (($index - $runEnd) -gt 2) {
                    $runs.Add([pscustomobject]@{ start = $runStart; end = $runEnd })
                    $runStart = $index
                }
                $runEnd = $index
            }
        }
        if ($runStart -ge 0) {
            $runs.Add([pscustomobject]@{ start = $runStart; end = $runEnd })
        }
        $markerTimes = New-Object 'System.Collections.Generic.List[double]'
        foreach ($run in $runs) {
            if (($run.end - $run.start) -ge 1) {
                $markerTimes.Add($run.start / 10.0)
            }
        }
        return [pscustomobject]@{
            baselineRms = [math]::Round($baseline, 2)
            thresholdRms = [math]::Round($threshold, 2)
            markers = $markerTimes
            windowSeconds = 0.1
            windowCount = $rmsWindows.Count
        }
    } finally {
        if (Test-Path -LiteralPath $pcmPath) {
            Remove-Item -LiteralPath $pcmPath -Force
        }
    }
}

function Get-VideoPacketFingerprint {
    param([string]$Path)
    $result = Invoke-CapturedTool -Executable $script:ffprobe -Arguments @(
        '-v', 'error', '-select_streams', 'v:0', '-show_packets', '-show_data_hash', 'sha256',
        '-show_entries', 'packet=data_hash', '-of', 'csv=p=0', $Path
    )
    if ($result.exitCode -ne 0) {
        throw "FFprobe video packet hash failed for '$Path', exit $($result.exitCode)."
    }
    $hashLines = @($result.lines | Where-Object { ([string]$_).Trim() -match '^SHA256:[0-9A-Fa-f]+$' })
    if ($hashLines.Count -eq 0) {
        throw "FFprobe returned no video packet hashes for '$Path'."
    }
    $chain = (($hashLines | ForEach-Object { ([string]$_).Trim() }) -join "`n")
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($chain)
        $fingerprint = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '').ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
    return [pscustomobject]@{ packetCount = $hashLines.Count; sha256OfPacketHashes = $fingerprint }
}

$fixtures = @(
    [pscustomobject]@{ id = 'Media-01'; folder = 'h264-aac'; audioCodec = 'aac'; audioProfile = 'LC' },
    [pscustomobject]@{ id = 'Media-02'; folder = 'h264-opus'; audioCodec = 'opus'; audioProfile = $null }
)

foreach ($fixture in $fixtures) {
    $path = Join-Path $mediaRoot ("fixtures/" + $fixture.folder + '/source.mkv')
    $metadataPath = Join-Path (Split-Path -Parent $path) 'metadata.json'
    if (-not (Test-Path -LiteralPath $path) -or -not (Test-Path -LiteralPath $metadataPath)) {
        throw "Missing fixture or metadata for $($fixture.id). Run generate-media.ps1 first."
    }
    $probe = Get-ProbeData -Path $path
    $video = $probe.streams | Where-Object { $_.codec_type -eq 'video' } | Select-Object -First 1
    $audio = $probe.streams | Where-Object { $_.codec_type -eq 'audio' } | Select-Object -First 1
    if ($null -eq $video -or $null -eq $audio) {
        throw "$($fixture.id) does not contain both a video and audio stream."
    }
    $audioProfile = ''
    if ($audio.PSObject.Properties['profile']) {
        $audioProfile = [string]$audio.profile
    }
    $duration = [double]::Parse([string]$probe.format.duration, [Globalization.CultureInfo]::InvariantCulture)
    $videoPackets = Get-PacketStats -Path $path -Selector 'v:0' -Duration $duration
    $audioPackets = Get-PacketStats -Path $path -Selector 'a:0' -Duration $duration
    $frames = Get-FrameMeasurements -Path $path
    $visual = Get-VisualMarkers -Path $path
    $audioMarkers = Get-AudioMarkers -Path $path -FixtureId $fixture.id
    $videoFingerprint = Get-VideoPacketFingerprint -Path $path
    $fileInfo = Get-Item -LiteralPath $path
    $fileHash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()

    $visualMarkerCount = 0
    $visualMarkersOk = $visual.pts.Count -eq 1800 -and $visual.luma.Count -eq 1800
    if ($visualMarkersOk) {
        for ($i = 0; $i -lt 1800; $i++) {
            $expectedMarker = ($i % 10) -eq 0
            $observedMarker = $visual.luma[$i] -ge 200
            if ($observedMarker) { $visualMarkerCount++ }
            if ($expectedMarker -ne $observedMarker -or [math]::Abs($visual.pts[$i] - $i) -gt 0.001) {
                $visualMarkersOk = $false
            }
        }
    }

    Add-Check $fixture.id 'Container duration >= 1800 seconds' ($duration -ge $targetDuration) ([string]::Format('{0:F3}s', $duration)) '>= 1800s'
    Add-Check $fixture.id 'Matroska container' ($probe.format.format_name -match 'matroska') $probe.format.format_name 'matroska'
    Add-Check $fixture.id 'Video codec' ($video.codec_name -eq 'h264') $video.codec_name 'h264'
    Add-Check $fixture.id 'Video profile and level' ($video.profile -eq 'High' -and [int]$video.level -eq 31) "$($video.profile), level $($video.level)" 'High, Level 3.1 (fixture-only)'
    Add-Check $fixture.id 'Resolution and pixel format' ($video.width -eq 1280 -and $video.height -eq 720 -and $video.pix_fmt -eq 'yuv420p') "$($video.width)x$($video.height), $($video.pix_fmt)" '1280x720, yuv420p'
    Add-Check $fixture.id 'Reported frame rates' ($video.r_frame_rate -eq '30/1' -and $video.avg_frame_rate -eq '30/1') "r=$($video.r_frame_rate), avg=$($video.avg_frame_rate)" '30/1 for both'
    Add-Check $fixture.id 'Video B-frames' ([int]$video.has_b_frames -eq 0) ([string]$video.has_b_frames) '0'
    Add-Check $fixture.id 'Decoded frame count' ($frames.times.Count -eq $expectedFrameCount) ([string]$frames.times.Count) ([string]$expectedFrameCount)

    $maxFrameDeltaError = 0.0
    $invalidFrameDelta = $false
    for ($i = 1; $i -lt $frames.times.Count; $i++) {
        $deltaError = [math]::Abs(($frames.times[$i] - $frames.times[$i - 1]) - (1.0 / 30.0))
        if ($deltaError -gt $maxFrameDeltaError) { $maxFrameDeltaError = $deltaError }
        if ($deltaError -gt 0.0011) { $invalidFrameDelta = $true }
    }
    Add-Check $fixture.id 'Constant 30 FPS timestamps' ($frames.times.Count -eq $expectedFrameCount -and -not $invalidFrameDelta) ([string]::Format('max interval error {0:F6}s', $maxFrameDeltaError)) 'max error <= 0.0011s'

    $keyGapsOk = $frames.keyTimes.Count -ge 899
    $maxKeyGapError = 0.0
    for ($i = 1; $i -lt $frames.keyTimes.Count; $i++) {
        $gapError = [math]::Abs(($frames.keyTimes[$i] - $frames.keyTimes[$i - 1]) - 2.0)
        if ($gapError -gt $maxKeyGapError) { $maxKeyGapError = $gapError }
        if ($gapError -gt 0.002) { $keyGapsOk = $false }
    }
    Add-Check $fixture.id 'Two-second GOP/keyframe spacing' ($keyGapsOk -and $frames.keyTimes[0] -le 0.001) ([string]::Format('{0} keyframes; max interval error {1:F6}s', $frames.keyTimes.Count, $maxKeyGapError)) 'keyframe at start and every 2s'
    Add-Check $fixture.id 'Video payload bitrate' ($videoPackets.bitrateKbps -ge 2125 -and $videoPackets.bitrateKbps -le 2875) ([string]::Format('{0:F2} kbps', $videoPackets.bitrateKbps)) '2125-2875 kbps around 2500 kbps target'

    Add-Check $fixture.id 'Audio codec/profile' ($audio.codec_name -eq $fixture.audioCodec -and ($null -eq $fixture.audioProfile -or $audioProfile -eq $fixture.audioProfile)) "$($audio.codec_name), $audioProfile" "$($fixture.audioCodec), $($fixture.audioProfile)"
    Add-Check $fixture.id 'Audio sample rate/channels/layout' ($audio.sample_rate -eq '48000' -and $audio.channels -eq 2 -and $audio.channel_layout -eq 'stereo') "$($audio.sample_rate) Hz, $($audio.channels) channels, $($audio.channel_layout)" '48000 Hz, stereo'
    Add-Check $fixture.id 'Decoded audio duration' ($audioMarkers.windowCount -ge 18000 -and $audioMarkers.windowCount -le 18001) "$($audioMarkers.windowCount) x 100 ms windows" '18000-18001 windows'
    Add-Check $fixture.id 'Audio payload bitrate' ($audioPackets.bitrateKbps -ge 110 -and $audioPackets.bitrateKbps -le 145) ([string]::Format('{0:F2} kbps', $audioPackets.bitrateKbps)) '110-145 kbps around 128 kbps target'
    $visualActual = [string]$visual.pts.Count + ' samples; ' + [string]$visualMarkerCount + ' visible markers'
    Add-Check $fixture.id 'Visual marker count and timing' ($visualMarkersOk -and $visualMarkerCount -eq $expectedMarkerCount) $visualActual '180 visible markers at 0, 10, ... 1790 seconds'
    Add-Check $fixture.id 'Audio marker count and timing' ($audioMarkers.markers.Count -eq $expectedMarkerCount) "$($audioMarkers.markers.Count) decoded markers; baseline RMS $($audioMarkers.baselineRms)" "$expectedMarkerCount markers"

    $maxAvOffset = 0.0
    $avOffsetsOk = $audioMarkers.markers.Count -eq $expectedMarkerCount
    if ($avOffsetsOk) {
        for ($i = 0; $i -lt $expectedMarkerCount; $i++) {
            $expectedTime = $i * 10.0
            $offset = [math]::Abs($audioMarkers.markers[$i] - $expectedTime)
            if ($offset -gt $maxAvOffset) { $maxAvOffset = $offset }
            if ($offset -gt 0.15) { $avOffsetsOk = $false }
        }
    }
    Add-Check $fixture.id 'Audio/video marker alignment' $avOffsetsOk ([string]::Format('max measured offset {0:F3}s', $maxAvOffset)) '<= 0.150s'

    $fullDecodeLog = Join-Path $evidenceRoot ($fixture.id + '-full-decode.log')
    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $ffmpeg -hide_banner -v error -i $path -map 0 -f null NUL 2> $fullDecodeLog
        $decodeExit = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousErrorAction
    }
    Add-Check $fixture.id 'Full-stream decode' ($decodeExit -eq 0 -and (Get-Item -LiteralPath $fullDecodeLog).Length -eq 0) "FFmpeg exit $decodeExit; log bytes $((Get-Item -LiteralPath $fullDecodeLog).Length)" 'exit 0 with no decoder errors'

    $metadata = Get-Content -LiteralPath $metadataPath -Raw | ConvertFrom-Json
    $metadata.validationStatus = 'Pending'
    $metadata.file.sizeBytes = $fileInfo.Length
    $metadata.file.sha256 = $fileHash
    $validationDetails = [ordered]@{
        completedAt = (Get-Date).ToString('o')
        durationSeconds = [math]::Round($duration, 6)
        videoPayloadBitrateKbps = $videoPackets.bitrateKbps
        audioPayloadBitrateKbps = $audioPackets.bitrateKbps
        videoFrameCount = $frames.times.Count
        keyframeCount = $frames.keyTimes.Count
        videoPacketCount = $videoFingerprint.packetCount
        videoPacketHashesSha256 = $videoFingerprint.sha256OfPacketHashes
        audioMarkerCount = $audioMarkers.markers.Count
        audioMarkerBaselineRms = $audioMarkers.baselineRms
        decodedAudioWindows = $audioMarkers.windowCount
        maxAudioToVideoMarkerOffsetSeconds = [math]::Round($maxAvOffset, 6)
    }
    Add-Member -InputObject $metadata -MemberType NoteProperty -Name validation -Value $validationDetails -Force
    $metadataPathForWrite = $metadataPath
    [IO.File]::WriteAllText($metadataPathForWrite, ($metadata | ConvertTo-Json -Depth 14) + "`n", $encoding)
    $fixtureResults.Add([pscustomobject]@{
        id = $fixture.id
        path = $metadata.mediaPath
        sizeBytes = $fileInfo.Length
        sha256 = $fileHash
        durationSeconds = [math]::Round($duration, 3)
        videoProfile = $video.profile
        videoLevel = $video.level
        videoBitrateKbps = $videoPackets.bitrateKbps
        audioCodec = $audio.codec_name
        audioProfile = $audioProfile
        audioBitrateKbps = $audioPackets.bitrateKbps
        audioMarkers = $audioMarkers.markers.Count
        videoPacketHashesSha256 = $videoFingerprint.sha256OfPacketHashes
        maxAvOffsetSeconds = [math]::Round($maxAvOffset, 6)
        ffprobe = $probe
    })
}

$videoStreamsMatch = $fixtureResults.Count -eq 2 -and
    $fixtureResults[0].videoPacketHashesSha256 -eq $fixtureResults[1].videoPacketHashesSha256
$videoHashActual = [string]$fixtureResults[0].videoPacketHashesSha256 + '; ' + [string]$fixtureResults[1].videoPacketHashesSha256
Add-Check -Fixture 'Both fixtures' -Name 'Identical H.264 video packet payloads' -Passed $videoStreamsMatch `
    -Actual $videoHashActual -Expected 'matching packet-hash sequence'

$allPassed = $failures.Count -eq 0
foreach ($result in $fixtureResults) {
    $fixtureFile = Join-Path $projectRoot ($result.path -replace '/', '\')
    $metadataPath = Join-Path (Split-Path -Parent $fixtureFile) 'metadata.json'
    $metadata = Get-Content -LiteralPath $metadataPath -Raw | ConvertFrom-Json
    $metadata.validationStatus = if ($allPassed) { 'Validated' } else { 'Failed' }
    [IO.File]::WriteAllText($metadataPath, ($metadata | ConvertTo-Json -Depth 14) + "`n", $encoding)
}
$resultsObject = [ordered]@{
    labId = 'MPL-LAB-001'
    validatedAt = (Get-Date).ToString('o')
    ffmpegVersion = $expectedVersion
    overallStatus = if ($allPassed) { 'Validated' } else { 'Failed' }
    checks = $checks
    failures = $failures
    fixtures = $fixtureResults
}
[IO.File]::WriteAllText((Join-Path $evidenceRoot 'validation-results.json'), ($resultsObject | ConvertTo-Json -Depth 14) + "`n", $encoding)

$checksumLines = foreach ($result in $fixtureResults) {
    "$($result.sha256)  $($result.path)"
}
[IO.File]::WriteAllLines((Join-Path $evidenceRoot 'checksums.sha256'), [string[]]$checksumLines, $encoding)
foreach ($result in $fixtureResults) {
    $name = if ($result.id -eq 'Media-01') { 'ffprobe-h264-aac.json' } else { 'ffprobe-h264-opus.json' }
    [IO.File]::WriteAllText((Join-Path $evidenceRoot $name), ($result.ffprobe | ConvertTo-Json -Depth 12) + "`n", $encoding)
}

$tableRows = foreach ($result in $fixtureResults) {
    '| ' + $result.id + ' | ' + $result.path + ' | ' + $result.sizeBytes + ' | ' + $result.sha256 + ' | ' + $result.durationSeconds + ' | H.264 ' + $result.videoProfile + '/' + $result.videoLevel + ', ' + $result.videoBitrateKbps + ' kbps | ' + $result.audioCodec + ' ' + $result.audioProfile + ', ' + $result.audioBitrateKbps + ' kbps | ' + $result.audioMarkers + ' | ' + $result.maxAvOffsetSeconds + 's |'
}
$failedRows = if ($failures.Count -eq 0) { 'No failed checks.' } else { ($failures | ForEach-Object { "- $_" }) -join "`n" }
$reportCheckRows = New-Object 'System.Collections.Generic.List[string]'
foreach ($check in $checks) {
    $status = if ($check.passed) { 'PASS' } else { 'FAIL' }
    $reportCheckRows.Add('| ' + $check.fixture + ' | ' + $check.check + ' | ' + $status + ' | ' + $check.actual + ' | ' + $check.expected + ' |')
}
$overallStatus = if ($allPassed) { 'Validated' } else { 'Failed' }
$report = @"
# Media Fixture Validation Report

**Overall status:** $overallStatus

**Validated at:** $((Get-Date).ToString('o'))

**FFmpeg:** $expectedVersion

**Marker method:** visible band sampled once per second; decoded 8 kHz mono audio measured in 100 ms RMS windows. The marker timing tolerance is 150 ms.

| Fixture | File | Size (bytes) | SHA-256 | Duration (s) | Video (measured payload bitrate) | Audio (measured payload bitrate) | Audio markers | Max A/V offset |
|---|---|---:|---|---:|---|---|---:|---:|
$($tableRows -join "`n")

## Validation Checks

| Fixture | Check | Result | Actual | Expected |
|---|---|---|---|---|
$($reportCheckRows -join "`n")

## Failures

$failedRows

Detailed FFprobe metadata and machine-readable results are in `../../Labs/MPL-LAB-001-Base-Media/evidence/`. The large `.mkv` fixture files are intentionally excluded from Git.
"@
[IO.File]::WriteAllText((Join-Path $mediaRoot 'validation/validation-report.md'), $report, $encoding)

$finalAssessmentPath = Join-Path $labRoot 'reports/final-assessment.md'
$finalAssessment = if ($allPassed) {
    @"
# Final Assessment

**MPL-LAB-001 Base Media: Assessment Completed.** Both 30-minute synthetic fixtures passed the recorded container, codec, frame, bitrate, marker, and full-decode checks. Media-02 uses the same H.264 video packet payload sequence as Media-01; only the audio codec differs.

The assets are reusable controlled test fixtures, not production encoding recommendations. Video uses fixture-only H.264 High Profile/Level 3.1. No architecture decision or protocol/playback recommendation is made by this Lab.

Measured specifications, file sizes, SHA-256 checksums, marker offsets, and per-check outcomes are in [the validation report](../../../media/validation/validation-report.md) and each fixture's `metadata.json`.
"@
} else {
    @"
# Final Assessment

**MPL-LAB-001 Base Media — Assessment Incomplete.** At least one required validation check failed. The Lab is not ready for review as a validated fixture set. See [the validation report](../../media/validation/validation-report.md) and `evidence/validation-results.json` for failures.

No architecture recommendation or approved project decision is made.
"@
}
[IO.File]::WriteAllText($finalAssessmentPath, $finalAssessment, $encoding)

Write-Output ("Overall validation status: " + $overallStatus)
Write-Output ("Checks: " + $checks.Count + "; failures: " + $failures.Count)
if (-not $allPassed) {
    $failures | ForEach-Object { Write-Output ('FAIL: ' + $_) }
    exit 1
}
