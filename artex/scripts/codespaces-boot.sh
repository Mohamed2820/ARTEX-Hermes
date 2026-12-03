#!/usr/bin/env bash
# ============================================================
# ARTEX-Hermes — تشغيل على GitHub Codespaces (الجهاز الثقيل)
# ينفَّذ داخل Codespace على الريبو. الأسرار تُقرأ من Codespaces secrets.
# الأسرار المطلوبة: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY,
#   CF_API_TOKEN, CF_ACCOUNT_ID, GROQ_API_KEY, TELEGRAM_BOT_TOKEN,
#   TELEGRAM_ALLOWED_USERS
# ============================================================
set -euo pipefail

: "${SUPABASE_URL:?لازم SUPABASE_URL (Codespaces secret)}"
: "${SUPABASE_SERVICE_ROLE_KEY:?لازم SUPABASE_SERVICE_ROLE_KEY (Codespaces secret)}"
: "${CF_API_TOKEN:?لازم CF_API_TOKEN}"
: "${GROQ_API_KEY:?لازم GROQ_API_KEY}"

export ARTEX_HOST="${ARTEX_HOST:-codespace}"

# 1) تثبيت Hermes (المثبّت الرسمي لينكس)
if ! command -v hermes >/dev/null 2>&1; then
  curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash
  # shellcheck disable=SC1090
  source ~/.bashrc || true
fi

# 2) تركيب plugin الجسر في البروفايل
mkdir -p ~/.hermes/plugins/artex-bridge
cp -r artex/plugin/* ~/.hermes/plugins/artex-bridge/

# 3) دمج إعداد الراوتر (يدوي أول مرة: راجع artex/config/config.yaml.snippet
#    وضع CF_ACCOUNT_ID الحقيقي، ثم ادمجه في ~/.hermes/config.yaml)
if [ ! -f ~/.hermes/.env ]; then
  cp artex/config/env.example ~/.hermes/.env
  echo "!! عدّل ~/.hermes/.env بالأسرار (أو صدّرها من Codespaces secrets)"
fi

# 4) فحص سلسلة الاحتياط قبل التشغيل (إثبات حقيقي أن المخ يشتغل)
hermes fallback check --live || echo "تحذير: سلسلة الاحتياط غير جاهزة — راجع المفاتيح"

# 5) تشغيل البوابة (تيليجرام long polling — لا يحتاج عنوانًا عامًا)
exec hermes gateway run
