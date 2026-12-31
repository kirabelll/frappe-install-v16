#!/usr/bin/env powershell
<#
.SYNOPSIS
    Build and run cloudflared as a Docker container

.DESCRIPTION
    Reads TUNNEL_ID from .env, expects credentials file at ./.cloudflared/<TUNNEL_ID>.json,
    builds the Docker image, and starts the container.

.NOTES
    Requires Docker Desktop running on Windows.
#>

$ErrorActionPreference = "Stop"

# --- Load .env ---
$envPath = "$PSScriptRoot\.env"
if (-not (Test-Path $envPath)) {
    Write-Error ".env file not found at $envPath"
    exit 1
}
$envContent = Get-Content $envPath -Raw
if (-not ($envContent -match 'TUNNEL_ID=([^\s]+)')) {
    Write-Error "TUNNEL_ID not found in .env"
    exit 1
}
$TUNNEL_ID = $matches[1]
Write-Host "Tunnel ID: $TUNNEL_ID"

# --- Find credentials file ---
$credSource = "$env:USERPROFILE\.cloudflared\$TUNNEL_ID.json"
$credDest = "$PSScriptRoot\$TUNNEL_ID.json"

if (-not (Test-Path $credSource)) {
    Write-Error "Credentials file not found at: $credSource"
    Write-Error "Run 'cloudflared tunnel login' first, or copy your credentials file to:"
    Write-Error "  $credDest"
    exit 1
}

# Copy credentials to build context (Docker needs it in context)
Write-Host "Copying credentials to build context..."
Copy-Item -Path $credSource -Destination $credDest -Force

# --- Build image ---
Write-Host "Building Docker image..."
docker build `
    -f Dockerfile.cloudflared `
    -t cloudflared-tunnel:$TUNNEL_ID `
    --build-arg TUNNEL_ID=$TUNNEL_ID `
    --build-arg CRED_FILE_NAME=$TUNNEL_ID.json `
    .

# --- Start container ---
Write-Host "Starting container..."
docker compose -f docker-compose.cloudflared.yml up -d

# --- Show status ---
Write-Host ""
Write-Host "=== Container Status ==="
docker compose -f docker-compose.cloudflared.yml ps

Write-Host ""
Write-Host "=== Useful Commands ==="
Write-Host "View logs:     docker compose -f docker-compose.cloudflared.yml logs -f"
Write-Host "Stop:          docker compose -f docker-compose.cloudflared.yml down"
Write-Host "Restart:       docker compose -f docker-compose.cloudflared.yml restart"
Write-Host "Shell:         docker exec -it cloudflared-tunnel sh"
Write-Host "Tunnel info:   docker exec cloudflared-tunnel cloudflared tunnel info $TUNNEL_ID"