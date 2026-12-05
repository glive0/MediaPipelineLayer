#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('validate', 'start', 'stop', 'restart', 'status')]
    [string]$Action,

    [Parameter(Mandatory = $true)]
    [string]$Config
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:PublisherRoot = $PSScriptRoot
$script:ProjectRoot = Split-Path -Parent $PSScriptRoot
$script:RuntimeRoot = Join-Path $PSScriptRoot '.runtime'
$script:ConfigLoaded = $false
$script:AdapterValidated = $false

function Get-PropertyValue {
    param(
        [object]$Object,
        [string]$Name,
        [object]$Default = $null
    )

    if ($null -ne $Object -and $Object.PSObject.Properties.Name -contains $Name) {
        return $Object.$Name
    }

    return $Default
}

function Resolve-ConfiguredPath {
    param([string]$Path)

    if ([IO.Path]::IsPathRooted($Path)) {
        return [IO.Path]::GetFullPath($Path)
    }

    return [IO.Path]::GetFullPath((Join-Path $script:ProjectRoot $Path))
}

function Get-ConfigPath {
    param([string]$Path)

    if ([IO.Path]::IsPathRooted($Path)) {
        return [IO.Path]::GetFullPath($Path)
    }

    return [IO.Path]::GetFullPath((Join-Path (Get-Location).Path $Path))
}

function Get-Config {
    param([string]$Path)

    $resolvedPath = Get-ConfigPath -Path $Path
    if (-not (Test-Path -LiteralPath $resolvedPath -PathType Leaf)) {
        throw "Configuration file not found: $resolvedPath"
    }

    try {
        $configuration = Get-Content -LiteralPath $resolvedPath -Raw | ConvertFrom-Json
    } catch {
        throw "Configuration file is not valid JSON: $($_.Exception.Message)"
    }

    return $configuration
}

function Get-StateFilePath {
    param([string]$Path)

    return Join-Path $script:RuntimeRoot ((Get-SessionName -Path $Path) + '.json')
}

function Get-SessionName {
    param([string]$Path)

    $resolvedPath = (Get-ConfigPath -Path $Path).ToLowerInvariant()
    $configBaseName = [IO.Path]::GetFileNameWithoutExtension($resolvedPath)
    $safeName = [regex]::Replace($configBaseName, '[^A-Za-z0-9._-]', '_')
    $sha256 = [Security.Cryptography.SHA256]::Create()
    try {
        $pathHash = [BitConverter]::ToString($sha256.ComputeHash([Text.Encoding]::UTF8.GetBytes($resolvedPath))).Replace('-', '').Substring(0, 12).ToLowerInvariant()
    } finally {
        $sha256.Dispose()
    }

    return $safeName + '-' + $pathHash
}

function Get-State {
    param([string]$Path)

    $statePath = Get-StateFilePath -Path $Path
    if (-not (Test-Path -LiteralPath $statePath -PathType Leaf)) {
        return $null
    }

    try {
        return Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
    } catch {
        throw "Session state is unreadable at '$statePath': $($_.Exception.Message)"
    }
}

function Save-State {
    param(
        [string]$Path,
        [object]$State
    )

    New-Item -ItemType Directory -Force -Path $script:RuntimeRoot | Out-Null
    $statePath = Get-StateFilePath -Path $Path
    $State | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $statePath -Encoding UTF8
}

