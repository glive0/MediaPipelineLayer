#requires -Version 5.1
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$publisherRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Split-Path -Parent $publisherRoot
$publisherScript = Join-Path $publisherRoot 'publisher.ps1'
$powershell = (Get-Command powershell.exe -CommandType Application -ErrorAction Stop).Source
$runtimeRoot = Join-Path $publisherRoot '.runtime'
$configPath = Join-Path ([IO.Path]::GetTempPath()) ('mpl-state-lifecycle-' + [Guid]::NewGuid().ToString('N') + '.json')
$resolvedPath = [IO.Path]::GetFullPath($configPath).ToLowerInvariant()
$sha256 = [Security.Cryptography.SHA256]::Create()
try {
    $pathHash = [BitConverter]::ToString($sha256.ComputeHash([Text.Encoding]::UTF8.GetBytes($resolvedPath))).Replace('-', '').Substring(0, 12).ToLowerInvariant()
} finally {
    $sha256.Dispose()
}
$safeName = [regex]::Replace([IO.Path]::GetFileNameWithoutExtension($resolvedPath), '[^A-Za-z0-9._-]', '_')
$sessionName = $safeName + '-' + $pathHash
$statePath = Join-Path $runtimeRoot ($sessionName + '.json')
$process = $null

try {
    '{}' | Set-Content -LiteralPath $configPath -Encoding UTF8
    $process = Start-Process -FilePath $powershell -ArgumentList @('-NoProfile', '-Command', 'Start-Sleep -Seconds 120') -WindowStyle Hidden -PassThru
    Start-Sleep -Milliseconds 300
    $process.Refresh()
    if ($process.HasExited) {
        throw 'Lifecycle test child process exited before status validation.'
    }

    New-Item -ItemType Directory -Force -Path $runtimeRoot | Out-Null
    [pscustomobject]@{
        processId = $process.Id
        startedAtUtc = $process.StartTime.ToUniversalTime().ToString('o')
        executable = [IO.Path]::GetFullPath($process.Path)
        stderrLog = ''
        stdoutLog = ''
        protocol = 'test'
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $statePath -Encoding UTF8

    $statusOutput = & $powershell -NoProfile -ExecutionPolicy Bypass -File $publisherScript -Action status -Config $configPath 2>&1
    $statusExit = $LASTEXITCODE
    $statusText = ($statusOutput | ForEach-Object { $_.ToString() }) -join "`n"
    if ($statusExit -ne 0 -or $statusText -notmatch ('Status: running \(PID ' + $process.Id)) {
        throw "Publisher status failed to recognize its live process under culture '$([Globalization.CultureInfo]::CurrentCulture.Name)':`n$statusText"
    }

    $stopOutput = & $powershell -NoProfile -ExecutionPolicy Bypass -File $publisherScript -Action stop -Config $configPath 2>&1
    $stopExit = $LASTEXITCODE
    $stopText = ($stopOutput | ForEach-Object { $_.ToString() }) -join "`n"
    $process.Refresh()
    if ($stopExit -ne 0 -or -not $process.HasExited -or $stopText -notmatch ('Status: stopped \(PID ' + $process.Id)) {
        throw "Publisher stop failed to terminate its live process under culture '$([Globalization.CultureInfo]::CurrentCulture.Name)':`n$stopText"
    }

    Write-Output ("Publisher process identity/status/stop culture regression: PASS ({0})" -f [Globalization.CultureInfo]::CurrentCulture.Name)
} finally {
    if ($null -ne $process) {
        $process.Refresh()
        if (-not $process.HasExited) {
            Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
        }
    }
    Remove-Item -LiteralPath $statePath -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $configPath -Force -ErrorAction SilentlyContinue
}
