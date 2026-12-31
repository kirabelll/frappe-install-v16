#!/usr/bin/env powershell
<#
.SYNOPSIS
    Sets up cloudflared to run automatically as a Windows Service

.DESCRIPTION
    Downloads cloudflared for Windows, installs it as a service using NSSM (Non-Sucking Service Manager),
    and configures it to run your Cloudflare Tunnel with credentials file.

.NOTES
    Requires Administrator privileges to install/manage services.
    Run PowerShell as Administrator.
#>

# Exit on error
$ErrorActionPreference = "Stop"

# --- Configuration ---
# Load TUNNEL_ID from .env file
$envPath = "$PSScriptRoot\.env"
if (Test-Path $envPath) {
    $envContent = Get-Content $envPath -Raw
    if ($envContent -match 'TUNNEL_ID=([^\s]+)') {
        $TUNNEL_ID = $matches[1]
        Write-Host "Loaded TUNNEL_ID from .env: $TUNNEL_ID"
    }
    else {
        Write-Error "TUNNEL_ID not found in .env file"
        exit 1
    }
}
else {
    Write-Error ".env file not found at $envPath"
    exit 1
}

$CRED_FILE = "$env:USERPROFILE\.cloudflared\$TUNNEL_ID.json"
$CONFIG_FILE = "$PSScriptRoot\config.yml"
$SERVICE_NAME = "cloudflared"
$DISPLAY_NAME = "Cloudflare Tunnel"
$DESCRIPTION = "Cloudflare Tunnel (cloudflared) - Secure tunnel to Cloudflare network"
$CLOUDFLARED_DIR = "C:\Program Files\cloudflared"
$CLOUDFLARED_EXE = "$CLOUDFLARED_DIR\cloudflared.exe"
$NSSM_EXE = "$CLOUDFLARED_DIR\nssm.exe"

# --- 1. Check if running as Administrator ---
if (-NOT ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")) {
    Write-Error "This script must be run as Administrator. Please re-run PowerShell as Administrator."
    exit 1
}

# --- 2. Create cloudflared directory ---
if (-not (Test-Path $CLOUDFLARED_DIR)) {
    Write-Host "Creating directory: $CLOUDFLARED_DIR"
    New-Item -ItemType Directory -Path $CLOUDFLARED_DIR -Force | Out-Null
}

# --- 3. Download cloudflared if not present ---
if (-not (Test-Path $CLOUDFLARED_EXE)) {
    Write-Host "Downloading cloudflared for Windows..."
    $url = "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe"
    try {
        Invoke-WebRequest -Uri $url -OutFile $CLOUDFLARED_EXE -UseBasicParsing
        Write-Host "Downloaded cloudflared to $CLOUDFLARED_EXE"
    }
    catch {
        Write-Error "Failed to download cloudflared: $_"
        exit 1
    }
}
else {
    Write-Host "cloudflared already exists at $CLOUDFLARED_EXE"
}

# --- 4. Download NSSM if not present ---
if (-not (Test-Path $NSSM_EXE)) {
    Write-Host "Downloading NSSM (Non-Sucking Service Manager)..."
    $nssmUrl = "https://nssm.cc/release/nssm-2.24.zip"
    $zipPath = "$CLOUDFLARED_DIR\nssm.zip"
    try {
        Invoke-WebRequest -Uri $nssmUrl -OutFile $zipPath -UseBasicParsing
        Expand-Archive -Path $zipPath -DestinationPath $CLOUDFLARED_DIR -Force
        # NSSM extracts to nssm-2.24\win64\nssm.exe
        $extractedNssm = "$CLOUDFLARED_DIR\nssm-2.24\win64\nssm.exe"
        if (Test-Path $extractedNssm) {
            Move-Item -Path $extractedNssm -Destination $NSSM_EXE -Force
        }
        Remove-Item -Path $zipPath -Force
        Remove-Item -Path "$CLOUDFLARED_DIR\nssm-2.24" -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "NSSM installed to $NSSM_EXE"
    }
    catch {
        Write-Error "Failed to download/install NSSM: $_"
        exit 1
    }
}
else {
    Write-Host "NSSM already exists at $NSSM_EXE"
}

# --- 5. Verify credentials file exists ---
if (-not (Test-Path $CRED_FILE)) {
    Write-Warning "Credentials file not found at: $CRED_FILE"
    Write-Warning "Please ensure you have run 'cloudflared tunnel login' and have the credentials file."
    Write-Warning "Expected location: $CRED_FILE"
    # Don't exit - let user decide
}

# --- 5b. Verify config file exists ---
if (-not (Test-Path $CONFIG_FILE)) {
    Write-Error "Config file not found at: $CONFIG_FILE"
    exit 1
}

# --- 6. Install the Windows Service using NSSM ---
Write-Host "Installing Windows service: $SERVICE_NAME"

# Build the command line arguments using config file
$args = "tunnel --config `"$CONFIG_FILE`" run"

# Install service
& $NSSM_EXE install $SERVICE_NAME $CLOUDFLARED_EXE $args

# Configure service
& $NSSM_EXE set $SERVICE_NAME DisplayName $DISPLAY_NAME
& $NSSM_EXE set $SERVICE_NAME Description $DESCRIPTION
& $NSSM_EXE set $SERVICE_NAME Start SERVICE_AUTO_START
& $NSSM_EXE set $SERVICE_NAME AppStdout "$CLOUDFLARED_DIR\cloudflared-out.log"
& $NSSM_EXE set $SERVICE_NAME AppStderr "$CLOUDFLARED_DIR\cloudflared-err.log"
& $NSSM_EXE set $SERVICE_NAME AppRotateFiles 1
& $NSSM_EXE set $SERVICE_NAME AppRotateBytes 10485760  # 10MB
& $NSSM_EXE set $SERVICE_NAME RestartDelay 5000  # 5 seconds

# Run as the current user (optional - remove if you want SYSTEM account)
# & $NSSM_EXE set $SERVICE_NAME ObjectName "$env:USERDOMAIN\$env:USERNAME"
# & $NSSM_EXE set $SERVICE_NAME Password "<your-password>"  # Would need to prompt securely

# --- 7. Start the service ---
Write-Host "Starting service..."
try {
    Start-Service -Name $SERVICE_NAME -ErrorAction Stop
    Write-Host "Service started successfully."
}
catch {
    Write-Warning "Service may already be running or failed to start: $_"
}

# --- 8. Show status ---
Write-Host ""
Write-Host "=== Service Status ==="
Get-Service -Name $SERVICE_NAME | Format-Table -AutoSize

Write-Host ""
Write-Host "=== Useful Commands ==="
Write-Host "View logs:     Get-Content $CLOUDFLARED_DIR\cloudflared-out.log -Wait"
Write-Host "View errors:   Get-Content $CLOUDFLARED_DIR\cloudflared-err.log -Wait"
Write-Host "Restart:       Restart-Service -Name $SERVICE_NAME"
Write-Host "Stop:          Stop-Service -Name $SERVICE_NAME"
Write-Host "Status:        Get-Service -Name $SERVICE_NAME"
Write-Host "Uninstall:     & '$NSSM_EXE' remove $SERVICE_NAME confirm"