function Get-ProcessForState {
    param([object]$State)

    try {
        $process = Get-Process -Id ([int]$State.processId) -ErrorAction Stop
    } catch [Microsoft.PowerShell.Commands.ProcessCommandException] {
        return $null
    }

    $actualStart = $process.StartTime.ToUniversalTime()
    # ConvertFrom-Json can deserialize ISO-8601 timestamps as DateTime. Avoid
    # stringifying that value and reparsing it under the machine's current culture.
    if ($State.startedAtUtc -is [DateTime]) {
        $recordedStart = $State.startedAtUtc.ToUniversalTime()
    } else {
        $recordedStart = [DateTime]::Parse(
            [string]$State.startedAtUtc,
            [Globalization.CultureInfo]::InvariantCulture,
            [Globalization.DateTimeStyles]::RoundtripKind
        ).ToUniversalTime()
    }
    if ([Math]::Abs(($actualStart - $recordedStart).TotalSeconds) -gt 3) {
        return $null
    }

    if ($process.Path -and
        [IO.Path]::GetFullPath($process.Path) -ne [IO.Path]::GetFullPath([string]$State.executable)) {
        return $null
    }

    return $process
}

function ConvertTo-WindowsArgument {
    param([string]$Value)

    $builder = New-Object System.Text.StringBuilder
    [void]$builder.Append([char]34)
    $backslashCount = 0
    foreach ($character in $Value.ToCharArray()) {
        if ([int]$character -eq 92) {
            $backslashCount++
        } elseif ([int]$character -eq 34) {
            [void]$builder.Append([char]92, (2 * $backslashCount) + 1)
            [void]$builder.Append([char]34)
            $backslashCount = 0
        } else {
            if ($backslashCount -gt 0) {
                [void]$builder.Append([char]92, $backslashCount)
                $backslashCount = 0
            }
            [void]$builder.Append($character)
        }
    }

    if ($backslashCount -gt 0) {
        [void]$builder.Append([char]92, 2 * $backslashCount)
    }
    [void]$builder.Append([char]34)
    return $builder.ToString()
}

function Get-RequiredString {
    param(
        [object]$Object,
        [string]$Name,
        [string]$Context
    )

    $value = Get-PropertyValue -Object $Object -Name $Name
    if ($null -eq $value -or [string]::IsNullOrWhiteSpace([string]$value)) {
        throw "Missing required setting '$Context.$Name'."
    }

    return [string]$value
}

function Add-QueryParameter {
    param(
        [System.Collections.Generic.List[string]]$Parts,
        [string]$Name,
        [object]$Value
    )

    if ($null -ne $Value -and -not [string]::IsNullOrWhiteSpace([string]$Value)) {
        $Parts.Add(([Uri]::EscapeDataString($Name) + '=' + [Uri]::EscapeDataString([string]$Value)))
    }
}

