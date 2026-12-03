"""Tool handlers for artex-bridge. Each returns a JSON string, always."""

from __future__ import annotations

import json

from . import store


def _fail(exc: Exception) -> str:
    if isinstance(exc, store.SupabaseNotConfigured):
        return json.dumps({
            "error": "supabase_not_configured",
            "hint_ar": "ظبّط SUPABASE_URL و SUPABASE_SERVICE_ROLE_KEY في ملف .env بتاع البروفايل.",
        }, ensure_ascii=False)
    return json.dumps({"error": "supabase_error", "detail": str(exc)[:400]})


def state_save(args: dict, **kwargs) -> str:
    key = (args.get("key") or "").strip()
    if not key:
        return json.dumps({"error": "key required"})
    try:
        store.state_upsert_simple(key, args.get("value"))
        return json.dumps({"ok": True, "key": key})
    except Exception as exc:  # noqa: BLE001 - tools must never raise
        return _fail(exc)


def state_load(args: dict, **kwargs) -> str:
    try:
        rows = store.state_get(args.get("key") or None)
        return json.dumps({"ok": True, "rows": rows}, ensure_ascii=False, default=str)
    except Exception as exc:  # noqa: BLE001
        return _fail(exc)


def task_submit(args: dict, **kwargs) -> str:
    title = (args.get("title") or "").strip()
    if not title:
        return json.dumps({"error": "title required"})
    try:
        rows = store.task_insert(title, args.get("payload"))
        task_id = rows[0]["id"] if isinstance(rows, list) and rows else None
        return json.dumps({"ok": True, "task_id": task_id})
    except Exception as exc:  # noqa: BLE001
        return _fail(exc)


def task_list(args: dict, **kwargs) -> str:
    try:
        rows = store.task_list(args.get("status"), args.get("limit", 10))
        return json.dumps({"ok": True, "tasks": rows}, ensure_ascii=False, default=str)
    except Exception as exc:  # noqa: BLE001
        return _fail(exc)
