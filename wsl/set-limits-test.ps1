<#
.SYNOPSIS
Runs set-limits.ps1 against throwaway user profiles. It never touches the real .wslconfig.
#>
$ErrorActionPreference = 'Stop'
$script:failed = 0
$realProfile = $env:USERPROFILE
$testRoot = Join-Path ([IO.Path]::GetTempPath()) "wsl-limits-test-$PID"

function Assert-Match([string] $Name, [string] $Actual, [string] $Pattern) {
    if ($Actual -match $Pattern) { "ok    $Name" }
    else { $script:failed++; "FAIL  $Name, got:`n$Actual" }
}

function New-Profile([string] $Config) {
    $folder = Join-Path $testRoot ([guid]::NewGuid())
    New-Item -ItemType Directory $folder | Out-Null
    if ($Config) { [IO.File]::WriteAllText((Join-Path $folder '.wslconfig'), $Config) }
    $folder
}

function Invoke-SetLimits([string] $Folder) {
    $env:USERPROFILE = $Folder
    try { powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'set-limits.ps1') | Out-Null }
    finally { $env:USERPROFILE = $realProfile }
    if ($LASTEXITCODE -ne 0) { throw "set-limits.ps1 exited with $LASTEXITCODE" }
    [IO.File]::ReadAllText((Join-Path $Folder '.wslconfig'))
}

try {
    $new = New-Profile
    $first = Invoke-SetLimits $new
    Assert-Match 'a new computer gets both limits' $first '\A\[wsl2\]\r\nmemory=\d+GB\r\nprocessors=\d+\r\n\z'
    Assert-Match 'the file starts without a byte-order mark' ([IO.File]::ReadAllBytes((Join-Path $new '.wslconfig'))[0]) '\A91\z'
    Assert-Match 'a second run changes nothing' (Invoke-SetLimits $new) "\A$([regex]::Escape($first))\z"

    $settings = "[wsl2]`r`n# memory=1GB`r`nswap=2GB`r`n`r`n[experimental]`r`nsparseVhd=true`r`n"
    Assert-Match 'other settings and sections stay' (Invoke-SetLimits (New-Profile $settings)) '\A\[wsl2\]\r\nmemory=\d+GB\r\nprocessors=\d+\r\n# memory=1GB\r\nswap=2GB\r\n\r\n\[experimental\]\r\nsparseVhd=true\r\n\z'

    Assert-Match 'a limit set by hand stays' (Invoke-SetLimits (New-Profile "[wsl2]`r`nMemory = 12GB`r`n")) '\A\[wsl2\]\r\nprocessors=\d+\r\nMemory = 12GB\r\n\z'

    Assert-Match 'a file without the section gets one' (Invoke-SetLimits (New-Profile "[experimental]`r`nsparseVhd=true")) '\A\[experimental\]\r\nsparseVhd=true\r\n\[wsl2\]\r\nmemory=\d+GB\r\nprocessors=\d+\r\n\z'
}
finally {
    if (Test-Path $testRoot) { Remove-Item -Recurse -Force $testRoot }
}

if ($script:failed) { "$script:failed failed"; exit 1 }
'all passed'
