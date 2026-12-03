"""artex-bridge — جسر ARTEX فوق Hermes.

Central state + task queue on Supabase so work survives host sleep and moves
between the phone (Termux) and GitHub Codespaces. Registers four tools in the
``artex`` toolset and a best-effort session-end checkpoint.
"""

from __future__ import annotations

import logging
import os
import platform

from . import schemas, store, tools

logger = logging.getLogger(__name__)


def _on_session_end(**kwargs):
    """Best-effort checkpoint to Supabase when a session ends. Never raises."""
    try:
        host = os.environ.get("ARTEX_HOST") or platform.node() or "unknown"
        session_id = kwargs.get("session_id") or kwargs.get("task_id")
        store.checkpoint(host, session_id, "session_end")
    except Exception as exc:  # noqa: BLE001
        logger.debug("artex-bridge checkpoint skipped: %s", exc)


def register(ctx):
    ctx.register_tool(name="artex_state_save", toolset="artex",
                      schema=schemas.STATE_SAVE, handler=tools.state_save)
    ctx.register_tool(name="artex_state_load", toolset="artex",
                      schema=schemas.STATE_LOAD, handler=tools.state_load)
    ctx.register_tool(name="artex_task_submit", toolset="artex",
                      schema=schemas.TASK_SUBMIT, handler=tools.task_submit)
    ctx.register_tool(name="artex_task_list", toolset="artex",
                      schema=schemas.TASK_LIST, handler=tools.task_list)
    ctx.register_hook("on_session_end", _on_session_end)