function Get-AdapterConfiguration {
    param([object]$ConfigObject)

    $protocol = (Get-RequiredString -Object $ConfigObject -Name 'protocol' -Context 'config').ToLowerInvariant()
    if ($protocol -notin @('rtmp', 'rtmps', 'srt', 'whip')) {
        throw "Unsupported protocol '$protocol'. Choose rtmp, rtmps, srt, or whip."
    }

    $whip = $null
    $requiredProtocol = $protocol
    if ($protocol -eq 'whip') {
        $whip = Get-PropertyValue -Object $ConfigObject -Name 'whip'
        $endpoint = Get-RequiredString -Object $whip -Name 'endpoint' -Context 'whip'
        $endpointUri = $null
        if (-not [Uri]::TryCreate($endpoint, [UriKind]::Absolute, [ref]$endpointUri) -or
            $endpointUri.Scheme -notin @('http', 'https')) {
            throw 'WHIP endpoint must be an absolute HTTP or HTTPS URL.'
        }
        $requiredProtocol = $endpointUri.Scheme
    }

    $sourceValue = Get-RequiredString -Object $ConfigObject -Name 'mediaSource' -Context 'config'
    $sourcePath = Resolve-ConfiguredPath -Path $sourceValue
    if (-not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) {
        throw "Media source not found: $sourcePath. Obtain the canonical fixture using the instructions in media\generation\README.md."
    }

    $ffmpegCommand = Get-Command ffmpeg.exe -CommandType Application -ErrorAction SilentlyContinue
    if (-not $ffmpegCommand) {
        $ffmpegCommand = Get-Command ffmpeg -CommandType Application -ErrorAction SilentlyContinue
    }
    if (-not $ffmpegCommand) {
        throw 'FFmpeg executable was not found on PATH.'
    }
    $ffmpegPath = $ffmpegCommand.Source

    $protocolOutput = (& $ffmpegPath -hide_banner -protocols 2>&1 | Out-String)
    if ($LASTEXITCODE -ne 0) {
        throw "Could not inspect FFmpeg protocols at '$ffmpegPath'."
    }
    if ($protocolOutput -notmatch ('(?m)^\s*' + [regex]::Escape($requiredProtocol) + '\s*$')) {
        throw "Installed FFmpeg '$ffmpegPath' does not advertise the required '$requiredProtocol' transport protocol for $protocol."
    }

    $destination = $null
    $format = $null
    $arguments = New-Object 'System.Collections.Generic.List[string]'
    $adapterOptions = New-Object 'System.Collections.Generic.List[string]'
    $arguments.AddRange([string[]]@('-hide_banner', '-nostdin', '-nostats', '-loglevel', 'info', '-re', '-stream_loop', '-1', '-i', $sourcePath, '-map', '0:v:0', '-map', '0:a:0?'))

    $video = Get-PropertyValue -Object $ConfigObject -Name 'video' -Default ([pscustomobject]@{})
    $audio = Get-PropertyValue -Object $ConfigObject -Name 'audio' -Default ([pscustomobject]@{})

    $videoCodec = [string](Get-PropertyValue -Object $video -Name 'codec' -Default 'copy')
    if ($videoCodec -eq 'copy') {
        foreach ($setting in @('bitrateKbps', 'preset', 'width', 'height', 'frameRate', 'pixelFormat')) {
            if ($null -ne (Get-PropertyValue -Object $video -Name $setting)) {
                throw "Video setting '$setting' requires a video encoder; set video.codec to an available encoder instead of copy."
            }
        }
        $arguments.AddRange([string[]]@('-c:v', 'copy'))
    } else {
        $encoders = (& $ffmpegPath -hide_banner -encoders 2>&1 | Out-String)
        if ($LASTEXITCODE -ne 0 -or $encoders -notmatch ('(?m)^\s*\S+\s+' + [regex]::Escape($videoCodec) + '\s')) {
            throw "Configured video encoder '$videoCodec' is not available in FFmpeg."
        }
        $arguments.AddRange([string[]]@('-c:v', $videoCodec))
        $videoBitrate = Get-PropertyValue -Object $video -Name 'bitrateKbps'
        if ($null -ne $videoBitrate) {
            $arguments.AddRange([string[]]@('-b:v', ([string]$videoBitrate + 'k')))
        }
        $videoPreset = Get-PropertyValue -Object $video -Name 'preset'
        if ($null -ne $videoPreset) {
            $arguments.AddRange([string[]]@('-preset', [string]$videoPreset))
        }
        $width = Get-PropertyValue -Object $video -Name 'width'
        $height = Get-PropertyValue -Object $video -Name 'height'
        if (($null -eq $width) -ne ($null -eq $height)) {
            throw 'Set both video.width and video.height when resizing.'
        }
        if ($null -ne $width) {
            if ([int]$width -lt 1 -or [int]$height -lt 1) {
                throw 'Video width and height must be positive integers.'
            }
            $arguments.AddRange([string[]]@('-vf', ('scale={0}:{1}' -f [int]$width, [int]$height)))
        }
        $frameRate = Get-PropertyValue -Object $video -Name 'frameRate'
        if ($null -ne $frameRate) {
            $arguments.AddRange([string[]]@('-r', [string]$frameRate))
        }
        $pixelFormat = Get-PropertyValue -Object $video -Name 'pixelFormat'
        if ($null -ne $pixelFormat) {
            $arguments.AddRange([string[]]@('-pix_fmt', [string]$pixelFormat))
        }
    }

    $audioCodec = [string](Get-PropertyValue -Object $audio -Name 'codec' -Default 'copy')
    if ($audioCodec -eq 'copy') {
        foreach ($setting in @('bitrateKbps', 'sampleRate', 'channels')) {
            if ($null -ne (Get-PropertyValue -Object $audio -Name $setting)) {
                throw "Audio setting '$setting' requires an audio encoder; set audio.codec to an available encoder instead of copy."
            }
        }
        $arguments.AddRange([string[]]@('-c:a', 'copy'))
    } else {
        $encoders = (& $ffmpegPath -hide_banner -encoders 2>&1 | Out-String)
        if ($LASTEXITCODE -ne 0 -or $encoders -notmatch ('(?m)^\s*\S+\s+' + [regex]::Escape($audioCodec) + '\s')) {
            throw "Configured audio encoder '$audioCodec' is not available in FFmpeg."
        }
        $arguments.AddRange([string[]]@('-c:a', $audioCodec))
        $audioBitrate = Get-PropertyValue -Object $audio -Name 'bitrateKbps'
        if ($null -ne $audioBitrate) {
            $arguments.AddRange([string[]]@('-b:a', ([string]$audioBitrate + 'k')))
        }
        $sampleRate = Get-PropertyValue -Object $audio -Name 'sampleRate'
        if ($null -ne $sampleRate) {
            $arguments.AddRange([string[]]@('-ar', [string]$sampleRate))
        }
        $channels = Get-PropertyValue -Object $audio -Name 'channels'
        if ($null -ne $channels) {
            $arguments.AddRange([string[]]@('-ac', [string]$channels))
        }
    }

    if ($protocol -eq 'whip') {
        $ffprobeCommand = Get-Command ffprobe.exe -CommandType Application -ErrorAction SilentlyContinue
        if (-not $ffprobeCommand) {
            $ffprobeCommand = Get-Command ffprobe -CommandType Application -ErrorAction SilentlyContinue
        }
        if (-not $ffprobeCommand) {
            throw 'WHIP source validation requires ffprobe on PATH to inspect the input codecs.'
        }

        $probeOutput = (& $ffprobeCommand.Source -v error -show_entries 'stream=codec_type,codec_name' -of json $sourcePath 2>&1 | Out-String)
        if ($LASTEXITCODE -ne 0) {
            throw "Could not inspect WHIP source codecs with '$($ffprobeCommand.Source)': $probeOutput"
        }
        try {
            $sourceStreams = $probeOutput | ConvertFrom-Json
        } catch {
            throw "Could not parse WHIP source codec metadata: $($_.Exception.Message)"
        }

        $sourceVideoCodec = ($sourceStreams.streams | Where-Object { $_.codec_type -eq 'video' } | Select-Object -First 1).codec_name
        $sourceAudioCodec = ($sourceStreams.streams | Where-Object { $_.codec_type -eq 'audio' } | Select-Object -First 1).codec_name
        if (-not $sourceVideoCodec -or -not $sourceAudioCodec) {
            throw 'WHIP requires one video and one audio stream in the selected media source.'
        }

        if ($videoCodec -eq 'copy') {
            $whipVideoCodec = $sourceVideoCodec
        } elseif ($videoCodec -eq 'libx264') {
            $whipVideoCodec = 'h264'
        } else {
            throw "This FFmpeg WHIP adapter accepts H.264 video only; use video.codec 'copy' with an H.264 source or 'libx264'."
        }
        if ($audioCodec -eq 'copy') {
            $whipAudioCodec = $sourceAudioCodec
        } elseif ($audioCodec -in @('libopus', 'opus')) {
            $whipAudioCodec = 'opus'
        } else {
            throw "This FFmpeg WHIP adapter accepts Opus audio only; use audio.codec 'copy' with an Opus source or 'libopus'."
        }
        if ($whipVideoCodec -ne 'h264' -or $whipAudioCodec -ne 'opus') {
            throw "FFmpeg WHIP requires H.264 video and Opus audio; source/selected codecs are '$whipVideoCodec' and '$whipAudioCodec'."
        }
    }

    switch ($protocol) {
        { $_ -in 'rtmp', 'rtmps' } {
            $srs = Get-PropertyValue -Object $ConfigObject -Name 'srs'
            $hostName = Get-RequiredString -Object $srs -Name 'host' -Context 'srs'
            $port = [int](Get-PropertyValue -Object $srs -Name 'port' -Default $(if ($protocol -eq 'rtmp') { 1935 } else { 443 }))
            $application = Get-RequiredString -Object $srs -Name 'application' -Context 'srs'
            $streamName = Get-RequiredString -Object $srs -Name 'streamName' -Context 'srs'
            if ($port -lt 1 -or $port -gt 65535) {
                throw 'SRS port must be between 1 and 65535.'
            }

            $scheme = $protocol
            $queryParts = New-Object 'System.Collections.Generic.List[string]'
            $queryParameters = Get-PropertyValue -Object $srs -Name 'queryParameters'
            if ($null -ne $queryParameters) {
                foreach ($property in $queryParameters.PSObject.Properties) {
                    Add-QueryParameter -Parts $queryParts -Name $property.Name -Value $property.Value
                }
            }
            if ($protocol -eq 'rtmps') {
                $tls = Get-PropertyValue -Object $srs -Name 'tls' -Default ([pscustomobject]@{})
                $verifyPeer = [bool](Get-PropertyValue -Object $tls -Name 'verifyPeer' -Default $true)
                $arguments.AddRange([string[]]@('-tls_verify', $(if ($verifyPeer) { '1' } else { '0' })))
                $adapterOptions.Add(('tlsVerify={0}' -f $verifyPeer.ToString().ToLowerInvariant()))
                $caFile = Get-PropertyValue -Object $tls -Name 'caFile'
                if ($caFile) {
                    $resolvedCaFile = Resolve-ConfiguredPath -Path ([string]$caFile)
                    if (-not (Test-Path -LiteralPath $resolvedCaFile -PathType Leaf)) {
                        throw "RTMPS CA file not found: $resolvedCaFile"
                    }
                    $arguments.AddRange([string[]]@('-ca_file', $resolvedCaFile))
                }
            }
            if ($queryParts.Count -gt 0) {
                $query = '?' + ($queryParts -join '&')
            } else {
                $query = ''
            }

            $destination = '{0}://{1}:{2}/{3}/{4}{5}' -f $scheme, $hostName, $port, [Uri]::EscapeDataString($application), [Uri]::EscapeDataString($streamName), $query
            $format = 'flv'
            $arguments.AddRange([string[]]@('-f', $format, $destination))
        }
        'srt' {
            $srt = Get-PropertyValue -Object $ConfigObject -Name 'srt'
            $hostName = Get-RequiredString -Object $srt -Name 'host' -Context 'srt'
            $port = [int](Get-PropertyValue -Object $srt -Name 'port' -Default 9000)
            if ($port -lt 1 -or $port -gt 65535) {
                throw 'SRT port must be between 1 and 65535.'
            }
            $queryParts = New-Object 'System.Collections.Generic.List[string]'
            $srtMode = Get-PropertyValue -Object $srt -Name 'mode' -Default 'caller'
            $srtTransType = Get-PropertyValue -Object $srt -Name 'transType' -Default 'live'
            $streamId = Get-PropertyValue -Object $srt -Name 'streamId'
            Add-QueryParameter -Parts $queryParts -Name 'mode' -Value $srtMode
            Add-QueryParameter -Parts $queryParts -Name 'transtype' -Value $srtTransType
            Add-QueryParameter -Parts $queryParts -Name 'streamid' -Value $streamId
            $adapterOptions.Add(('mode={0}; transType={1}; streamIdConfigured={2}' -f $srtMode, $srtTransType, [bool]$streamId))
            $latencyMs = Get-PropertyValue -Object $srt -Name 'latencyMs'
            if ($null -ne $latencyMs) {
                Add-QueryParameter -Parts $queryParts -Name 'latency' -Value ([int64]$latencyMs * 1000)
                $adapterOptions.Add(('latencyMs={0}' -f $latencyMs))
            }
            $passphrase = Get-PropertyValue -Object $srt -Name 'passphrase'
            if ($passphrase) {
                Add-QueryParameter -Parts $queryParts -Name 'passphrase' -Value $passphrase
                Add-QueryParameter -Parts $queryParts -Name 'pbkeylen' -Value (Get-PropertyValue -Object $srt -Name 'keyLength' -Default 16)
                $adapterOptions.Add('encryption=enabled')
            }
            $destination = 'srt://{0}:{1}?{2}' -f $hostName, $port, ($queryParts -join '&')
            $format = 'mpegts'
            $arguments.AddRange([string[]]@('-f', $format, $destination))
        }
        'whip' {
            $handshakeTimeout = [int](Get-PropertyValue -Object $whip -Name 'handshakeTimeoutMs' -Default 5000)
            if ($handshakeTimeout -lt -1) {
                throw 'WHIP handshakeTimeoutMs must be -1 or greater.'
            }
            $arguments.AddRange([string[]]@('-handshake_timeout', [string]$handshakeTimeout))
            $adapterOptions.Add(('handshakeTimeoutMs={0}' -f $handshakeTimeout))

            $packetSize = [int](Get-PropertyValue -Object $whip -Name 'packetSize' -Default 1200)
            if ($packetSize -lt 1) {
                throw 'WHIP packetSize must be a positive integer.'
            }
            $arguments.AddRange([string[]]@('-pkt_size', [string]$packetSize))
            $adapterOptions.Add(('packetSize={0}' -f $packetSize))

            $timeout = Get-PropertyValue -Object $whip -Name 'timeout'
            if ($timeout) {
                $arguments.AddRange([string[]]@('-timeout', [string]$timeout))
                $adapterOptions.Add(('timeout={0}' -f $timeout))
            }
            $authorization = Get-PropertyValue -Object $whip -Name 'bearerToken'
            if ($authorization) {
                $arguments.AddRange([string[]]@('-authorization', [string]$authorization))
            }
            $adapterOptions.Add(('bearerTokenConfigured={0}' -f ([bool]$authorization).ToString().ToLowerInvariant()))

            $tls = Get-PropertyValue -Object $whip -Name 'tls' -Default ([pscustomobject]@{})
            if ($endpointUri.Scheme -eq 'https') {
                $verifyPeer = [bool](Get-PropertyValue -Object $tls -Name 'verifyPeer' -Default $true)
                $arguments.AddRange([string[]]@('-tls_verify', $(if ($verifyPeer) { '1' } else { '0' })))
                $adapterOptions.Add(('tlsVerify={0}' -f $verifyPeer.ToString().ToLowerInvariant()))
                $caFile = Get-PropertyValue -Object $tls -Name 'caFile'
                if ($caFile) {
                    $resolvedCaFile = Resolve-ConfiguredPath -Path ([string]$caFile)
                    if (-not (Test-Path -LiteralPath $resolvedCaFile -PathType Leaf)) {
                        throw "WHIP TLS CA file not found: $resolvedCaFile"
                    }
                    $arguments.AddRange([string[]]@('-ca_file', $resolvedCaFile))
                }
            }

            $dtlsActive = [bool](Get-PropertyValue -Object $whip -Name 'dtlsActive' -Default $false)
            if ($dtlsActive) {
                $arguments.AddRange([string[]]@('-whip_flags', 'dtls_active'))
            }
            $certFile = Get-PropertyValue -Object $whip -Name 'certFile'
            $keyFile = Get-PropertyValue -Object $whip -Name 'keyFile'
            if ([bool]$certFile -ne [bool]$keyFile) {
                throw 'WHIP DTLS certFile and keyFile must be configured together.'
            }
            if ($certFile) {
                $resolvedCertFile = Resolve-ConfiguredPath -Path ([string]$certFile)
                $resolvedKeyFile = Resolve-ConfiguredPath -Path ([string]$keyFile)
                if (-not (Test-Path -LiteralPath $resolvedCertFile -PathType Leaf)) {
                    throw "WHIP DTLS certificate file not found: $resolvedCertFile"
                }
                if (-not (Test-Path -LiteralPath $resolvedKeyFile -PathType Leaf)) {
                    throw "WHIP DTLS key file not found: $resolvedKeyFile"
                }
                $arguments.AddRange([string[]]@('-cert_file', $resolvedCertFile, '-key_file', $resolvedKeyFile))
            }

            $destination = $endpoint
            $format = 'whip'
            $arguments.AddRange([string[]]@('-f', $format, $destination))
        }
    }

    $muxers = (& $ffmpegPath -hide_banner -muxers 2>&1 | Out-String)
    if ($LASTEXITCODE -ne 0 -or $muxers -notmatch ('(?m)^\s*[D E]{2}\s+' + [regex]::Escape($format) + '\s')) {
        throw "Installed FFmpeg does not provide the required '$format' output muxer."
    }

    return [pscustomobject]@{
        Protocol = $protocol
        Adapter = 'FFmpeg'
        Executable = $ffmpegPath
        Source = $sourcePath
        Destination = $destination
        OutputFormat = $format
        Arguments = $arguments.ToArray()
        AdapterOptions = $adapterOptions.ToArray()
    }
}

