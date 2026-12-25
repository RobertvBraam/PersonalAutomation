<#
.SYNOPSIS
Loads the guard that keeps browser tests from locking the Windows account into every Node process of this user.
.DESCRIPTION
Copies blank-password-guard.cjs into the user's profile and adds it to the user's NODE_OPTIONS. What is already in NODE_OPTIONS stays, so it is safe to run again.
#>
$ErrorActionPreference = 'Stop'

$guard = Join-Path $env:USERPROFILE '.chrome-blank-password-guard.cjs'
Copy-Item (Join-Path $PSScriptRoot 'blank-password-guard.cjs') $guard -Force

$require = '--require "{0}"' -f ($guard -replace '\\', '/')
$options = [Environment]::GetEnvironmentVariable('NODE_OPTIONS', 'User')
if ("$options".Contains($require)) {
    "NODE_OPTIONS already loads $guard. The file was refreshed, nothing else changed."
    exit 0
}

[Environment]::SetEnvironmentVariable('NODE_OPTIONS', "$options $require".Trim(), 'User')
"Added to the NODE_OPTIONS of this account: $require"
'Programs read it when they start: restart open terminals, editors and Claude Code.'
