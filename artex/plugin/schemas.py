"""JSON schemas for artex-bridge tools."""

STATE_SAVE = {
    "name": "artex_state_save",
    "description": "Save a key/value to the central ARTEX state store (Supabase). Survives host sleep and is visible from any host running Hermes.",
    "parameters": {
        "type": "object",
        "properties": {
            "key": {"type": "string", "description": "State key (unique)."},
            "value": {"description": "Any JSON value to store."},
        },
        "required": ["key", "value"],
    },
}

STATE_LOAD = {
    "name": "artex_state_load",
    "description": "Load one key (or all keys) from the central ARTEX state store.",
    "parameters": {
        "type": "object",
        "properties": {
            "key": {"type": "string", "description": "State key. Omit to list all keys."},
        },
    },
}

TASK_SUBMIT = {
    "name": "artex_task_submit",
    "description": "Submit a task to the central ARTEX queue so any host (phone, Codespace) can pick it up and resume it after sleep.",
    "parameters": {
        "type": "object",
        "properties": {
            "title": {"type": "string"},
            "payload": {"type": "object", "description": "Task details/steps as JSON."},
        },
        "required": ["title"],
    },
}

TASK_LIST = {
    "name": "artex_task_list",
    "description": "List ARTEX queue tasks and their status/results.",
    "parameters": {
        "type": "object",
        "properties": {
            "status": {"type": "string", "enum": ["pending", "claimed", "done", "failed"]},
            "limit": {"type": "integer", "default": 10},
        },
    },
}
