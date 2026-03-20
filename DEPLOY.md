# AlphaSync DEMO — Contabo VPS Deployment Guide

> **This is the SECOND instance** running alongside the original `alpha_zebu` stack.
> It uses ports **3001/8001** (instead of 3000/8000) and separate Docker volumes/network.
> Domain: **demo.alphasync.app**

## Deployment: Automated via GitHub Actions CI/CD

Pushing to `main` triggers the full pipeline automatically:

1. **Build** — Docker images built & pushed to GHCR (`ghcr.io/<owner>/alphasync-demo-backend`, `alphasync-demo-frontend`)
2. **Deploy** — SSH into Contabo, write `.env` from GitHub Secrets, pull images, run migrations, restart services

No `.env` files in the repo — all secrets live in GitHub Secrets.

---

## GitHub Secrets Required

Add these in **GitHub → Repo → Settings → Secrets and variables → Actions**:

### Server Connection
| Secret | Description |
|---|---|
| `CONTABO_HOST` | Server IP address |
| `CONTABO_USER` | SSH user (e.g. `root`) |
| `CONTABO_SSH_KEY` | Private SSH key for the server |
| `GHCR_TOKEN` | GitHub PAT with `read:packages` scope (for pulling images on server) |

### Application Secrets
| Secret | Description |
|---|---|
| `POSTGRES_PASSWORD` | Generate: `python3 -c "import secrets; print(secrets.token_urlsafe(32))"` |
| `REDIS_PASSWORD` | Generate: `python3 -c "import secrets; print(secrets.token_urlsafe(32))"` |
| `JWT_SECRET_KEY` | Generate: `python3 -c "import secrets; print(secrets.token_urlsafe(48))"` |
| `BROKER_ENCRYPTION_KEY` | Generate: `python3 -c "import secrets; print(secrets.token_urlsafe(48))"` |
| `ZEBU_API_SECRET` | From Zebu/MYNT |
| `ZEBU_VENDOR_CODE` | From Zebu/MYNT |

### Firebase
| Secret | Description |
|---|---|
| `FIREBASE_CREDENTIALS_JSON` | Full contents of your Firebase service account JSON |
| `VITE_FIREBASE_API_KEY` | Firebase web config |
| `VITE_FIREBASE_AUTH_DOMAIN` | Firebase web config |
| `VITE_FIREBASE_PROJECT_ID` | Firebase web config |
| `VITE_FIREBASE_STORAGE_BUCKET` | Firebase web config |
| `VITE_FIREBASE_MESSAGING_SENDER_ID` | Firebase web config |
| `VITE_FIREBASE_APP_ID` | Firebase web config |

### Optional Variables (Settings → Variables → Actions)
| Variable | Default | Description |
|---|---|---|
| `SIMULATION_MODE` | `false` | Set to `true` for paper trading mode |

---

## One-Time Server Setup

### 1. DNS
Point `demo.alphasync.app` to your Contabo server IP (A record).

### 2. CloudPanel SSL + Reverse Proxy

1. Log in to CloudPanel at `https://YOUR_SERVER_IP:8443`
2. Add site: `demo.alphasync.app`
3. Set reverse proxy origin to `127.0.0.1:3001`
4. Issue Let's Encrypt Certificate
5. Add reverse proxy rules:
   - `/api/*` → `127.0.0.1:8001`
   - `/ws/*` → `127.0.0.1:8001` (enable WebSocket upgrade)

### 3. First Deploy
Push to `main` or trigger workflow manually from GitHub Actions tab.

---

## Verify

```bash
ssh root@YOUR_SERVER_IP

# Check containers
cd /opt/alphasync-demo
docker compose -f docker-compose.prod.yml ps

# Check backend health
curl -s http://localhost:8001/api/health | python3 -m json.tool

# Check logs
docker compose -f docker-compose.prod.yml logs backend --tail 50
docker compose -f docker-compose.prod.yml logs frontend --tail 50
```

---

## Useful Commands

```bash
cd /opt/alphasync-demo

# View all logs
docker compose -f docker-compose.prod.yml logs -f

# Restart a service
docker compose -f docker-compose.prod.yml restart backend

# Enter backend container
docker compose -f docker-compose.prod.yml exec backend bash

# Run migrations manually
docker compose -f docker-compose.prod.yml exec -T backend alembic upgrade head

# Connect to PostgreSQL
docker compose -f docker-compose.prod.yml exec db psql -U alphasync_demo

# Stop everything
docker compose -f docker-compose.prod.yml down

# Stop + delete data (DANGEROUS)
docker compose -f docker-compose.prod.yml down -v
```

---

## Architecture

```
Internet
  │
  ▼
┌──────────────────────────────────────────────┐
│  CloudPanel Nginx (:80/443)                   │
│  SSL termination + reverse proxy              │
│                                               │
│  demo.alphasync.app  →  :3001 (frontend)      │
│  demo.alphasync.app/api/* → :8001 (backend)   │
│  demo.alphasync.app/ws/*  → :8001 (websocket) │
└──────────────────────────────────────────────┘
         │                    │
         ▼                    ▼
  ┌────────────┐      ┌────────────┐
  │  Frontend   │      │  Backend   │
  │  :3001      │      │  :8001     │
  └────────────┘      └──┬─────┬──┘
                          │     │
                   ┌──────┘     └──────┐
                   ▼                   ▼
            ┌──────────┐        ┌──────────┐
            │ Postgres │        │  Redis   │
            │ (internal)│        │(internal)│
            └──────────┘        └──────────┘

  Project: alphasync_demo (isolated from alpha_zebu)
```
