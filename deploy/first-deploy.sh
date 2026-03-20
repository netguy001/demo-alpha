#!/bin/bash
# ============================================================
#  AlphaSync DEMO — First-time deployment (run on server)
#  This is the SECOND instance — uses ports 3001/8001
#  Domain: demo.alphasync.app
#
#  NOTE: CI/CD writes .env automatically from GitHub Secrets.
#  For manual deploy, create .env first with required vars.
#
#  Usage: ssh root@YOUR_SERVER 'bash /opt/alphasync-demo/deploy/first-deploy.sh'
# ============================================================
set -euo pipefail

APP_DIR="/opt/alphasync-demo"
cd $APP_DIR

echo "=========================================="
echo "  AlphaSync DEMO — First Deployment"
echo "  Domain: demo.alphasync.app"
echo "=========================================="

# ── Verify .env exists (CI/CD writes this) ────────────────
if [ ! -f .env ]; then
    echo "ERROR: $APP_DIR/.env not found!"
    echo "   CI/CD should have created it, or create manually with:"
    echo "   IMAGE_PREFIX, IMAGE_TAG, POSTGRES_PASSWORD, REDIS_PASSWORD,"
    echo "   JWT_SECRET_KEY, BROKER_ENCRYPTION_KEY, ZEBU_API_SECRET, ZEBU_VENDOR_CODE"
    exit 1
fi

# Validate critical secrets are set
source .env
for var in POSTGRES_PASSWORD REDIS_PASSWORD BROKER_ENCRYPTION_KEY JWT_SECRET_KEY IMAGE_PREFIX IMAGE_TAG; do
    val="${!var:-}"
    if [ -z "$val" ] || [[ "$val" == *"CHANGE_ME"* ]]; then
        echo "ERROR: $var is not set or still has default value in .env"
        exit 1
    fi
done

# Validate Firebase credentials file exists
if [ ! -f "$APP_DIR/firebase-credentials.json" ]; then
    echo "ERROR: $APP_DIR/firebase-credentials.json not found!"
    echo "   CI/CD should have created it from FIREBASE_CREDENTIALS_JSON secret."
    exit 1
fi

echo "-> .env validated"

# ── Pull images ──────────────────────────────────────────
echo "-> Pulling images..."
docker compose -f docker-compose.prod.yml pull

# ── Start database first ───────────────────────────────────
echo "-> Starting database and redis..."
docker compose -f docker-compose.prod.yml up -d db redis
echo "  Waiting for DB to initialize..."
sleep 10

# ── Start backend ──────────────────────────────────────────
echo "-> Starting backend..."
docker compose -f docker-compose.prod.yml up -d backend
sleep 10

# ── Run database migrations ────────────────────────────────
echo "-> Running Alembic migrations..."
docker compose -f docker-compose.prod.yml exec -T backend alembic upgrade head

# ── Start frontend ─────────────────────────────────────────
echo "-> Starting frontend..."
docker compose -f docker-compose.prod.yml up -d

# ── Verify ─────────────────────────────────────────────────
echo ""
echo "-> Checking services..."
docker compose -f docker-compose.prod.yml ps

echo ""
echo "=========================================="
echo "  First deployment complete!"
echo "=========================================="
echo ""
echo "  CloudPanel: configure demo.alphasync.app to proxy"
echo "  to 127.0.0.1:3001 (frontend) and 127.0.0.1:8001 (backend)."
echo ""
