#!/data/data/com.termux/files/usr/bin/bash
# ARTEX-Hermes on Android (Termux). Free: no card, no billing, no root.
# Run inside the standard Termux app (F-Droid/GitHub build), aarch64 only.
# Secrets are typed by you (hidden input) and stored only in ~/.hermes/.env (chmod 600).
# Usage: bash install-termux.sh          (install + configure + start)
#        bash install-termux.sh start|stop|status|logs
#        bash install-termux.sh keys      (add/replace one key, hidden input, then restart)
#        bash install-termux.sh update    (pull + merge config + restart)
set -euo pipefail
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
HH="${HERMES_HOME:-$HOME/.hermes}"
REPO_DIR="$HOME/ARTEX-Hermes"
BASE="https://hermes-assets.nousresearch.com/releases/termux/canary"
FPR="C572B5FDD1A29CCFA9A912B6840B0848E139156D"
CF_ACCOUNT_ID="5486c9ead3d11f9fabd50921bc05a67d"   # not a secret

# Hidden-input prompt: the typed value never reaches the screen or the logs.
ask() { local n="$1" req="$2" v; read -rsp "$n ${req}: " v; echo >&2; printf '%s' "$v"; }

set_env_line() {   # set_env_line KEY VALUE  -> replace the line in ~/.hermes/.env or append it
  local k="$1" v="$2" f="$HH/.env"
  [ -f "$f" ] || return 0
  if grep -q "^${k}=" "$f"; then
    grep -v "^${k}=" "$f" > "$f.tmp" || true
    printf '%s=%s\n' "$k" "$v" >> "$f.tmp"
    mv "$f.tmp" "$f"
  else
    printf '%s=%s\n' "$k" "$v" >> "$f"
  fi
  chmod 600 "$f"
}

ensure_home_channel() {
  # The DM with the bot IS the home channel. Without it the gateway prints the
  # "no home channel ... /sethome" notice after every restart.
  local f="$HH/.env" home=""
  [ -f "$f" ] || return 0
  grep -q "^TELEGRAM_HOME_CHANNEL=" "$f" && return 0
  home=$(grep -m1 '^TELEGRAM_ALLOWED_USERS=' "$f" | cut -d= -f2- | cut -d, -f1 | tr -d '[:space:]')
  [ -n "$home" ] || home="5327925757"
  set_env_line TELEGRAM_HOME_CHANNEL "$home"
  echo "home channel set to $home (kills the /sethome notice)"
}

keys() {
  [ -f "$HH/.env" ] || { echo "STOP: run the full install first (no ~/.hermes/.env)"; exit 1; }
  echo "Enter a new value, or press Enter to keep the current one (nothing is echoed)."
  local v
  v=$(ask OPENROUTER_API_KEY '(OpenRouter free models, Enter to keep)'); [ -n "$v" ] && set_env_line OPENROUTER_API_KEY "$v"
  v=$(ask GROQ_API_KEY '(Groq, Enter to keep)');                          [ -n "$v" ] && set_env_line GROQ_API_KEY "$v"
  v=$(ask CF_API_TOKEN '(Cloudflare, Enter to keep)');                    [ -n "$v" ] && set_env_line CF_API_TOKEN "$v"
  ensure_home_channel
  stop >/dev/null 2>&1 || true; start
  echo "keys updated; bot restarted"
}

ensure_telegram_sdk() {
  # The gateway's lazy installer rebuilds pillow-heif from source (no Termux wheel) and dies,
  # and the bundled python's ensurepip is prefix-mangled. The .deb ships its own uv binary and
  # prebuilt native wheels, so install python-telegram-bot (pure-python) with that uv instead.
  local HL="$PREFIX/lib/hermes-agent"
  local TPY="$HL/venv/bin/python"; [ -x "$TPY" ] || TPY="$(command -v python3)"
  "$TPY" -c "import telegram" 2>/dev/null && { echo "python-telegram-bot already installed"; return; }
  echo "installing python-telegram-bot (pure-python wheels only)..."
  local UV="$HL/tools/uv/data/data/com.termux/files/usr/bin/uv"
  if [ -x "$UV" ]; then
    "$UV" pip install --python "$TPY" --only-binary :all: -q python-telegram-bot
  else
    "$TPY" -m pip install -q --only-binary :all: python-telegram-bot
  fi
  "$TPY" -c "import telegram; print('python-telegram-bot OK', telegram.__version__)"
}

