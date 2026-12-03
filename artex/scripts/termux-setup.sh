#!/usr/bin/env bash
# ============================================================
# ARTEX-Hermes — تثبيت على موبايل محمد (Termux, Galaxy A17 aarch64)
#
# !! تحذير مؤسَّس (docs الرسمية، ديسمبر 2026):
#    حزمة Termux الرسمية "مكسورة حاليًا" عند Nous Research —
#    لا قناة stable منشورة بعد، والخطوات بالأسفل تستخدم قناة canary
#    وقد تفشل. المسار المضمون حاليًا هو Codespaces.
#    البديل التجريبي: تثبيت من المصدر داخل proot Ubuntu (غير مُختبر بعد).
# ============================================================
set -euo pipefail

# --- المسار الرسمي (canary — قد يفشل حتى تستقر الحزمة) ---
pkg install -y curl gnupg
mkdir -p "$PREFIX/etc/apt/keyrings"
curl -fsSL \
  https://hermes-assets.nousresearch.com/releases/termux/canary/key.asc \
  -o "$PREFIX/etc/apt/keyrings/hermes-agent.asc"

# تحقق من البصمة قبل أي شيء — المتوقع:
# C572 B5FD D1A2 9CCF A9A9 12B6 840B 0848 E139 156D
gpg --show-keys --with-fingerprint "$PREFIX/etc/apt/keyrings/hermes-agent.asc"
echo ">> لو البصمة مختلفة: قف فورًا ولا تكمل."

printf '%s\n' \
  "deb [signed-by=$PREFIX/etc/apt/keyrings/hermes-agent.asc] https://hermes-assets.nousresearch.com/releases/termux/canary hermes-canary main" \
  > "$PREFIX/etc/apt/sources.list.d/hermes-agent.list"

pkg update && pkg install -y hermes-agent

# بعد التثبيت: نفس خطوات codespaces-boot.sh من الخطوة 2
# (تركيب plugin + config + fallback check + hermes gateway run)
# ملاحظة بطارية: فعّل termux-wake-lock أثناء التشغيل الطويل.
