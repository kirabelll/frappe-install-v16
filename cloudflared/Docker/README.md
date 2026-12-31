# Cloudflare Tunnel Setup

Automated setup for running **cloudflared** as a persistent service on Windows (via NSSM) or in Docker.

---

## 📋 Prerequisites

### 1. Cloudflare Account & Tunnel
- Create a tunnel at [Cloudflare Zero Trust Dashboard](https://one.dashboard.cloudflare.com/) → **Networks** → **Tunnels**
- Note your **Tunnel ID** (UUID format: `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`)

### 2. Authenticate & Get Credentials
```bash
# Install cloudflared locally first
# Windows: winget install Cloudflare.cloudflared
# Or download from: https://github.com/cloudflare/cloudflared/releases

# Login (opens browser)
cloudflared tunnel login

# List tunnels to verify
cloudflared tunnel list
```

This creates a credentials file at:
```
%USERPROFILE%\.cloudflared\<TUNNEL_ID>.json
```

### 3. Configure `.env`
Create `.env` in this directory:
```env
TUNNEL_ID=your-tunnel-uuid-here
```

---

## 🪟 Option A: Windows Service (NSSM)

Runs cloudflared as a native Windows service — auto-starts on boot, survives reboots, logs to files.

### Quick Start
```powershell
# 1. Right-click → Run as Administrator
.\setup-cloudflared-service.bat
```

### What It Does
| Step | Action |
|------|--------|
| 1 | Downloads `cloudflared.exe` → `C:\Program Files\cloudflared\` |
| 2 | Downloads **NSSM** (Non-Sucking Service Manager) |
| 3 | Creates service `cloudflared` with your tunnel credentials |
| 4 | Configures auto-start, log rotation (10MB), restart on failure |
| 5 | Starts the service immediately |

### Service Management
```powershell
# Status
Get-Service cloudflared

# Live logs (stdout)
Get-Content "C:\Program Files\cloudflared\cloudflared-out.log" -Wait

# Live logs (stderr)
Get-Content "C:\Program Files\cloudflared\cloudflared-err.log" -Wait

# Restart
Restart-Service cloudflared

# Stop
Stop-Service cloudflared

# Uninstall
& "C:\Program Files\cloudflared\nssm.exe" remove cloudflared confirm
```

### Run as Specific User (Optional)
By default runs as **Local System**. To run as your user (for file permissions):
```powershell
# Edit setup-cloudflared-service.ps1, uncomment:
# & $NSSM_EXE set $SERVICE_NAME ObjectName "$env:USERDOMAIN\$env:USERNAME"
# & $NSSM_EXE set $SERVICE_NAME Password "your-password"
# Then re-run the script
```

---

## 🐳 Option B: Docker Container

Runs cloudflared in a container — portable, isolated, easy to manage with compose.

### Quick Start
```powershell
# Ensure Docker Desktop is running
.\run-cloudflared-docker.ps1
```

### What It Does
1. Reads `TUNNEL_ID` from `.env`
2. Copies credentials from `%USERPROFILE%\.cloudflared\` to build context
3. Builds image: `cloudflared-tunnel:<TUNNEL_ID>`
4. Starts container via `docker-compose.cloudflared.yml`

### Container Features
| Feature | Configuration |
|---------|---------------|
| **Base image** | `cloudflare/cloudflared:latest` |
| **User** | Non-root (`cloudflared:1000`) |
| **Network** | Host mode (access localhost services directly) |
| **Restart** | `unless-stopped` |
| **Health check** | Every 30s via `cloudflared tunnel info` |
| **Logs** | JSON driver, 10MB max, 3 files rotation |
| **Volumes** | `./cloudflared-logs` for persistence |

### Management Commands
```powershell
# Live logs
docker compose -f docker-compose.cloudflared.yml logs -f

# Status
docker compose -f docker-compose.cloudflared.yml ps

# Restart
docker compose -f docker-compose.cloudflared.yml restart

# Stop & remove
docker compose -f docker-compose.cloudflared.yml down

# Tunnel info
docker exec cloudflared-tunnel cloudflared tunnel info $TUNNEL_ID

# Shell access
docker exec -it cloudflared-tunnel sh
```

### Bridge Network Mode (Alternative)
If you don't want host networking, edit `docker-compose.cloudflared.yml`:
```yaml
network_mode: bridge
ports:
  - "8080:8080"  # Map ports for ingress rules
```
Then update your tunnel ingress rules to use `http://host.docker.internal:PORT`.

---

## 🔧 Configuration Reference

### Files in This Repo
| File | Purpose |
|------|---------|
| `.env` | **Required** - Contains `TUNNEL_ID` |
| `setup-cloudflared-service.ps1` | Windows service installer (PowerShell) |
| `setup-cloudflared-service.bat` | Wrapper to run as Admin |
| `Dockerfile.cloudflared` | Docker image definition |
| `docker-compose.cloudflared.yml` | Compose configuration |
| `run-cloudflared-docker.ps1` | Build + run script for Docker |

### Credentials File Location
| Platform | Expected Path |
|----------|---------------|
| Windows (native) | `%USERPROFILE%\.cloudflared\<TUNNEL_ID>.json` |
| Docker (build context) | `./<TUNNEL_ID>.json` (copied by script) |

---

## 🌐 Tunnel Ingress Configuration

After the tunnel runs, configure ingress rules at:
**Cloudflare Dashboard → Networks → Tunnels → [Your Tunnel] → Edit → Ingress Rules**

Example:
| Subdomain | Service | Protocol |
|-----------|---------|----------|
| `app.yourdomain.com` | `http://localhost:3000` | HTTP |
| `api.yourdomain.com` | `http://localhost:8080` | HTTP |
| `*` | `http_status:404` | - |

---

## 🐛 Troubleshooting

### Windows Service

| Issue | Fix |
|-------|-----|
| Service won't start | Check `cloudflared-err.log` for errors |
| "Access denied" on creds file | Ensure service user can read `%USERPROFILE%\.cloudflared\` |
| Tunnel not connecting | Verify `TUNNEL_ID` matches dashboard; check firewall |
| Logs not rotating | NSSM rotation: `AppRotateBytes 10485760` (10MB) |

### Docker

| Issue | Fix |
|-------|-----|
| `credentials file not found` | Run `cloudflared tunnel login` first; check `%USERPROFILE%\.cloudflared\` |
| Build fails | Ensure Docker Desktop is running; try `docker system prune` |
| Health check fails | Container logs: `docker compose logs cloudflared` |
| Can't reach localhost services | Use `network_mode: host` (default) or `host.docker.internal` in bridge mode |

### Common Issues

| Symptom | Cause | Solution |
|---------|-------|----------|
| `TUNNEL_ID not found` | Missing/invalid `.env` | Create `.env` with `TUNNEL_ID=...` |
| `cloudflared: command not found` | Not in PATH | Use full path or install via winget |
| `permission denied` on `.json` | File permissions | `icacls <file> /grant Everyone:R` |

---

## 🔄 Updating

### Windows Service
```powershell
# Stop service
Stop-Service cloudflared

# Replace cloudflared.exe with new version
# (download from GitHub releases)

# Start service
Start-Service cloudflared
```

### Docker
```powershell
# Pull latest base image
docker pull cloudflare/cloudflared:latest

# Rebuild & restart
docker compose -f docker-compose.cloudflared.yml build --no-cache
docker compose -f docker-compose.cloudflared.yml up -d
```

---

## 📚 References

- [cloudflared Documentation](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/)
- [Cloudflare Zero Trust Dashboard](https://one.dashboard.cloudflare.com/)
- [NSSM Documentation](https://nssm.cc/)
- [Docker Compose Reference](https://docs.docker.com/compose/)

---

## 📝 License

MIT — Use freely for personal or commercial projects.