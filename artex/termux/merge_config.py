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
cfg = y.load(open(cfg_path, encoding="utf-8")) if os.path.exists(cfg_path) else None
if cfg is None:
    cfg = {}
if "ARTEX-MERGED" in open(cfg_path, encoding="utf-8").read() if os.path.exists(cfg_path) else False:
    print("already merged"); sys.exit(0)
for k, v in snip.items():
    if isinstance(v, dict) and isinstance(cfg.get(k), dict):
        cfg[k].update(v)
    else:
        cfg[k] = v
with open(cfg_path, "w", encoding="utf-8") as f:
    f.write("# ARTEX-MERGED\n")
    y.dump(cfg, f)
print("merged")