function Write-RecentLog {
    param([string]$Path)

    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        Write-Output 'Recent client log:'
        Get-Content -LiteralPath $Path -Tail 15 | ForEach-Object { Write-Output $_ }
    }
}

function Invoke-Status {
    param([string]$ConfigPath)

    $state = Get-State -Path $ConfigPath
    if ($null -eq $state) {
        Write-Output 'Status: stopped (no publisher session state found).'
        return
    }

    $process = Get-ProcessForState -State $state
    if ($null -eq $process) {
        Write-Output ('Status: stopped (last process ID {0} is no longer running).' -f $state.processId)
        Write-Output ('Last client log: {0}' -f $state.stderrLog)
        return
    }

    Write-Output ('Status: running (PID {0}; protocol {1}; started {2} UTC).' -f $process.Id, $state.protocol, $state.startedAtUtc)
    Write-Output ('Client log: {0}' -f $state.stderrLog)
}

function Stop-Publisher {
    param([string]$ConfigPath)

    $state = Get-State -Path $ConfigPath
    if ($null -eq $state) {
        Write-Output 'Status: already stopped (no publisher session state found).'
        return
    }

    $process = Get-ProcessForState -State $state
    if ($null -eq $process) {
        Remove-Item -LiteralPath (Get-StateFilePath -Path $ConfigPath) -Force
        Write-Output 'Status: already stopped; stale session state was removed.'
        return
    }

    Stop-Process -Id $process.Id -ErrorAction Stop
    $process.WaitForExit(5000) | Out-Null
    if (-not $process.HasExited) {
        throw "Publisher process $($process.Id) did not stop within 5 seconds."
    }

    Remove-Item -LiteralPath (Get-StateFilePath -Path $ConfigPath) -Force
    Write-Output ('Status: stopped (PID {0}).' -f $process.Id)
}

