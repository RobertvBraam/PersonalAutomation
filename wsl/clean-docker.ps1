<#
.SYNOPSIS
Deletes the Docker volumes with build output that nobody used for a week, and gives the space back to Windows.
.DESCRIPTION
A volume counts as build output when Cargo marked it as its own: .rustc_info.json for a build, CACHEDIR.TAG for downloads. Any other volume, such as one with a database, is never touched.
Used means that a file in it was read or written. A stopped container that still holds such a volume is deleted with it, unless it ran in that time.
Docker's disk file never shrinks by itself. When that gives back enough, the script stops Docker for it and starts it again, but not while a container without a restart policy or a Docker build is running, or while another WSL distribution is in use.
.PARAMETER UnusedDays
How many days a volume has to be unused.
.PARAMETER Name
Only the volumes with a name like this.
.PARAMETER ShrinkAboveGB
How much space shrinking has to give back before Docker is stopped for it.
.PARAMETER LogPath
Also writes what happens to the end of this file.
.PARAMETER Install
Cleans nothing now, but lets Windows run this script every day at 4:00 while you are signed in.
.EXAMPLE
powershell -ExecutionPolicy Bypass -File wsl\clean-docker.ps1 -WhatIf
Says what would be deleted, and deletes nothing.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(0, 3650)] [int] $UnusedDays = 7,
    [string] $Name = '*',
    [int] $ShrinkAboveGB = 50,
    [string] $LogPath,
    [switch] $Install
)
$ErrorActionPreference = 'Stop'

$diskFile = Join-Path $env:LOCALAPPDATA 'Docker\wsl\disk\docker_data.vhdx'
$diskInLinux = '/mnt/docker-desktop-disk'
$linuxWithGnuFind = 'debian:stable-slim'

Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

public static class VirtualDisk
{
    const uint MetaOperations = 0x00200000;

    [StructLayout(LayoutKind.Sequential)]
    struct StorageType { public uint DeviceId; public Guid VendorId; }

    [DllImport("virtdisk.dll", CharSet = CharSet.Unicode)]
    static extern int OpenVirtualDisk(ref StorageType type, string path, uint access, uint flags, IntPtr parameters, out IntPtr handle);

    [DllImport("virtdisk.dll")]
    static extern int CompactVirtualDisk(IntPtr handle, uint flags, IntPtr parameters, IntPtr overlapped);

    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr handle);

    public static void Shrink(string path)
    {
        var anyType = new StorageType();
        IntPtr handle;
        ThrowOnError(OpenVirtualDisk(ref anyType, path, MetaOperations, 0, IntPtr.Zero, out handle));
        try { ThrowOnError(CompactVirtualDisk(handle, 0, IntPtr.Zero, IntPtr.Zero)); }
        finally { CloseHandle(handle); }
    }

    static void ThrowOnError(int error) { if (error != 0) throw new Win32Exception(error); }
}
'@

function Assert-Ok([string] $Problem) { if ($LASTEXITCODE -ne 0) { throw $Problem } }

function Wait-Until([scriptblock] $Condition, [int] $Seconds) {
    $end = (Get-Date).AddSeconds($Seconds)
    while (-not (& $Condition)) {
        if ((Get-Date) -gt $end) { return $false }
        Start-Sleep -Seconds 3
    }
    $true
}

function Get-UnusedBuildVolumes {
    $volumes = @(docker volume ls -q | Where-Object { $_ -like $Name })
    Assert-Ok 'Docker does not answer. Start Docker Desktop and run this again.'
    if ($volumes.Count -eq 0) { return }
    $mounts = $volumes | ForEach-Object { '-v', "${_}:/volumes/${_}:ro" }
    $findUnused = "cd /volumes; for v in *; do [ -e `$v/.rustc_info.json ] || [ -e `$v/CACHEDIR.TAG ] || continue; used=`$(find `$v -type f '(' -mtime -$UnusedDays -o -atime -$UnusedDays ')' -print -quit) || continue; if [ -z `$used ]; then echo `$v; fi; done"
    docker run --rm --network none @mounts $linuxWithGnuFind sh -c $findUnused
    Assert-Ok 'The volumes could not be read.'
}

function Get-Holders([string] $Volume) {
    $ids = @(docker ps -aq --no-trunc --filter "volume=$Volume")
    Assert-Ok "Docker did not say which containers hold $Volume."
    foreach ($id in $ids) {
        $container = (docker inspect $id | Out-String | ConvertFrom-Json)[0]
        Assert-Ok "Container $id could not be read."
        $lastUse = @($container.Created, $container.State.StartedAt, $container.State.FinishedAt | ForEach-Object { [datetime] $_ }) | Sort-Object | Select-Object -Last 1
        [pscustomobject]@{
            Name  = $container.Name.TrimStart('/')
            InUse = $container.State.Running -or $lastUse -gt (Get-Date).AddDays(-$UnusedDays)
        }
    }
}

