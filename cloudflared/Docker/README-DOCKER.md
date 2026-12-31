# Cloudflare Tunnel — Docker Setup

Run **cloudflared** in a Docker container with health checks, log rotation, and host networking for localhost access.

---

## 📋 Prerequisites

### 1. Create a Cloudflare Tunnel
1. Go to [Cloudflare Zero Trust Dashboard](https://one.dashboard.cloudflare.com/) → **Networks** → **Tunnels**
2. Create a tunnel → note the **Tunnel ID** (UUID)

### 2. Authenticate & Get Credentials
```powershell
winget install Cloudflare.cloudflared
cloudflared tunnel login
cloudflared tunnel list
```
Creates credentials at:
```
%USERPROFILE%\.cloudflared\<TUNNEL_ID>.json
```

### 3. Install Docker Desktop
- Download: [docker.com/products/docker-desktop](https://www.docker.com/products/docker-desktop/)
- Ensure Docker Desktop is **running**

### 4. Configure `.env`
Create `.env` in this folder:
```env
TUNNEL_ID=your-tunnel-uuid-here
```

---

## 🚀 Quick Start

```powershell
# Ensure Docker Desktop is running
.\run-cloudflared-docker.ps1
```

The script:
1. Reads `TUNNEL_ID` from `.env`
2. Copies credentials from `%USERPROFILE%\.cloudflared\` to build context
3. Builds image: `cloudflared-tunnel:<TUNNEL_ID>`
4. Starts container via `docker-compose.cloudflared.yml`

---

## 🐳 Container Features

| Feature | Configuration |
|---------|---------------|
| **Base image** | `cloudflare/cloudflared:latest` |
| **User** | Non-root (`cloudflared:1000`) |
| **Network** | Host mode (access `localhost:PORT` directly) |
| **Restart** | `unless-stopped` |
| **Health check** | Every 30s via `cloudflared tunnel info` |
| **Logs** | JSON driver, 10MB max, 3 files rotation |
| **Volumes** | `./cloudflared-logs` for persistence |

---

## 🛠 Management Commands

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

---

## 🌐 Network Modes

### Default: Host Networking (Recommended)
```yaml
network_mode: host
```
- Container shares host network stack
- `localhost:3000` in tunnel ingress → your local port 3000
- No port mapping needed

### Alternative: Bridge Networking
Edit `docker-compose.cloudflared.yml`:
```yaml
network_mode: bridge
ports:
  - "8080:8080"  # Map ports for ingress rules
```
Then in Cloudflare Dashboard ingress rules, use:
```
http://host.docker.internal:3000
```

---

## 📁 File Reference

| File | Purpose |
|------|---------|
| `.env` | **Required** — `TUNNEL_ID=...` |
| `Dockerfile.cloudflared` | Image definition (non-root user, health check) |
| `docker-compose.cloudflared.yml` | Compose config |
| `run-cloudflared-docker.ps1` | Build + run script |

---

## 🔧 Troubleshooting

| Issue | Fix |
|-------|-----|
| `credentials file not found` | Run `cloudflared tunnel login`; check `%USERPROFILE%\.cloudflared\` |
| Build fails | Ensure Docker Desktop running; try `docker system prune` |
| Health check fails | Check logs: `docker compose logs cloudflared` |
| Can't reach localhost | Use `network_mode: host` (default) or `host.docker.internal` in bridge |
| `TUNNEL_ID not found` | Create `.env` with `TUNNEL_ID=...` |

---

## 🔄 Update

```powershell
# Pull latest base image
docker pull cloudflare/cloudflared:latest

# Rebuild & restart
docker compose -f docker-compose.cloudflared.yml build --no-cache
docker compose -f docker-compose.cloudflared.yml up -d
```

---

## 📚 References

- [cloudflared Docs](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/)
- [Docker Compose Reference](https://docs.docker.com/compose/)
- [Cloudflare Dashboard](https://one.dashboard.cloudflare.com/)