#!/usr/bin/env bash
# dezh AdBlock installer for PasarGuard
# Usage: bash <(curl -Ls https://raw.githubusercontent.com/MaxWorld9050/dezh-design/main/adblock.sh)
# Adds geosite:category-ads-all -> BLOCK routing + AdGuard DNS to the inbounds you select.
set -euo pipefail

PANEL_URL="${PANEL_URL:-http://127.0.0.1:8000}"

echo "==> dezh AdBlock installer"
echo "Panel: ${PANEL_URL}"
read -rp "Panel admin username: " ADMIN_USER
read -rsp "Panel admin password: " ADMIN_PASS
echo ""

PANEL_URL="$PANEL_URL" ADMIN_USER="$ADMIN_USER" ADMIN_PASS="$ADMIN_PASS" python3 - <<'PY'
import json, os, sys, urllib.parse, urllib.request, urllib.error

base = os.environ["PANEL_URL"].rstrip("/")

def call(path, method="GET", obj=None, token=None, form=None):
    data = None
    headers = {"Content-Type": "application/json"}
    if form is not None:
        data = urllib.parse.urlencode(form).encode()
        headers["Content-Type"] = "application/x-www-form-urlencoded"
    elif obj is not None:
        data = json.dumps(obj).encode()
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(base + path, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            body = r.read()
            return r.status, json.loads(body) if body else {}
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="replace")[:500]

# login
st, res = call("/api/admin/token", "POST", form={
    "username": os.environ["ADMIN_USER"],
    "password": os.environ["ADMIN_PASS"],
    "grant_type": "password",
})
if st != 200 or not isinstance(res, dict) or "access_token" not in res:
    sys.exit(f"Login failed ({st}): {res}")
token = res["access_token"]
print("Logged in.")

# list cores
cores = None
for path in ("/api/cores", "/api/core"):
    st, res = call(path, token=token)
    if st == 200:
        cores = res.get("cores", res) if isinstance(res, dict) else res
        break
if not cores:
    sys.exit("Could not list cores from the panel API.")

for core in cores:
    cid = core.get("id")
    name = core.get("name", cid)
    st, full = call(f"/api/core/{cid}", token=token)
    if st != 200 or not isinstance(full, dict):
        print(f"Skip core {name}: cannot read ({st})")
        continue
    cfg = full.get("config") or {}
    if isinstance(cfg, str):
        cfg = json.loads(cfg)

    # ensure BLOCK outbound
    outbounds = cfg.setdefault("outbounds", [])
    if not any(o.get("tag") == "BLOCK" for o in outbounds):
        outbounds.append({"tag": "BLOCK", "protocol": "blackhole", "settings": {}})

    # choose inbounds for AdBlock
    inbounds = [i for i in (cfg.get("inbounds") or []) if i.get("tag")]
    if not inbounds:
        print(f"Skip core {name}: no inbounds found")
        continue
    print(f"\nCore: {name} - inbounds:")
    for n, ib in enumerate(inbounds, 1):
        print(f"  {n}) {ib.get('tag')}  ({ib.get('protocol', '?')}, port {ib.get('port', '?')})")
    print("AdBlock on which inbounds? Numbers separated by comma (e.g. 1,3,5), or 'all': ", end="", flush=True)
    with open("/dev/tty") as tty:
        choice = tty.readline().strip().lower()
    if choice == "all":
        selected = [ib["tag"] for ib in inbounds]
    else:
        selected = []
        for part in choice.replace(" ", "").split(","):
            if part.isdigit() and 1 <= int(part) <= len(inbounds):
                selected.append(inbounds[int(part) - 1]["tag"])
    if not selected:
        print(f"Skip core {name}: nothing selected")
        continue
    print("Selected:", ", ".join(selected))

    # AdBlock routing rule first, only for selected inbounds
    routing = cfg.setdefault("routing", {})
    routing["domainStrategy"] = "IPIfNonMatch"
    rules = routing.setdefault("rules", [])
    rules[:] = [r for r in rules if "geosite:category-ads-all" not in (r.get("domain") or [])]
    rules.insert(0, {"type": "field", "domain": ["geosite:category-ads-all"],
                     "inboundTag": selected, "outboundTag": "BLOCK"})

    # AdGuard DNS first
    dns = cfg.setdefault("dns", {})
    servers = dns.get("servers") or []
    for s in reversed(["https://dns.adguard-dns.com/dns-query", "1.1.1.1", "8.8.8.8"]):
        if s not in servers:
            servers.insert(0, s)
    dns["servers"] = servers
    dns["queryStrategy"] = "UseIPv4"

    payload = {"name": full.get("name", name), "config": cfg}
    for k in ("type", "exclude_inbound_tags", "fallbacks_inbound_tags"):
        if full.get(k) is not None:
            payload[k] = full[k]
    st, res = call(f"/api/core/{cid}?restart_nodes=true", "PUT", obj=payload, token=token)
    if st in (200, 201):
        print(f"AdBlock enabled on core {name} for: " + ", ".join(selected))
    else:
        print(f"Failed on core {name} ({st}): {res}")

print("Done. Connect with a config and open googleads.g.doubleclick.net - it should not load.")
PY