start() {
  mkdir -p "$HH/logs"
  command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock || echo "NOTE: termux-wake-lock missing (install Termux:API app for it)"
  if pgrep -f "hermes.*gateway run" >/dev/null; then echo "already running"; return; fi
  nohup hermes gateway run >> "$HH/logs/gateway.log" 2>&1 &
  sleep 3; echo "started (pid $!). logs: bash $0 logs"
}
stop()   { pkill -f "hermes.*gateway run" && echo stopped || echo "not running"; command -v termux-wake-unlock >/dev/null 2>&1 && termux-wake-unlock || true; }
status() { pgrep -fa "hermes.*gateway run" || echo "not running"; }
logs()   { tail -n 40 "$HH/logs/gateway.log"; }
update() {
  git -C "$REPO_DIR" pull -q
  mkdir -p "$HH/plugins/artex-bridge"; cp -r "$REPO_DIR"/artex/plugin/* "$HH/plugins/artex-bridge/"
  cp "$REPO_DIR/artex/persona/SOUL.md" "$HH/SOUL.md"   # persona: Arabic replies
  local PYU="$PREFIX/lib/hermes-agent/venv/bin/python"; [ -x "$PYU" ] || PYU="$(command -v python3)"
  "$PYU" "$REPO_DIR/artex/termux/merge_config.py" "$REPO_DIR/artex/config/config.yaml.snippet" "$HH/config.yaml" "$CF_ACCOUNT_ID"
  ensure_home_channel
  ensure_telegram_sdk
  stop >/dev/null 2>&1; start
  echo "updated to $(git -C "$REPO_DIR" rev-parse --short=8 HEAD); language: ar, persona installed"
  grep -q '^OPENROUTER_API_KEY=' "$HH/.env" && echo "fallback: OpenRouter free -> Groq" || echo "fallback: Groq only (add a free OpenRouter key: bash $0 keys)"
}
case "${1:-install}" in start) start; exit;; stop) stop; exit;; status) status; exit;; logs) logs; exit;; update) update; exit;; keys) keys; exit;; esac

# ---- 1. checks
[ "$(uname -m)" = "aarch64" ] || { echo "STOP: needs aarch64 (this is $(uname -m))"; exit 1; }
[ -d "$PREFIX" ] && [ "$PREFIX" = "/data/data/com.termux/files/usr" ] || { echo "STOP: use the standard Termux app (prefix mismatch)"; exit 1; }
# df: POSIX flags only; Termux toybox df has no -m
FREE_MB=$(df -Pk "$HOME" | awk 'NR==2{print int($4/1024)}')
RAM_MB=$(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo)
echo "free storage: ${FREE_MB} MB (need ~1500), total RAM: ${RAM_MB} MB (gateway uses ~400-500 MB)"
[ "$FREE_MB" -ge 1500 ] || { echo "STOP: free at least 1.5 GB of storage"; exit 1; }

# ---- 2. signed Hermes repository (canary channel; stable is not published yet)
pkg install -y curl gnupg git
mkdir -p "$PREFIX/etc/apt/keyrings"
curl -fsSL "$BASE/key.asc" -o "$PREFIX/etc/apt/keyrings/hermes-agent.asc"
GOT=$(gpg --show-keys --with-colons --fingerprint "$PREFIX/etc/apt/keyrings/hermes-agent.asc" | awk -F: '/^fpr/{print $10; exit}')
[ "$GOT" = "$FPR" ] || { echo "STOP: key fingerprint mismatch ($GOT). Not continuing."; exit 1; }
echo "key fingerprint OK"
mkdir -p "$PREFIX/etc/apt/sources.list.d"
printf '%s\n' "deb [signed-by=$PREFIX/etc/apt/keyrings/hermes-agent.asc] $BASE hermes-canary main" > "$PREFIX/etc/apt/sources.list.d/hermes-agent.list"
pkg update -y
pkg install -y hermes-agent
hermes --version
ensure_telegram_sdk

# ---- 3. ARTEX plugin + config snippet (sparse clone, only artex/)
if [ -d "$REPO_DIR/.git" ]; then git -C "$REPO_DIR" pull -q; else
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/Mohamed2820/ARTEX-Hermes.git "$REPO_DIR"
  git -C "$REPO_DIR" sparse-checkout set artex
fi
mkdir -p "$HH/plugins/artex-bridge"; cp -r "$REPO_DIR"/artex/plugin/* "$HH/plugins/artex-bridge/"
cp "$REPO_DIR/artex/persona/SOUL.md" "$HH/SOUL.md"   # persona: Arabic replies
PY="$PREFIX/lib/hermes-agent/venv/bin/python"
[ -x "$PY" ] || PY="$(command -v python3)"
"$PY" "$REPO_DIR/artex/termux/merge_config.py" "$REPO_DIR/artex/config/config.yaml.snippet" "$HH/config.yaml" "$CF_ACCOUNT_ID"

# ---- 4. secrets (hidden input; nothing is echoed or logged)
umask 077
{
  echo "ARTEX_HOST=termux"
  echo "SUPABASE_URL=$(ask SUPABASE_URL '(https://....supabase.co)')"
  echo "SUPABASE_SERVICE_ROLE_KEY=$(ask SUPABASE_SERVICE_ROLE_KEY '')"
  echo "CF_API_TOKEN=$(ask CF_API_TOKEN '(Cloudflare Workers AI)')"
  g=$(ask GROQ_API_KEY '(optional, Enter to skip)'); [ -n "$g" ] && echo "GROQ_API_KEY=$g"
  m=$(ask OPENROUTER_API_KEY '(optional free models, Enter to skip)'); [ -n "$m" ] && echo "OPENROUTER_API_KEY=$m"
  echo "TELEGRAM_BOT_TOKEN=$(ask TELEGRAM_BOT_TOKEN '(@artex_hermes_mohamed_bot)')"
  tu=$(ask TELEGRAM_ALLOWED_USERS '(your numeric Telegram id)')
  echo "TELEGRAM_ALLOWED_USERS=$tu"
  echo "TELEGRAM_HOME_CHANNEL=$(echo "$tu" | cut -d, -f1 | tr -d '[:space:]')"
} > "$HH/.env"
chmod 600 "$HH/.env"
echo ".env written ($(wc -l < "$HH/.env") lines)"

hermes plugins doctor "$HH/plugins/artex-bridge" || echo "WARN: plugin doctor failed"
echo "IMPORTANT: the Codespace bot uses the same token. Stop it first, only ONE poller per bot token."
start
echo "Open Telegram and message the bot. First run installs python-telegram-bot automatically (needs internet)."