function Start-Publisher {
    param(
        [string]$ConfigPath,
        [object]$ConfigObject
    )

    $adapter = Get-AdapterConfiguration -ConfigObject $ConfigObject
    $script:AdapterValidated = $true

    $existingState = Get-State -Path $ConfigPath
    if ($null -ne $existingState -and $null -ne (Get-ProcessForState -State $existingState)) {
        throw "A publisher session for this configuration is already running (PID $($existingState.processId)). Use -Action restart or stop first."
    }
    if ($null -ne $existingState) {
        Remove-Item -LiteralPath (Get-StateFilePath -Path $ConfigPath) -Force
    }

    New-Item -ItemType Directory -Force -Path $script:RuntimeRoot | Out-Null
    $sessionName = Get-SessionName -Path $ConfigPath
    $stderrLog = Join-Path $script:RuntimeRoot ($sessionName + '.ffmpeg.log')
    $stdoutLog = Join-Path $script:RuntimeRoot ($sessionName + '.stdout.log')

    $argumentLine = ($adapter.Arguments | ForEach-Object { ConvertTo-WindowsArgument -Value ([string]$_) }) -join ' '

    try {
        $process = Start-Process -FilePath $adapter.Executable -ArgumentList $argumentLine -PassThru -WindowStyle Hidden -RedirectStandardError $stderrLog -RedirectStandardOutput $stdoutLog
    } catch {
        throw "Could not start FFmpeg: $($_.Exception.Message)"
    }

    Start-Sleep -Seconds 2
    $process.Refresh()
    if ($process.HasExited) {
        Write-RecentLog -Path $stderrLog
        throw "FFmpeg exited during startup with code $($process.ExitCode). Review '$stderrLog'."
    }

    $state = [pscustomobject]@{
        processId = $process.Id
        startedAtUtc = $process.StartTime.ToUniversalTime().ToString('o')
        executable = $adapter.Executable
        protocol = $adapter.Protocol
        stderrLog = $stderrLog
        stdoutLog = $stdoutLog
    }
    try {
        Save-State -Path $ConfigPath -State $state
    } catch {
        Stop-Process -Id $process.Id -ErrorAction SilentlyContinue
        throw "Could not save publisher session state; attempted to stop FFmpeg PID $($process.Id): $($_.Exception.Message)"
    }

    Write-Output ('Publisher process is running (PID {0}; protocol {1}).' -f $process.Id, $adapter.Protocol)
    Write-Output 'This confirms a running local client only; it does not confirm SRS ingestion.'
    Write-Output ('FFmpeg log: {0}' -f $stderrLog)
}

