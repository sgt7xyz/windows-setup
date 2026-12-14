#!/usr/bin/env pwsh

# ---------------------------------------------------------------
# File:     bootstrap.ps1
# Purpose:  One-time setup for script signing. Normally started by bootstrap.cmd, which requests
#           administrator rights. It installs the git clean filter, signs and trusts the scripts
#           machine-wide, checks the result, and opens the setup menu under AllSigned.
# Project:  windows-setup
# Author:   SGT7 LLC
# ---------------------------------------------------------------

param(
    # Stop after signing instead of opening the setup menu (used for testing)
    [switch]$NoMenu
)

# Native tools (git, powershell.exe) write warnings to stderr; check exit codes instead of stopping
$ErrorActionPreference = 'Continue'

$RepoDir = Split-Path -Parent $PSScriptRoot
$LogDir = Join-Path $RepoDir 'logs'
$LogFile = Join-Path $LogDir 'bootstrap.log'
New-Item -Path $LogDir -ItemType Directory -Force | Out-Null

function Write-BootstrapLog {
    param([string]$Message)
    Write-Host $Message
    Add-Content -Path $LogFile -Value "$(Get-Date -Format o) $Message" -Encoding UTF8
}

Write-BootstrapLog "Bootstrap started for $env:USERDOMAIN\$env:USERNAME"

$IsAdmin = [Security.Principal.WindowsIdentity]::GetCurrent().Groups -contains 'S-1-5-32-544'
if (-not $IsAdmin) {
    Write-BootstrapLog "ERROR: administrator rights are required. Run bootstrap.cmd, which asks for them."
    exit 1
}

# 1. Git clean filter: commits store the unsigned scripts, so signature blocks never reach the repo
$GitDir = Join-Path $RepoDir '.git'
if (Test-Path $GitDir) {
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $FilterScript = (Join-Path $PSScriptRoot 'strip-signature.sh') -replace '\\', '/'
        & git -C $RepoDir config filter.signature.clean "sh `"$FilterScript`""
        & git -C $RepoDir config filter.signature.required false
        if ($LASTEXITCODE -eq 0) {
            Write-BootstrapLog "Git clean filter configured. Signature blocks stay out of commits."
        } else {
            Write-BootstrapLog "WARNING: could not configure the git clean filter (exit $LASTEXITCODE)."
        }
    } else {
        Write-BootstrapLog "WARNING: git is not installed, so the clean filter was not configured."
    }
} else {
    Write-BootstrapLog "No .git folder here, so the clean filter was not configured."
}

# 2. Sign every script and trust the certificate machine-wide (one Windows prompt, on first run)
Write-BootstrapLog "Signing scripts and trusting the certificate machine-wide..."
$SignScript = Join-Path $PSScriptRoot 'sign-scripts.ps1'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $SignScript 2>&1 | ForEach-Object { Write-BootstrapLog "  $_" }
if ($LASTEXITCODE -ne 0) {
    Write-BootstrapLog "ERROR: signing failed (exit $LASTEXITCODE). See the lines above."
    exit 1
}

# 3. Check the machine trust directly, since the menu will refuse to run without it
$Cert = Get-ChildItem Cert:\CurrentUser\My |
    Where-Object { $_.Subject -eq 'CN=windows-setup local code signing' -and $_.HasPrivateKey } |
    Sort-Object NotAfter -Descending | Select-Object -First 1
$Trusted = $false
if ($Cert) {
    # Root is the store that chain building needs for a self-signed certificate
    $Trusted = [bool](Get-ChildItem Cert:\LocalMachine\Root | Where-Object { $_.Thumbprint -eq $Cert.Thumbprint })
}
if (-not $Trusted) {
    Write-BootstrapLog "ERROR: the signing certificate is not trusted machine-wide. Accept the Windows prompt, then run bootstrap.cmd again."
    exit 1
}
Write-BootstrapLog "Certificate $($Cert.Thumbprint) is trusted machine-wide."

if ($NoMenu) {
    Write-BootstrapLog "Done. The setup menu was not started (-NoMenu)."
    exit 0
}

# 4. Open the setup menu under AllSigned. This applies to that one process only.
Write-BootstrapLog "Opening the setup menu under AllSigned..."
& powershell.exe -NoProfile -ExecutionPolicy AllSigned -File (Join-Path $RepoDir 'win11-setup.ps1')
