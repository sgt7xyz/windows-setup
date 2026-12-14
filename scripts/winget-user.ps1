#!/usr/bin/env pwsh

# ---------------------------------------------------------------
# File:     winget-user.ps1
# Purpose:  Runs winget install or uninstall for the [user] packages in a standard (non-elevated) token.
#           Launched by Invoke-WingetAsStandardUser in win11-functions.ps1 as a one-shot scheduled task.
# Project:  windows-setup
# Author:   SGT7 LLC
# ---------------------------------------------------------------

param(
    [Parameter(Mandatory)][ValidateSet('install', 'uninstall')][string]$Action,
    [Parameter(Mandatory)][string]$ListFile,
    [Parameter(Mandatory)][string]$LogFile,
    [Parameter(Mandatory)][string]$DoneFile
)

. (Join-Path $PSScriptRoot 'winget-package.ps1')

try {
    $packages = Get-Content -Path $ListFile | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' }
    foreach ($package in $packages) {
        Invoke-WingetPackage -Action $Action -Package $package -LogFile $LogFile
    }
} finally {
    # The elevated caller waits for this marker, so write it even if something above failed.
    Set-Content -Path $DoneFile -Value (Get-Date -Format o) -Encoding utf8
}
