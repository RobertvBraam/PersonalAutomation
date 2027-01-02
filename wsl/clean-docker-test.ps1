<#
.SYNOPSIS
Runs clean-docker.ps1 against throwaway volumes and containers. It needs Docker, never touches another volume and never stops Docker.
#>
$ErrorActionPreference = 'Stop'
$script:failed = 0
$prefix = "clean-docker-test-$PID"
$image = 'debian:stable-slim'

function Assert-That([string] $Name, [bool] $Holds) {
    if ($Holds) { "ok    $Name" }
    else { $script:failed++; "FAIL  $Name" }
}

function New-Volumes([object[]] $Volumes) {
    $mounts = $Volumes | ForEach-Object { '-v', "$prefix-$($_.Name):/v/$($_.Name)" }
    $touches = $Volumes | ForEach-Object { "touch -d '$($_.Written)' /v/$($_.Name)/$($_.File) && touch -a -d '$($_.Read)' /v/$($_.Name)/$($_.File)" }
    docker run --rm --network none @mounts $image sh -c ($touches -join ' && ')
    if ($LASTEXITCODE -ne 0) { throw 'The test volumes were not made.' }
}

function Test-Volume([string] $Name) { @(docker volume ls -q) -contains "$prefix-$Name" }

function Test-Container([string] $Name) { @(docker ps -a --format '{{.Names}}') -contains "$prefix-$Name" }

function Invoke-Clean([string] $Name = '*', [int] $UnusedDays = 7, [int] $ShrinkAboveGB = 1000000, [switch] $WhatIf) {
    $dryRun = @(if ($WhatIf) { '-WhatIf' })
    powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'clean-docker.ps1') -Name "$prefix-$Name" -UnusedDays $UnusedDays -ShrinkAboveGB $ShrinkAboveGB @dryRun
    if ($LASTEXITCODE -ne 0) { throw "clean-docker.ps1 exited with $LASTEXITCODE" }
}

$longAgo = (Get-Date).AddDays(-10).ToString('yyyy-MM-dd HH:mm')
$yesterday = (Get-Date).AddDays(-1).ToString('yyyy-MM-dd HH:mm')

try {
    New-Volumes @(
        @{ Name = 'old-build'; File = '.rustc_info.json'; Written = $longAgo; Read = $longAgo }
        @{ Name = 'old-downloads'; File = 'CACHEDIR.TAG'; Written = $longAgo; Read = $longAgo }
        @{ Name = 'old-data'; File = 'money.db'; Written = $longAgo; Read = $longAgo }
        @{ Name = 'new-build'; File = '.rustc_info.json'; Written = $yesterday; Read = $longAgo }
        @{ Name = 'read-build'; File = '.rustc_info.json'; Written = $longAgo; Read = $yesterday }
        @{ Name = 'stopped-build'; File = '.rustc_info.json'; Written = $longAgo; Read = $longAgo }
        @{ Name = 'running-build'; File = '.rustc_info.json'; Written = $longAgo; Read = $longAgo }
    )
    docker run --name "$prefix-stopped" -v "$prefix-stopped-build:/v" $image true
    docker run -d --name "$prefix-running" -v "$prefix-running-build:/v" $image sleep 600 | Out-Null

    $dryRun = (Invoke-Clean -ShrinkAboveGB 0 -WhatIf) -join "`n"
    Assert-That 'a dry run deletes nothing' (Test-Volume 'old-build')
    Assert-That 'Docker does not stop while a container without a restart policy runs' ($dryRun -match "busy with .*$prefix-running" -and $dryRun -notmatch 'Stop Docker')

    Invoke-Clean | Out-Null
    Assert-That 'an unused build goes' (-not (Test-Volume 'old-build'))
    Assert-That 'unused downloads go' (-not (Test-Volume 'old-downloads'))
    Assert-That 'old data stays' (Test-Volume 'old-data')
    Assert-That 'a build written yesterday stays' (Test-Volume 'new-build')
    Assert-That 'a build read yesterday stays' (Test-Volume 'read-build')
    Assert-That 'a build of a container that just stopped stays' ((Test-Volume 'stopped-build') -and (Test-Container 'stopped'))
    Assert-That 'a build of a running container stays' ((Test-Volume 'running-build') -and (Test-Container 'running'))

    $withContainer = (Invoke-Clean -Name 'stopped-build' -UnusedDays 0 -WhatIf) -join "`n"
    Assert-That 'a dry run names the container that goes too' ($withContainer -match "stopped-build and container $prefix-stopped" -and (Test-Container 'stopped'))

    Invoke-Clean -Name '*-build' -UnusedDays 0 | Out-Null
    Assert-That 'the container that held an unused build goes with it' (-not (Test-Volume 'stopped-build') -and -not (Test-Container 'stopped'))
    Assert-That 'a running container keeps its build, however short the time' ((Test-Volume 'running-build') -and (Test-Container 'running'))
    Assert-That 'old data stays, however short the time' (Test-Volume 'old-data')
}
finally {
    docker ps -aq --filter "name=$prefix" | ForEach-Object { docker rm -f $_ | Out-Null }
    docker volume ls -q --filter "name=$prefix" | ForEach-Object { docker volume rm $_ | Out-Null }
}

if ($script:failed) { "$script:failed failed"; exit 1 }
'all passed'
