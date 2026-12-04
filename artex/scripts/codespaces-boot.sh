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

# config: the Hermes installer seeds a full config.yaml, so merge the ARTEX snippet into it (once)
if ! grep -q "ARTEX-MERGED" ~/.hermes/config.yaml 2>/dev/null; then
  PY="$(command -v python3)"
  "$PY" -c 'import yaml' 2>/dev/null || "$PY" -m pip install --user -q pyyaml
  sed "s/5486c9ead3d11f9fabd50921bc05a67d/${CF_ACCOUNT_ID}/g" artex/config/config.yaml.snippet > /tmp/artex-snippet.yaml
  "$PY" - <<'PYEOF'
import os, yaml
home = os.path.expanduser("~/.hermes/config.yaml")
cfg = yaml.safe_load(open(home)) if os.path.exists(home) else {}
cfg = cfg or {}
snip = yaml.safe_load(open("/tmp/artex-snippet.yaml"))
for k, v in snip.items():
    cfg[k] = {**cfg.get(k, {}), **v} if isinstance(v, dict) and isinstance(cfg.get(k), dict) else v
with open(home, "w") as f:
    f.write("# ARTEX-MERGED\n")
    yaml.safe_dump(cfg, f, allow_unicode=True, sort_keys=False)
PYEOF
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
  [ -n "${TELEGRAM_WEBHOOK_URL:-}" ] && echo "TELEGRAM_WEBHOOK_URL=$TELEGRAM_WEBHOOK_URL" && echo "TELEGRAM_WEBHOOK_PORT=${TELEGRAM_WEBHOOK_PORT:-}" && echo "TELEGRAM_WEBHOOK_SECRET=${TELEGRAM_WEBHOOK_SECRET:-}"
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
