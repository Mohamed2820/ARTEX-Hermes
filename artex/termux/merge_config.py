"""Merge the ARTEX snippet into ~/.hermes/config.yaml using ruamel.yaml (bundled with the Termux package).
Usage: merge_config.py SNIPPET.yaml CONFIG.yaml CF_ACCOUNT_ID"""
import os, sys
from ruamel.yaml import YAML

snip_path, cfg_path, account = sys.argv[1:4]
y = YAML()
y.preserve_quotes = True
snip_text = open(snip_path, encoding="utf-8").read().replace("5486c9ead3d11f9fabd50921bc05a67d", account)
import io
snip = y.load(io.StringIO(snip_text))
raw = ""
if os.path.exists(cfg_path):
    raw = "".join(l for l in open(cfg_path, encoding="utf-8") if l.strip() != "# ARTEX-MERGED")
cfg = y.load(io.StringIO(raw)) if raw else None
if cfg is None:
    cfg = {}
# ``prune:`` removes entries a previous snippet added and this one no longer wants
# (merge only adds/overrides, so a dropped provider would otherwise live on forever).
prune = snip.pop("prune", None) or {}
if isinstance(prune, dict):
    for key in prune.get("providers") or []:
        if isinstance(cfg.get("providers"), dict):
            cfg["providers"].pop(key, None)
for k, v in snip.items():
    if isinstance(v, dict) and isinstance(cfg.get(k), dict):
        cfg[k].update(v)
    else:
        cfg[k] = v
with open(cfg_path, "w", encoding="utf-8") as f:
    f.write("# ARTEX-MERGED\n")
    y.dump(cfg, f)
print("merged (idempotent: snippet keys refreshed)")