function Remove-UnusedBuildVolumes {
    foreach ($volume in @(Get-UnusedBuildVolumes)) {
        $holders = @(Get-Holders $volume)
        $inUse = @($holders | Where-Object InUse)
        if ($inUse.Count -gt 0) { "$volume stays, $($inUse[0].Name) used it."; continue }
        $names = @($holders | ForEach-Object { $_.Name })
        $what = (@($volume) + $names) -join ' and container '
        if (-not $PSCmdlet.ShouldProcess($what, 'Delete')) { continue }
        foreach ($container in $names) {
            docker rm $container | Out-Null
            Assert-Ok "Container $container was not deleted."
        }
        docker volume rm $volume | Out-Null
        Assert-Ok "$volume was not deleted."
        "Deleted $what"
    }
}

function Get-SpaceToGiveBack {
    $used = @(wsl.exe -d docker-desktop df -k $diskInLinux)[-1]
    Assert-Ok "Docker's disk could not be read."
    (Get-Item -LiteralPath $diskFile).Length - 1KB * [long] ($used -split '\s+')[2]
}

function Get-RunningWork {
    $ids = @(docker ps -q)
    Assert-Ok 'Docker did not say which containers run.'
    if ($ids.Count -gt 0) { docker inspect --format '{{if eq .HostConfig.RestartPolicy.Name \"no\"}}{{.Name}}{{end}}' $ids | Where-Object { $_ } }
    docker buildx history ls --filter status=running --format '{{.Name}}' | Where-Object { $_ }
}

function Get-LinuxNames([string[]] $Options) {
    (wsl.exe --list --quiet @Options) -replace "`0", '' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
}

function Test-OtherLinuxRuns {
    $others = @(Get-LinuxNames | Where-Object { $_ -ne 'docker-desktop' })
    @(Get-LinuxNames '--running' | Where-Object { $_ -in $others }).Count -gt 0
}

function Invoke-Shrink {
    'Stopping Docker to make its disk file smaller.'
    wsl.exe -d docker-desktop sh -c "sync; fstrim $diskInLinux"
    Assert-Ok 'The empty space could not be marked.'
    docker desktop stop | Out-Null
    try {
        Assert-Ok 'Docker did not stop.'
        if (-not (Wait-Until { -not (Test-OtherLinuxRuns) } 120)) { 'Another WSL distribution is in use, so the disk file stays as it is.'; return }
        wsl.exe --shutdown | Out-Null
        Assert-Ok 'WSL did not stop.'
        [void] (Wait-Until { try { [IO.File]::Open($diskFile, 'Open', 'ReadWrite', 'None').Close(); $true } catch { $false } } 60)
        [VirtualDisk]::Shrink($diskFile)
    }
    finally {
        docker desktop start | Out-Null
        Assert-Ok 'Docker did not start. Open Docker Desktop by hand.'
    }
}

function Restore-Space {
    $toGiveBack = Get-SpaceToGiveBack
    'Shrinking would give back {0:N0} GB.' -f ($toGiveBack / 1GB)
    if ($toGiveBack -lt $ShrinkAboveGB * 1GB) { return }
    $work = @(Get-RunningWork)
    if ($work.Count -gt 0) { "Docker is busy with $($work -join ', '), so the disk file stays as it is."; return }
    if ($PSCmdlet.ShouldProcess($diskFile, 'Stop Docker and shrink')) { Invoke-Shrink }
}

function Install-DailyRun {
    $log = Join-Path $env:USERPROFILE 'clean-docker.log'
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PSCommandPath`" -LogPath `"$log`""
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName 'Clean Docker' -Action $action -Trigger (New-ScheduledTaskTrigger -Daily -At '4:00') -Settings $settings -Force | Out-Null
    "Windows runs $PSCommandPath every day at 4:00. What it did is in $log."
}

if ($Install) { Install-DailyRun; exit 0 }

if ($LogPath) { Start-Transcript -LiteralPath $LogPath -Append | Out-Null }
try {
    Remove-UnusedBuildVolumes
    Restore-Space
    '{0:N0} GB free on {1}' -f ([IO.DriveInfo]::new($env:SystemDrive).AvailableFreeSpace / 1GB), $env:SystemDrive
}
finally {
    if ($LogPath) { Stop-Transcript | Out-Null }
}