try {
    $configObject = Get-Config -Path $Config
    $script:ConfigLoaded = $true

    switch ($Action) {
        'validate' {
            $adapter = Get-AdapterConfiguration -ConfigObject $configObject
            $script:AdapterValidated = $true
            Write-Output ('Configuration valid; adapter available: {0}; protocol: {1}; output muxer: {2}.' -f $adapter.Adapter, $adapter.Protocol, $adapter.OutputFormat)
            Write-Output ('Output destination (query omitted): {0}' -f $adapter.Destination.Split('?')[0])
            if ($adapter.AdapterOptions.Count -gt 0) {
                Write-Output ('Protocol options prepared: {0}' -f ($adapter.AdapterOptions -join '; '))
            }
            Write-Output ('Media source: {0}' -f $adapter.Source)
            Write-Output 'No network connection was attempted.'
        }
        'start' {
            Start-Publisher -ConfigPath $Config -ConfigObject $configObject
        }
        'stop' {
            Stop-Publisher -ConfigPath $Config
        }
        'restart' {
            Stop-Publisher -ConfigPath $Config
            Start-Publisher -ConfigPath $Config -ConfigObject $configObject
        }
        'status' {
            Invoke-Status -ConfigPath $Config
        }
    }
    exit 0
} catch {
    $message = $_.Exception.Message
    if ($message -like 'WHIP is not available*') {
        [Console]::Error.WriteLine("Unsupported capability: $message")
        exit 3
    }
    if (-not $script:ConfigLoaded -or
        $Action -eq 'validate' -or
        ($Action -in @('start', 'restart') -and -not $script:AdapterValidated)) {
        [Console]::Error.WriteLine("Configuration or capability error: $message")
        exit 2
    }
    [Console]::Error.WriteLine("Publisher error: $message")
    exit 4
}
