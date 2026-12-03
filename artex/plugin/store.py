"""Minimal PostgREST client for the ARTEX bridge. Stdlib only (Termux-safe)."""

from __future__ import annotations

import json
import os
import urllib.error
import urllib.parse
import urllib.request


class SupabaseNotConfigured(Exception):
    pass


class SupabaseError(Exception):
    pass


def _creds():
    url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
    key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    if not url or not key:
        raise SupabaseNotConfigured(
            "SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY غير مضبوطين في البيئة (.env)"
        )
    return url, key


def request(method: str, path: str, body=None, params: dict | None = None):
    base, key = _creds()
    url = f"{base}/rest/v1/{path}"
    if params:
        url += "?" + urllib.parse.urlencode(params)
    data = None if body is None else json.dumps(body).encode("utf-8")
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("apikey", key)
    req.add_header("Authorization", f"Bearer {key}")
    req.add_header("Content-Type", "application/json")
    req.add_header("Prefer", "return=representation")
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            raw = resp.read().decode("utf-8")
            return json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        detail = e.read().decode("utf-8", "replace")[:400]
        raise SupabaseError(f"HTTP {e.code}: {detail}") from e
    except urllib.error.URLError as e:
        raise SupabaseError(f"network: {e.reason}") from e


def state_upsert(key: str, value):
    return request("POST", "hb_state", body={"key": key, "value": value},
                   params={"on_conflict": "key"}) and request(
        "POST", "hb_state", body={"key": key, "value": value},
        params={}
    )


def state_upsert_simple(key: str, value):
    # PostgREST upsert needs Prefer: resolution=merge-duplicates; do PATCH-then-POST instead.
    base, _ = _creds()
    patched = request("PATCH", "hb_state", body={"value": value},
                      params={"key": f"eq.{key}"})
    if patched:
        return patched
    return request("POST", "hb_state", body={"key": key, "value": value})


def state_get(key: str | None = None):
    params = {"select": "key,value,updated_at", "order": "updated_at.desc"}
    if key:
        params["key"] = f"eq.{key}"
    return request("GET", "hb_state", params=params)


def task_insert(title: str, payload):
    return request("POST", "hb_tasks", body={"title": title, "payload": payload or {}})


def task_list(status: str | None = None, limit: int = 10):
    params = {"select": "id,title,status,claimed_by,result,created_at,updated_at",
              "order": "created_at.desc", "limit": str(max(1, min(int(limit), 50)))}
    if status:
        params["status"] = f"eq.{status}"
    return request("GET", "hb_tasks", params=params)


def checkpoint(host: str, session_id: str | None, note: str | None):
    return request("POST", "hb_checkpoints",
                   body={"host": host, "session_id": session_id, "note": note})
