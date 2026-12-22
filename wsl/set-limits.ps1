<#
.SYNOPSIS
Limits WSL, and with it Docker, to a quarter of this computer's memory and half of its processors.
.DESCRIPTION
Adds the limits to .wslconfig in the user's profile. A limit that is already there and every other setting stay as they are, so it is safe to run again.
#>
$ErrorActionPreference = 'Stop'

function Get-StandardLimits {
    $quarterOfMemory = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 4GB)
    $halfOfProcessors = [math]::Floor([Environment]::ProcessorCount / 2)
    [ordered]@{
        memory     = "$([math]::Max(4, $quarterOfMemory))GB"
        processors = "$([math]::Max(1, $halfOfProcessors))"
    }
}

function Get-Wsl2Keys([string[]] $Lines) {
    $section = ''
    foreach ($line in $Lines) {
        if ($line -match '^\s*\[\s*(.+?)\s*\]') { $section = $Matches[1] }
        elseif ($section -eq 'wsl2' -and $line -match '^\s*(\w+)\s*=') { $Matches[1] }
    }
}

function Add-ToWsl2Section([string[]] $Lines, [string[]] $Settings) {
    $inserted = $false
    foreach ($line in $Lines) {
        $line
        if (-not $inserted -and $line -match '^\s*\[\s*wsl2\s*\]') { $Settings; $inserted = $true }
    }
    if (-not $inserted) { '[wsl2]'; $Settings }
}

$path = Join-Path $env:USERPROFILE '.wslconfig'
$lines = @(if (Test-Path $path) { [IO.File]::ReadAllLines($path) })
$present = @(Get-Wsl2Keys $lines)
$limits = Get-StandardLimits
$missing = @($limits.Keys | Where-Object { $_ -notin $present } | ForEach-Object { "$_=$($limits[$_])" })

if ($missing.Count -eq 0) {
    "$path already limits WSL, nothing changed."
    exit 0
}

[IO.File]::WriteAllLines($path, [string[]] @(Add-ToWsl2Section $lines $missing))
"Added to ${path}: $($missing -join ', ')"
'WSL uses this after its next start. To restart it now, run: wsl --shutdown (this stops every WSL distribution and container).'
