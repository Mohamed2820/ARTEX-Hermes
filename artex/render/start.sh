#!/usr/bin/env bash
# Render free web service: Telegram webhook mode. Render injects PORT and RENDER_EXTERNAL_URL.
set -euo pipefail
: "${RENDER_EXTERNAL_URL:?missing}"
: "${TELEGRAM_WEBHOOK_SECRET:?set TELEGRAM_WEBHOOK_SECRET (openssl rand -hex 32)}"
export TELEGRAM_WEBHOOK_URL="${RENDER_EXTERNAL_URL%/}/telegram"
export TELEGRAM_WEBHOOK_PORT="${PORT:-10000}"
echo "boot at $(date -u +%FT%TZ) webhook=${TELEGRAM_WEBHOOK_URL}"
exec bash artex/scripts/codespaces-boot.sh
