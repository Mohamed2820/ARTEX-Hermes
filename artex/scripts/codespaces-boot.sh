#!/usr/bin/env bash
# ARTEX-Hermes: boot on GitHub Codespaces. Secrets come from Codespaces secrets (env).
# Required: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, CF_API_TOKEN
# Optional: GROQ_API_KEY (fallback), TELEGRAM_BOT_TOKEN + TELEGRAM_ALLOWED_USERS (gateway)
# Usage: codespaces-boot.sh [--prepare]   (--prepare = install + configure + checks, no gateway)
set -euo pipefail
: "${SUPABASE_URL:?SUPABASE_URL missing (Codespaces secret)}"
: "${SUPABASE_SERVICE_ROLE_KEY:?SUPABASE_SERVICE_ROLE_KEY missing (Codespaces secret)}"
: "${CF_API_TOKEN:?CF_API_TOKEN missing (Codespaces secret)}"
export ARTEX_HOST="${ARTEX_HOST:-codespace}"
CF_ACCOUNT_ID="${CF_ACCOUNT_ID:-5486c9ead3d11f9fabd50921bc05a67d}"   # not a secret

if ! command -v hermes >/dev/null 2>&1; then
  curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash
  export PATH="$HOME/.local/bin:$PATH"
fi

mkdir -p ~/.hermes/plugins/artex-bridge
cp -r artex/plugin/* ~/.hermes/plugins/artex-bridge/

# config: written once from the snippet (account id substituted); user edits are kept
if [ ! -f ~/.hermes/config.yaml ]; then
  sed "s/5486c9ead3d11f9fabd50921bc05a67d/${CF_ACCOUNT_ID}/g" artex/config/config.yaml.snippet > ~/.hermes/config.yaml
fi

# .env is rebuilt every boot from the environment (never committed)
{
  echo "SUPABASE_URL=$SUPABASE_URL"
  echo "SUPABASE_SERVICE_ROLE_KEY=$SUPABASE_SERVICE_ROLE_KEY"
  echo "CF_API_TOKEN=$CF_API_TOKEN"
  echo "ARTEX_HOST=$ARTEX_HOST"
  [ -n "${GROQ_API_KEY:-}" ] && echo "GROQ_API_KEY=$GROQ_API_KEY"
  [ -n "${TELEGRAM_BOT_TOKEN:-}" ] && echo "TELEGRAM_BOT_TOKEN=$TELEGRAM_BOT_TOKEN"
  [ -n "${TELEGRAM_ALLOWED_USERS:-}" ] && echo "TELEGRAM_ALLOWED_USERS=$TELEGRAM_ALLOWED_USERS"
} > ~/.hermes/.env
chmod 600 ~/.hermes/.env

hermes plugins doctor ~/.hermes/plugins/artex-bridge || echo "WARN: plugin doctor failed"
[ -n "${GROQ_API_KEY:-}" ] && { hermes fallback check --live || echo "WARN: fallback chain not ready"; } || echo "NOTE: GROQ_API_KEY not set, fallback chain disabled"

[ "${1:-}" = "--prepare" ] && { echo "prepared"; exit 0; }
if [ -z "${TELEGRAM_BOT_TOKEN:-}" ]; then
  echo "TELEGRAM_BOT_TOKEN not set: gateway not started (safe stop)."
  exit 0
fi
exec hermes gateway run
