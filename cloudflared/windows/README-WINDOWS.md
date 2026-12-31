# Cloudflare Tunnel — Windows Service Setup

Run **cloudflared** as a native Windows service using **NSSM** (Non-Sucking Service Manager). Auto-starts on boot, survives reboots, logs to rotating files.

---

## 📋 Prerequisites

### 1. Create a Cloudflare Tunnel
1. Go to [Cloudflare Zero Trust Dashboard](https://one.dashboard.cloudflare.com/) → **Networks** → **Tunnels**
2. Create a tunnel → note the **Tunnel ID** (UUID: `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`)

### 2. Authenticate & Get Credentials
```powershell
# Install cloudflared (if not already)
winget install Cloudflare.cloudflared

# Login (opens browser)
cloudflared tunnel login

# Verify
cloudflared tunnel list
```
Creates credentials file at:
```
%USERPROFILE%\.cloudflared\<TUNNEL_ID>.json
```

### 3. Configure `.env`
Create `.env` in this folder:
```env
TUNNEL_ID=your-tunnel-uuid-here
```

---

## 🚀 Quick Start

**Right-click `setup-cloudflared-service.bat` → "Run as Administrator"**

That's it. The script:
1. Downloads `cloudflared.exe` → `C:\Program Files\cloudflared\`
2. Downloads **NSSM** (service wrapper)
3. Creates Windows service `cloudflared` with your credentials
4. Configures: auto-start, log rotation (10MB), restart on failure
5. Starts the service

---

## 🛠 Service Management

```powershell
# Status
Get-Service cloudflared

# Live stdout logs
Get-Content "C:\Program Files\cloudflared\cloudflared-out.log" -Wait

# Live stderr logs
Get-Content "C:\Program Files\cloudflared\cloudflared-err.log" -Wait

# Restart
Restart-Service cloudflared

# Stop
Stop-Service cloudflared

# Uninstall completely
& "C:\Program Files\cloudflared\nssm.exe" remove cloudflared confirm
```

---

## 👤 Run as Specific User (Optional)

Default: **Local System** (highest privileges, no network drive access).

To run as your user (for file shares, permissions):
1. Edit `setup-cloudflared-service.ps1`
2. Uncomment these lines:
   ```powershell
   & $NSSM_EXE set $SERVICE_NAME ObjectName "$env:USERDOMAIN\$env:USERNAME"
   & $NSSM_EXE set $SERVICE_NAME Password "your-windows-password"
   ```
3. Re-run the `.bat` as Administrator

---

## 📁 File Reference

| File | Purpose |
|------|---------|
| `.env` | **Required** — `TUNNEL_ID=...` |
| `setup-cloudflared-service.ps1` | Main installer (PowerShell) |
| `setup-cloudflared-service.bat` | Run-as-Admin wrapper |

---

## 🔧 Troubleshooting

| Issue | Fix |
|-------|-----|
| Service won't start | Check `cloudflared-err.log` |
| "Access denied" on creds | Ensure service user reads `%USERPROFILE%\.cloudflared\` |
| Tunnel not connecting | Verify `TUNNEL_ID` matches dashboard; check firewall |
| Logs not rotating | NSSM: `AppRotateBytes 10485760` (10MB) |
| `TUNNEL_ID not found` | Create `.env` with `TUNNEL_ID=...` |

---

## 🔄 Update cloudflared

```powershell
Stop-Service cloudflared
# Download new cloudflared.exe from GitHub releases
# Replace C:\Program Files\cloudflared\cloudflared.exe
Start-Service cloudflared
```

---

## 📚 References

- [cloudflared Docs](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/)
- [NSSM Docs](https://nssm.cc/)
- [Cloudflare Dashboard](https://one.dashboard.cloudflare.com/)