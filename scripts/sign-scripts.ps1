#!/usr/bin/env pwsh

# ---------------------------------------------------------------
# File:     sign-scripts.ps1
# Purpose:  Signs the setup scripts and PowerShell profiles with a local self-signed
#           code-signing certificate, so ExecutionPolicy AllSigned can be enforced without
#           a PKI and without lowering the machine or user policy.
# Project:  windows-setup
# Author:   SGT7 LLC
#
# Normally run through bootstrap.cmd, which requests administrator rights and calls this script.
# Trust is granted machine-wide (LocalMachine stores), which covers every user session and the
# SYSTEM maintenance task. That needs an elevated shell; without one, files are signed but not trusted.
# ---------------------------------------------------------------

param(
    # Sign only these files instead of the whole repo (used by Install-OhMyPosh for the profiles)
    [string[]]$Path,

    # Do nothing (instead of creating a certificate) when none exists yet
    [switch]$SkipIfNoCertificate
)

$ErrorActionPreference = 'Stop'

$Subject = 'CN=windows-setup local code signing'
$TimestampServer = 'http://timestamp.digicert.com'
$RepoDir = Split-Path -Parent $PSScriptRoot

function Add-CertificateToStore {
    param(
        [Parameter(Mandatory)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate,
        [Parameter(Mandatory)][string]$StoreName,
        [Parameter(Mandatory)][string]$StoreLocation
    )
    # Store only the public certificate, never the private key
    $public = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $Certificate.RawData)
    $store = New-Object System.Security.Cryptography.X509Certificates.X509Store($StoreName, $StoreLocation)
    $store.Open('ReadWrite')
    try {
        if (-not ($store.Certificates | Where-Object { $_.Thumbprint -eq $public.Thumbprint })) {
            $store.Add($public)
            Write-Host "  Trusted in $StoreLocation\$StoreName"
        }
    } finally {
        $store.Close()
    }
}

# 1. Find or create the signing certificate (private key stays non-exportable in the user store)
$Cert = Get-ChildItem Cert:\CurrentUser\My |
    Where-Object { $_.Subject -eq $Subject -and $_.HasPrivateKey -and $_.NotAfter -gt (Get-Date) } |
    Sort-Object NotAfter -Descending |
    Select-Object -First 1

if (-not $Cert) {
    if ($SkipIfNoCertificate) {
        Write-Host "No signing certificate found; nothing to sign. Run scripts\sign-scripts.ps1 to create one."
        exit 0
    }
    Write-Host "Creating local code-signing certificate..."
    $Cert = New-SelfSignedCertificate -Subject $Subject -Type CodeSigningCert `
        -KeyUsage DigitalSignature -KeyAlgorithm RSA -KeyLength 3072 -HashAlgorithm SHA256 `
        -KeyExportPolicy NonExportable -NotAfter (Get-Date).AddYears(5) `
        -CertStoreLocation Cert:\CurrentUser\My
    Write-Host "  Created $($Cert.Thumbprint)"
}

# 2. Trust the certificate machine-wide. LocalMachine stores apply to every user session and to the
#    SYSTEM task, so this one step covers them all. Windows shows one prompt for the Root store.
$IsAdmin = [Security.Principal.WindowsIdentity]::GetCurrent().Groups -contains 'S-1-5-32-544'
if ($IsAdmin) {
    Write-Host "Trusting certificate machine-wide..."
    Add-CertificateToStore -Certificate $Cert -StoreName 'Root' -StoreLocation 'LocalMachine'
    Add-CertificateToStore -Certificate $Cert -StoreName 'TrustedPublisher' -StoreLocation 'LocalMachine'
} else {
    Write-Warning "Not elevated: the certificate is not trusted machine-wide yet. Run bootstrap.cmd to trust it."
}

# 4. Choose what to sign
if ($Path) {
    $Targets = $Path | Where-Object { Test-Path $_ }
} else {
    $Targets = @(
        (Join-Path $RepoDir 'win11-setup.ps1'),
        (Join-Path $RepoDir 'win11-functions.ps1')
    )
    $Targets += Get-ChildItem -Path (Join-Path $RepoDir 'scripts') -Filter '*.ps1' | ForEach-Object { $_.FullName }
    $Targets += @(
        "$env:USERPROFILE\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1",
        "$env:USERPROFILE\Documents\PowerShell\Microsoft.PowerShell_profile.ps1"
    ) | Where-Object { Test-Path $_ }
}

# 5. Sign, with a timestamp so signatures stay valid after the certificate expires
Write-Host "Signing $(@($Targets).Count) file(s)..."
foreach ($File in $Targets) {
    $Result = Set-AuthenticodeSignature -FilePath $File -Certificate $Cert -HashAlgorithm SHA256 -TimestampServer $TimestampServer
    if ($Result.Status -ne 'Valid') {
        # The timestamp server is unreachable or refused: sign without a timestamp and warn
        Write-Warning "Timestamp server failed for $File; signing without a timestamp."
        $null = Set-AuthenticodeSignature -FilePath $File -Certificate $Cert -HashAlgorithm SHA256
    }
}

# 6. Verify every file
$Failed = 0
Write-Host
Write-Host "Signature status:"
foreach ($File in $Targets) {
    $Status = (Get-AuthenticodeSignature -FilePath $File).Status
    if ($Status -ne 'Valid') { $Failed++ }
    Write-Host ("  {0,-12} {1}" -f $Status, $File)
}

if ($Failed -gt 0) {
    Write-Error "$Failed file(s) did not verify."
    exit 1
}
Write-Host
Write-Host "All files signed and verified."
