# ARTEX-Hermes — آرتكس فوق Hermes (بوت تيليجرام)

> هذا الفرع (`feat/artex-merge`) يدمج [ARTEX-Mobile](https://github.com/Mohamed2820/ARTEX-Mobile)
> فوق fork من [Hermes Agent](https://github.com/NousResearch/hermes-agent) (رخصة MIT — النسب محفوظ).
> `main` يفضل مطابقًا لـHermes الأصلي؛ كل شغل الدمج هنا وفي `artex/` فقط، من غير لمس قلب Hermes.

## الهدف

شات بوت تيليجرام فعلي يتكلم معاه محمد، فيه:

- **كل مميزات Hermes**: شل، ملفات، تصفح ويب، تنفيذ كود، ذاكرة وتعلّم ذاتي، MCP، مهام مجدولة (cron)، وكلها من تيليجرام.
- **مخ مجاني 100%**: Cloudflare Workers AI أساسي + Groq احتياطي تلقائي (سلسلة `fallback_providers` الأصلية في Hermes). بدون كارت ولا billing.
- **مميزات ARTEX-Mobile**: حالة مركزية ومهام على Supabase تنجو من توقف الجهاز وتتسلم بين الأجهزة، تنفيذ مباشر، وأسرار الموصلات خارج أي واجهة.
- **ARTEX الأصلي** (محرك pentest — AGPL): مكوّن اختياري منفصل، يشغّله Hermes كأداة عند الطلب، ومقيد بأهداف محمد فقط (قرار تقييد السكان بـlocalhost/أهدافه لسه مستني رده من مشروع ARTEX-Mobile).

## الخريطة

```
artex/
  plugin/                 plugin الجسر (artex-bridge) — لا يعدّل قلب Hermes
    plugin.yaml           manifest (أدوات + hooks + env مطلوب)
    store.py              عميل PostgREST بمكتبة بايثون القياسية فقط (آمن على Termux)
    tools.py / schemas.py 4 أدوات: state_save / state_load / task_submit / task_list
    __init__.py           register(ctx) + checkpoint عند نهاية الجلسة
  config/
    config.yaml.snippet   الراوتر: cloudflare أساسي + groq-free احتياطي
    env.example           الأسرار المطلوبة (تدخل من الخزنة فقط)
  scripts/
    codespaces-boot.sh    تشغيل على Codespaces (المسار المضمون حاليًا)
    termux-setup.sh       تثبيت على الموبايل — تحذير: حزمة Termux الرسمية مكسورة حاليًا عند المورّد
  supabase/migrations/
    0100_hermes_bridge.sql جداول hb_state / hb_tasks / hb_checkpoints + دوال claim/complete
```

## الاستضافة (قرار مؤسَّس)

| الخيار | الحكم | السبب |
|---|---|---|
| Codespaces (مجاني) | **أساسي الآن** | ~120 core-hour شهريًا، يقف بالخمول — والحالة على Supabase تحل الاستئناف |
| Termux على الموبايل | لاحقًا | Hermes يدعمه رسميًا، لكن الحزمة "مكسورة حاليًا" عند المورّد (ديسمبر 2026) — نرجعلها لما تستقر |
| Supabase (مجاني) | **نبقى عليه** | migrations ريمو شغالة عليه؛ البدائل (Turso/Neon/D1) تعني إعادة كتابة بلا مكسب حقيقي. توقف أسبوع الخمول يُعالج بـkeep-alive cron |
| Cloudflare Workers | واجهة فقط لو احتجنا webhook | لا يستضيف Hermes نفسه |

## الحالة — مفصولة بصراحة

**اتعمل واتأكد فعلاً (4 ديسمبر 2026):**
- Fork نظيف + فرع الدمج + هيكل `artex/` كامل + CI.
- plugin الجسر اجتاز فحصَي Hermes الرسميين على v0.23.6 (تثبيت حقيقي): `plugins doctor` (اكتشاف + تسجيل: 4 أدوات + hook) و`plugins validate` (تطابق التصريحات، لا تضارب أدوات، فحص أمان سليم).
- صياغة migration `0100` سليمة بقواعد Postgres الحقيقية (pglast).

**خطة غير مُختبرة بعد (لا تُعتبر شغالة):**
- plugin الجسر (يحتاج `hermes plugins doctor` + تجربة على Supabase الحقيقي).
- الراوتر (يحتاج `hermes fallback check --live` بالمفاتيح الحقيقية).
- migration `0100` (يحتاج تنفيذ على مشروع Supabase).
- بوت تيليجرام نفسه (يحتاج توكن BotFather — خطوة بموافقة محمد أو يقوم بها هو).

## الأمان

- لا أسرار في الريبو أبدًا؛ CI فيه فحص أنماط أسرار.
- `SUPABASE_SERVICE_ROLE_KEY` في بيئة التشغيل فقط (Codespaces secrets / .env المحلي).
- الجداول الجديدة مقفولة RLS؛ الوصول عبر service_role فقط.
- سكان الأمن (Nmap/ARTEX): localhost أو أهداف محمد فقط لحد قراره.

## اختبار حي (4 ديسمبر 2026) — اتجرب فعلًا
- Migration 0100 اتنفذت على Supabase (مشروع artex-mobile): جداول hb_state/hb_tasks/hb_checkpoints + hb_claim_task/hb_complete_task + RLS، وكلها اتأكدت بالاستعلام.
- أدوات البلجن: artex_state_save/load وartex_task_submit/list اشتغلت لايف، وhb_claim_task (lease + attempts) وhb_complete_task اتجرّبوا (status=claimed ثم done).
- الراوتر: Cloudflare Workers AI (`@cf/meta/llama-3.3-70b-instruct-fp8-fast`) رد 200، وHermes نفسه (`hermes chat -q`) رد من نفس المزود.
- `hermes fallback check --live`: Groq رجّع 401 لأن مفتاح Groq غير موجود. **غير مؤكد** لحد ما يتضاف مفتاح صالح.
- Codespaces: الأسرار (SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, CF_API_TOKEN) اتضافت، وscripts/codespaces-boot.sh و.devcontainer جاهزين لكن **التشغيل جوه Codespace لسه غير مجرَّب**.
- keep-alive: workflow `artex-keepalive` (مرتين أسبوعيًا) يمنع إيقاف Supabase المجاني بعد أسبوع خمول.
- لسه ناقص: توكن BotFather وTELEGRAM_ALLOWED_USERS، ومفتاح Groq.
