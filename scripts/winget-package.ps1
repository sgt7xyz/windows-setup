#!/usr/bin/env pwsh

# ---------------------------------------------------------------
# File:     winget-package.ps1
# Purpose:  Shared winget helpers: list parsing and the per-package install/uninstall routine.
#           Dot-sourced by win11-functions.ps1 (elevated run) and winget-user.ps1 (standard user run).
# Project:  windows-setup
# Author:   SGT7 LLC
# ---------------------------------------------------------------

# Reads a winget list file and splits its packages by scope.
# Packages under a [user] header install without elevation; packages under [admin]
# (or before any header) install in the elevated session.
function Get-WingetPackageList {
    param(
        [Parameter(Mandatory)][string]$Path
    )

    $result = @{ Admin = @(); User = @() }
    $scope = 'Admin'

    foreach ($rawLine in Get-Content -Path $Path) {
        $line = $rawLine.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith('#')) {
            continue
        }

        if ($line -match '^\[(admin|user)\]$') {
            if ($Matches[1] -eq 'user') { $scope = 'User' } else { $scope = 'Admin' }
            continue
        }
        if ($line.StartsWith('[')) {
            Write-Warning "Unknown section '$line' in $Path - ignored."
            continue
        }

        $result[$scope] += $line
    }

    return $result
}

# Installs or uninstalls one winget package in the current process.
# Runs in whatever token the calling process has, so the caller decides elevation.
function Invoke-WingetPackage {
    param(
        [Parameter(Mandatory)][ValidateSet('install', 'uninstall')][string]$Action,
        [Parameter(Mandatory)][string]$Package,
        [Parameter(Mandatory)][string]$LogFile
    )

    if ($Action -eq 'install') {
        Write-Host "Checking $Package..."
        $installedCheck = & winget list "$Package" --no-upgrade 2>&1 | Where-Object { $_ -match [regex]::Escape($Package) }
        if ($installedCheck) {
            Write-Host "Skipping $Package (already installed)"
            Add-Content -Path $LogFile -Value "$(Get-Date -Format o) SKIP: $Package - already installed"
            return
        }

        Write-Host "Installing $Package..."
        try {
            # Pipe "Y" to accept license agreements
            $output = "Y" | & winget install $Package -e --no-upgrade --accept-source-agreements 2>&1
            # Check output for success instead of exit code (exit code is unreliable with piped input)
            if ($output -match "Successfully installed") {
                Write-Host "Successfully installed $Package"
                Add-Content -Path $LogFile -Value "$(Get-Date -Format o) INSTALLED: $Package"
            } elseif ($output -match "already installed") {
                Write-Host "Package $Package already installed"
                Add-Content -Path $LogFile -Value "$(Get-Date -Format o) SKIP: $Package - already installed"
            } else {
                Write-Host "Failed to install $Package"
                Add-Content -Path $LogFile -Value "$(Get-Date -Format o) FAILED: $Package - $output"
            }
        } catch {
            Write-Host ("Exception installing {0}: {1}" -f $Package, $_)
            Add-Content -Path $LogFile -Value ('{0} EXCEPTION: {1} - {2}' -f (Get-Date -Format o), $Package, $_)
        }
        return
    }

    # uninstall
    Write-Host "Uninstalling $Package..."
    try {
        # Pipe "Y" to accept license agreements
        $output = "Y" | & winget uninstall $Package -e --accept-source-agreements 2>&1
        # Check output for success instead of exit code (exit code is unreliable with piped input)
        if ($output -match "Successfully uninstalled") {
            Write-Host "Successfully uninstalled $Package"
            Add-Content -Path $LogFile -Value "$(Get-Date -Format o) UNINSTALLED: $Package"
        } elseif ($output -match "not installed|No matching package could be found|No installed package found") {
            Write-Host "Package $Package not installed"
            Add-Content -Path $LogFile -Value "$(Get-Date -Format o) SKIP: $Package - not installed"
        } else {
            Write-Host "Failed to uninstall $Package"
            Add-Content -Path $LogFile -Value "$(Get-Date -Format o) FAILED: $Package - $output"
        }
    } catch {
        Write-Host ("Exception uninstalling {0}: {1}" -f $Package, $_)
        Add-Content -Path $LogFile -Value ('{0} EXCEPTION: {1} - {2}' -f (Get-Date -Format o), $Package, $_)
    }
}
