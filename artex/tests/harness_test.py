"""Harness test: register() wires the declared tools/hooks, handlers never raise.

Runs in CI without Hermes or Supabase. The authoritative plugin check remains
`hermes plugins doctor artex/plugin` on a real install (done in codespaces-boot).
"""
import importlib.util
import json
import pathlib
import sys
import types

PLUGIN_DIR = pathlib.Path(__file__).resolve().parent.parent / "plugin"


def _load():
    pkg = types.ModuleType("artex_bridge")
    pkg.__path__ = [str(PLUGIN_DIR)]
    sys.modules["artex_bridge"] = pkg
    for name in ("schemas", "store", "tools", "__init__"):
        spec = importlib.util.spec_from_file_location(
            f"artex_bridge.{name}", PLUGIN_DIR / f"{name}.py")
        mod = importlib.util.module_from_spec(spec)
        sys.modules[f"artex_bridge.{name}"] = mod
        spec.loader.exec_module(mod)
    return sys.modules["artex_bridge.__init__"]


def main():
    calls = {"tools": [], "hooks": []}

    class Ctx:
        def register_tool(self, name, toolset, schema, handler):
            assert schema["name"] == name
            calls["tools"].append((name, handler))

        def register_hook(self, event, fn):
            calls["hooks"].append((event, fn))

    _load().register(Ctx())
    assert {n for n, _ in calls["tools"]} == {
        "artex_state_save", "artex_state_load",
        "artex_task_submit", "artex_task_list"}
    for name, handler in calls["tools"]:
        out = json.loads(handler({"key": "k", "value": 1, "title": "t"}))
        assert out.get("error") == "supabase_not_configured", (name, out)
    calls["hooks"][0][1](session_id="ci")
    print("harness OK: 4 tools, 1 hook, graceful degradation")


if __name__ == "__main__":
    main()
