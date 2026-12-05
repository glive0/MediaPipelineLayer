#requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$testScript = Join-Path $projectRoot 'publisher\tests\test-publisher.ps1'
$lifecycleTestScript = Join-Path $projectRoot 'publisher\tests\test-publisher-state.ps1'

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $testScript
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $lifecycleTestScript
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}
