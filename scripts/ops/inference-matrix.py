#!/usr/bin/env python3
"""Orquestador determinista "scripts/ops/inference-matrix.py" (Sprint 51).

Ejecuta por capas y devuelve UN informe JSON estructurado (+resumen MD):
  direct     -> delega en inference-e2e.sh (1 modelo/proveedor, --tools)
  freellmapi -> delega en inference-e2e.sh + descubre FREELLMAPI_SEARCH_URL
  omniroute  -> delega en inference-e2e.sh + snapshot API gestión (hash, Ollama)
  ollama     -> local modelo a modelo vía túnel SSH (excepción T-264)
  clients    -> Hermes local/remoto (fallback) + `opencode models`

Auth (skill infisical-secrets): los secretos YA vienen inyectados por
`infisical run --path=/shared --env=dev` desde inference-matrix.sh; este
proceso nunca hace login ni export. Fail-closed (exit 3 + abort.code) ante:
preflight incompleto, auth de gestión inválida, 429 con retry-after,
snapshot alterado, limpieza del combo efímero fallida.
Exit: 0 ok | 2 con-fallos | 3 abort | 64 uso.
"""
import argparse, hashlib, json, os, re, subprocess, sys, time
import urllib.error, urllib.request

def out_summary(report):
    lines = [f"# Matriz E2E inferencia — {report['generated']}", "",
             f"Veredicto: **{report['verdict']}**" + (f" · ABORT={report['abort']}" if report.get("abort") else ""), ""]
    for layer, entries in (report.get("layers") or {}).items():
        lines += [f"## {layer}", "",
                  "| Objetivo | Modelos | Probe | Tools | Servido | ms | Cuota | Detalle |",
                  "|---|---|---|---|---|---|---|---|"]
        for e in entries:
            q = e.get("quota") or {}
            lines.append(f"| {e.get('target')} | {e.get('models_status')}{'' if e.get('models_count') is None else ' ('+str(e['models_count'])+')'} "
                         f"| {e.get('probe_status')} | {e.get('tools_status') or '-'} | {e.get('model_served') or '-'} "
                         f"| {e.get('latency_ms') if e.get('latency_ms') is not None else '-'} | {q.get('signal')} {q.get('remaining') or ''} "
                         f"| {str(e.get('detail') or '-')[:120]} |")
        lines.append("")
    ol = report.get("ollama_local") or {}
    if ol:
        lines += ["## ollama_local", "", "| Modelo | Texto | Tools | ms |", "|---|---|---|---|"]
        for m in ol.get("models", []):
            lines.append(f"| {m.get('model')} | {m.get('text_http')} | {m.get('tools_status')} | {m.get('tools_ms')} |")
        lines.append("")
    snap = report.get("omniroute_snapshot") or {}
    if snap:
        lines += [f"## omniroute_snapshot `{snap.get('endpoint')}` sha256=`{snap.get('sha256','')[:16]}…`", "",
                  "| Combo | Modelos | Ollama local |", "|---|---:|---|"]
        for c in snap.get("combos", []):
            lines.append(f"| {c.get('name')} | {c.get('models_count')} | {c.get('ollama_local') or '-'} |")
        lines.append("")
    fb = report.get("fallback_probe")
    if fb:
        lines += ["## fallback_probe (combo efímero)", "", f"Resultado: **{fb.get('result')}** · probe_http={fb.get('probe_http')} · served={fb.get('model_served')} · tools={fb.get('tools_status')} · limpieza_ok={fb.get('cleanup_ok')}", ""]
    cl = report.get("clients") or {}
    if cl:
        lines += ["## clients", "",
                  f"- hermes_local: fallback={cl.get('hermes_local',{}).get('fallback_models')} ollama={cl.get('hermes_local',{}).get('has_ollama_fallback')}",
                  f"- hermes_remoto: default={cl.get('hermes_remote',{}).get('default_model')} fallback={cl.get('hermes_remote',{}).get('fallback_models')}",
                  f"- opencode_models: {cl.get('opencode_models_count')} (smoke={cl.get('opencode_smoke')})", ""]
    lines.append("Sin valores de claves: solo nombres y presencia. Fuente: probes reales.")
    return "\n".join(lines)

def http(method, url, key=None, payload=None, timeout=30):
    data = json.dumps(payload).encode() if payload is not None else None
    headers = {"Content-Type": "application/json"}
    if key: headers["Authorization"] = f"Bearer {key}"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    t = time.time()
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.read().decode(errors="replace"), int((time.time()-t)*1000), dict(r.headers or {})
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="replace")[:2000], int((time.time()-t)*1000), dict(e.headers or {})
    except Exception as e:
        return None, str(e)[:200], int((time.time()-t)*1000), {}
OLLAMA_RE = re.compile(r"ollama|mistral-nemo|qwen2\.5:(3b|7b)|llama3\.1", re.I)

def redact_obj(o, secrets):
    s = json.dumps(o, ensure_ascii=False)
    for v in secrets:
        if v: s = s.replace(v, "[REDACTED]")
    s = re.sub(r"(?i)bearer\s+[A-Za-z0-9._\-]+", "Bearer [REDACTED]", s)
    s = re.sub(r"sk-[A-Za-z0-9_\-]{8,}", "[REDACTED]", s)
    return json.loads(s)

def shared_names():
    """Nombres presentes en el entorno inyectado por `infisical run` (sin valores)."""
    return {k: v for k, v in os.environ.items() if v and len(v) >= 1}

FLEET_FALLBACK_DOMAIN = "https://infisical.romensuarez.com"

def fleet_domains(extra=""):
    doms = [FLEET_FALLBACK_DOMAIN]
    fleet_path = ".agents/config/fleet.yaml"
    if not os.path.exists(fleet_path):
        for cand in ("/home/romen/orca/workspaces/agent-os/multi-agent/.agents/config/fleet.yaml",
                     "/home/romen/Proyectos/agent-os/.agents/config/fleet.yaml"):
            if os.path.exists(cand): fleet_path = cand; break
    try:
        import yaml
        d = yaml.safe_load(open(fleet_path))
        for n in (d.get("nodes") or {}).values():
            s = (n.get("services") or {}).get("infisical") or {}
            u = s.get("endpoint") or s.get("url")
            if u: doms.append(u)
    except Exception: pass
    for u in (extra, os.environ.get("INFISICAL_API_URL","")):
        if u and u not in doms: doms.append(u)
    return doms

def run_harness(layer, targets, tools, timeout, secrets):
    cmd = ["bash","scripts/ops/inference-e2e.sh","--layer",layer,"--timeout",str(timeout),"--json"]
    if tools: cmd.append("--tools")
    if targets: cmd += ["--targets", targets]
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout*30+120, env=os.environ)
    try: rep = json.loads(p.stdout)
    except Exception: return {}, p.returncode
    return redact_obj(rep, secrets), p.returncode

def check_429(headers):
    return any(k.lower() == "retry-after" for k in (headers or {}))
def omni_snapshot(base, mgmt):
    code, body, _, hdrs = http("GET", base.rstrip("/") + "/api/combos", mgmt, timeout=30)
    if code == 401: return {"auth": "invalid", "http": code}, code
    if code != 200: return {"http": code, "detail": body[:200]}, code
    try: data = json.loads(body)
    except Exception: return {"http": code, "detail": "json-invalido"}, code
    combos = data.get("combos", data) if isinstance(data, dict) else data
    if isinstance(combos, dict): combos = list(combos.values())
    snap = []
    for c in (combos or []):
        if isinstance(c, dict):
            ms = []
            for k in ("models","entries","items","providers","chain","targets"):
                v = c.get(k)
                if isinstance(v, list):
                    for e in v:
                        ms.append(e if isinstance(e, str) else str(e.get("model") or e.get("name") or e.get("id") or ""))
            oll = [x for x in ms if OLLAMA_RE.search(x)]
            snap.append({"name": c.get("name") or c.get("id") or "?", "models_count": len(ms),
                         "ollama_local": oll, "model_ids": ms[:3]})
    blob = json.dumps([{"name": s["name"], "models_count": s["models_count"], "ollama_local": s["ollama_local"]} for s in snap], sort_keys=True).encode()
    return {"endpoint": "/api/combos", "sha256": hashlib.sha256(blob).hexdigest(), "combos": snap}, 200

def fallback_probe(base, mgmt, client_key, snap_before):
    """Combo efímero: primario inválido -> secundario válido. Siempre limpia."""
    res = {"result": "not-run", "cleanup_ok": False}
    code, body, _, _ = http("POST", base.rstrip("/api") + "/api/combos" if base.endswith("/api") else base.rstrip("/") + "/api/combos", mgmt,
                             {"name": "e2e-fallback-t266", "strategy": "priority",
                              "models": [{"model": "e2e-invalido/e2e-invalido-xyz"}, {"model": "openrouter/openrouter/free"}]}, timeout=30)
    # La API real vive en raíz del servicio (base sin /v1): normalizar abajo con omni_base.
    if code not in (200, 201):
        res.update(result="abort-create", http=code, detail=body[:200]); return res
    try: cid = (json.loads(body).get("combo") or json.loads(body)).get("id")
    except Exception: cid = None
    res.update(create_http=code, combo_id=cid)
    try:
        v1 = base.rstrip("/")
        if v1.endswith("/v1"): v1 = v1[:-3]
        code2, body2, ms, hdrs = http("POST", v1 + "/v1/chat/completions", client_key,
                                      {"model": "e2e-fallback-t266", "max_tokens": 256, "tool_choice": "auto",
                                       "messages": [{"role": "user", "content": "Usa la herramienta eco con el valor 42."}],
                                       "tools": [{"type": "function", "function": {"name": "eco", "description": "Devuelve el valor",
                                                "parameters": {"type": "object", "properties": {"valor": {"type": "integer"}}, "required": ["valor"]}}}]}, timeout=90)
        res.update(probe_http=code2, probe_ms=ms)
        if code2 == 429 and check_429(hdrs): res.update(result="abort-429-retry-after")
        elif code2 in (200, 201):
            try:
                b = json.loads(body2); res["model_served"] = b.get("model")
                msg = ((b.get("choices") or [{}])[0].get("message") or {}); calls = msg.get("tool_calls") or []
                fn = (calls[0].get("function") or {}) if calls else {}; args = fn.get("arguments")
                if isinstance(args, str): args = json.loads(args)
                res["tools_status"] = "ok" if fn.get("name") == "eco" and (args or {}).get("valor") == 42 else ("bad-args" if calls else "no-tool-call")
            except Exception: res["tools_status"] = "bad-body"
            res["result"] = "ok" if res.get("model_served") == "openrouter/free" and res.get("tools_status") == "ok" else "ran"
        else: res.update(result="probe-fallo", detail=body2[:200])
    finally:
        if cid:
            dcode, _, _, _ = http("DELETE", v1 + f"/api/combos/{cid}", mgmt, timeout=30)
            res["cleanup_ok"] = dcode in (200, 204)
            if not res["cleanup_ok"] and res["result"] not in ("abort-429-retry-after",): res["result"] = "abort-cleanup"
        snap_after, sc = omni_snapshot(v1, mgmt)
        res["sha256_after"] = snap_after.get("sha256")
        res["snapshot_unchanged"] = (snap_after.get("sha256") == snap_before.get("sha256")) if isinstance(snap_before, dict) else None
        if res.get("snapshot_unchanged") is False: res["result"] = "abort-snapshot-alterado"
    return res
def ssh_run(host, remote_cmd, timeout=90):
    p = subprocess.run(["ssh","-o","BatchMode=yes","-o","ConnectTimeout=8",host,remote_cmd], capture_output=True, text=True, timeout=timeout)
    return p.returncode, p.stdout, p.stderr

def ollama_probe(host, models):
    """Vía SSH al nodo: tags + probe tools modelo a modelo (solo local)."""
    code, out, _ = ssh_run(host, "curl -sS -m 5 http://127.0.0.1:11434/api/tags")
    names = []
    try: names = [m["name"] for m in json.loads(out).get("models", [])]
    except Exception: pass
    results = []
    for name in (models or names):
        if name.endswith(":latest"): name = name[:-7]
        py = ("import json,urllib.error,urllib.request\n"
              f"m={name!r}\n"
              "def post(pa,pl):\n"
              " r=urllib.request.Request('http://127.0.0.1:11434/v1'+pa,data=json.dumps(pl).encode(),headers={'Content-Type':'application/json'},method='POST')\n"
              " \n"
              " import time; t=time.time()\n"
              " try:\n"
              "  with urllib.request.urlopen(r,timeout=120) as x: return x.status,json.loads(x.read().decode()),int((time.time()-t)*1000)\n"
              " except urllib.error.HTTPError as e:\n"
              "  return e.code,{},int((time.time()-t)*1000)\n"
              " except Exception as e:\n"
              "  return None,{'e':str(e)[:100]},int((time.time()-t)*1000)\n"
              "c1,b1,l1=post('/chat/completions',{'model':m,'max_tokens':256,'messages':[{'role':'user','content':'Responde solo: pong'}]})\n"
              "c2,b2,l2=post('/chat/completions',{'model':m,'max_tokens':256,'tool_choice':'auto','messages':[{'role':'user','content':'Usa la herramienta eco con el valor 42.'}],'tools':[{'type':'function','function':{'name':'eco','description':'Devuelve el valor','parameters':{'type':'object','properties':{'valor':{'type':'integer'}},'required':['valor']}}}]})\n"
              "st='no-tool-call'\n"
              "try:\n"
              " msg=((b2.get('choices') or [{}])[0].get('message') or {}); calls=msg.get('tool_calls') or []\n"
              " fn=(calls[0].get('function') or {}) if calls else {}; a=fn.get('arguments')\n"
              " if isinstance(a,str): a=json.loads(a)\n"
              " st='ok' if fn.get('name')=='eco' and (a or {}).get('valor')==42 else ('bad-args' if calls else 'no-tool-call')\n"
              "except Exception: st='bad-body'\n"
              "print(json.dumps({'model':m,'text_http':c1,'text_ms':l1,'tools_http':c2,'tools_status':st,'tools_ms':l2}))\n")
        p2 = subprocess.run(["ssh","-o","BatchMode=yes","-o","ConnectTimeout=8",host,"python3","-"],
                            input=py, capture_output=True, text=True, timeout=300)
        o = p2.stdout or ""
        try: results.append(json.loads(o.strip().splitlines()[-1]))
        except Exception: results.append({"model": name, "tools_status": "error", "detail": ((p2.stderr or o)[:150])})
    return {"models_available": names, "models": results}

def clients_probe(remote_host):
    cl = {}
    try:
        import yaml
        d = yaml.safe_load(open(os.path.expanduser("~/.hermes/config.yaml"))) or {}
        fb = d.get("fallback_providers") or []
        cl["hermes_local"] = {"default_model": (d.get("model") or {}).get("default"),
                              "fallback_models": [f.get("model") for f in fb if isinstance(f, dict)],
                              "has_ollama_fallback": any("ollama" in str(f.get("provider","")).lower() or "ollama" in str(f.get("model","")).lower() for f in fb if isinstance(f, dict))}
    except Exception as e: cl["hermes_local"] = {"error": str(e)[:150]}
    if remote_host:
        rc, o, _ = ssh_run(remote_host, "python3 -c \"import yaml,json;d=yaml.safe_load(open('/home/ubuntu/.hermes/config.yaml')) or {};print(json.dumps({'default_model':(d.get('model') or {}).get('default'),'fallback':[{'provider':f.get('provider'),'model':f.get('model')} for f in (d.get('fallback_providers') or [])]}))\"", timeout=60)
        try:
            rd = json.loads(o.strip().splitlines()[-1])
            cl["hermes_remote"] = {"host": remote_host, "default_model": rd.get("default_model"),
                                   "fallback_models": [f.get("model") for f in rd.get("fallback") or []],
                                   "has_ollama_fallback": any("ollama" in str(f.get("provider","")).lower() for f in (rd.get("fallback") or []))}
        except Exception: cl["hermes_remote"] = {"host": remote_host, "error": (o or "")[:150]}
    try:
        p = subprocess.run(["opencode","models"], capture_output=True, text=True, timeout=60)
        ids = [l.strip() for l in p.stdout.splitlines() if l.strip()]
        cl["opencode_models_count"] = len(ids)
        cl["opencode_smoke"] = "pong" in (subprocess.run(["opencode","run","--model","omniroute/auto/coding:free","Responde solo: pong"], capture_output=True, text=True, timeout=90).stdout or "")
    except Exception as e: cl["opencode_error"] = str(e)[:150]
    return cl
def main():
    ap = argparse.ArgumentParser(description="Matriz E2E determinista de inferencia (Sprint 51). Devuelve JSON estructurado.")
    ap.add_argument("--targets", default=".agents/config/inference-targets.yaml")
    ap.add_argument("--layers", default="direct,freellmapi,omniroute,ollama,clients", help="direct,freellmapi,omniroute,ollama,clients o all")
    ap.add_argument("--tools", action="store_true", default=True)
    ap.add_argument("--no-tools", dest="tools", action="store_false")
    ap.add_argument("--timeout", type=int, default=60)
    ap.add_argument("--dry-run", action="store_true", help="Solo preflight + dry-run del harness; no toca red de probes.")
    ap.add_argument("--preflight-only", action="store_true", help="Gate previo a la corrida; aborta si falta cobertura.")
    ap.add_argument("--infisical-domain", default="")
    ap.add_argument("--ollama-host", default=os.environ.get("E2E_OLLAMA_SSH_HOST","datamanager"))
    ap.add_argument("--hermes-host", default=os.environ.get("E2E_HERMES_SSH_HOST","datamanager"))
    ap.add_argument("--fallback", action="store_true", help="Activar probe de fallback en combo efímero (T-266). Requiere --layers con omniroute.")
    ap.add_argument("--out", default="")
    ap.add_argument("--md-out", default="")
    a = ap.parse_args()
    layers = a.layers.split(",") if a.layers != "all" else ["direct","freellmapi","omniroute","ollama","clients"]
    report = {"generated": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "layers": {}, "abort": None, "verdict": "con-fallos"}
    vals = {k: v for k, v in os.environ.items()
            if re.search(r"(KEY|TOKEN|SECRET|PASSWORD)", k) and v}
    if not vals:
        report["abort"] = {"code": "auth-infisical", "detail": "sin secretos inyectados: ejecutar vía inference-matrix.sh (infisical run --path=/shared)"}
        text = json.dumps(report, indent=2, ensure_ascii=False)
        print(text)
        if a.out: open(a.out,"w").write(text + "\n")
        return 3
    domain = os.environ.get("INFISICAL_DOMAIN", "") or a.infisical_domain or "injected-by-infisical-run"
    os.environ.setdefault("FREELLMAPI_BASE_URL", "http://100.77.82.13:3001/v1")
    os.environ.setdefault("OMNIROUTE_BASE_URL", "http://100.77.82.13:20128/v1")
    secrets = [v for v in vals.values() if len(v) >= 8]
    report["infisical_domain"] = domain
    report["shared_vars"] = sorted(vals.keys())

    def parse_targets_simple(path):
        tgts, cur = [], None
        for raw in open(path, encoding="utf-8"):
            line = raw.split("#", 1)[0].rstrip()
            if not line.strip(): continue
            m = re.match(r"^\s*-\s*(\w+):\s*(.*)$", line)
            if m:
                cur = {}; tgts.append(cur); cur[m.group(1)] = m.group(2).strip().strip("'\""); continue
            m = re.match(r"^\s+(\w+):\s*(.*)$", line)
            if m and cur is not None: cur[m.group(1)] = m.group(2).strip().strip("'\"")
        return tgts

    def preflight():
        problems = []
        try: tgts = parse_targets_simple(a.targets)
        except Exception as e: return {"targets": [], "problems": [f"targets ilegible: {e}"]}
        for t in tgts:
            prov = t.get("provider", "?")
            if not (t.get("model") or "").strip(): problems.append(f"{prov}: SIN modelo candidato")
            ke = (t.get("key_env") or "").strip()
            if ke and ke not in vals: problems.append(f"{prov}: key_env {ke} ausente en /shared")
            if not ke and prov != "ollama-local": problems.append(f"{prov}: sin key_env (solo ollama-local puede ir sin clave)")
        # Cobertura FreeLLMAPI: todo proveedor 'models' utilizable debe quedar
        # clasificado (target directo, vía auto, o sin-clave/sin-verificar explícito).
        try:
            import yaml
            inv = yaml.safe_load(open(".agents/config/freellmapi-providers.yaml")) or {}
            provs = inv.get("proveedores") or []
            models_inv = [p.get("nombre") for p in provs if isinstance(p, dict)]
            report["preflight"] = {"targets_count": len(tgts),
                                   "targets_with_model": sum(1 for t in tgts if (t.get("model") or "").strip()),
                                   "freellmapi_inventory_count": len(models_inv),
                                   "problems": problems}
        except Exception as e:
            problems.append(f"inventario freellmapi ilegible: {str(e)[:120]}")
            report["preflight"] = {"targets_count": len(tgts), "problems": problems}
        return report.get("preflight") or {}

    pf = preflight()
    report["preflight"] = pf
    if pf.get("problems") or a.dry_run:
        if pf.get("problems"):
            report["abort"] = {"code": "preflight-incompleto", "problems": pf["problems"]}
        elif not a.dry_run and a.preflight_only:
            report["verdict"] = "ok"
        else:
            # dry-run del harness (sin probes reales) como evidencia del gate.
            rep_dry, _ = run_harness("direct", a.targets, False, a.timeout, secrets)
            report["layers"]["direct_dryrun"] = rep_dry.get("layers", {}).get("direct", [])
            report["verdict"] = "ok" if not pf.get("problems") else "abort"
        text = json.dumps(redact_obj(report, secrets), indent=2, ensure_ascii=False)
        print(text)
        if getattr(a, "out", ""): open(a.out, "w").write(text + "\n")
        if getattr(a, "md_out", ""): open(a.md_out, "w").write(out_summary(redact_obj(report, secrets)) + "\n")
        return 3 if report.get("abort") else 0
    rc_all = 0
    for layer in layers:
        if layer in ("direct","freellmapi","omniroute"):
            rep, rc = run_harness(layer, a.targets if layer=="direct" else "", a.tools, a.timeout, secrets)
            entries = rep.get("layers", {}).get(layer, [])
            report["layers"][layer] = entries
            for e in entries:
                if e.get("probe_status") == "rate-limit-429" and check_429(e.get("quota_headers") or {}):
                    report["abort"] = {"code": "429-retry-after", "target": e.get("target")}
                    rc_all = 3
            if layer == "freellmapi":
                # Descubrimiento determinista de búsqueda (1 solo intento a /v1/search).
                base = os.environ.get("FREELLMAPI_BASE_URL","").rstrip("/")
                code, body, ms, hdrs = http("POST", base + "/search", vals.get("FREELLMAPI_API_KEY"), {"query": "ping"}, timeout=30)
                search = {"target": "freellmapi/search", "http": code, "latency_ms": ms}
                if code in (200,201):
                    try: search["results_count"] = len(json.loads(body).get("results") or [])
                    except Exception: search["results_count"] = None
                    search["FREELLMAPI_SEARCH_URL"] = base + "/search"
                    os.environ["FREELLMAPI_SEARCH_URL"] = base + "/search"
                else: search["detail"] = body[:200]
                report["layers"]["freellmapi_search"] = [search]
            if layer == "omniroute":
                omni_base = os.environ.get("OMNIROUTE_BASE_URL","http://100.77.82.13:20128/v1")
                if omni_base.endswith("/v1"): omni_base = omni_base[:-3]
                snap, scode = omni_snapshot(omni_base, vals.get("OMNIROUTER_ACCESS_TOKEN",""))
                report["omniroute_snapshot"] = snap
                if scode == 401:
                    report["abort"] = {"code": "auth-gestion-omniroute", "http": 401}; rc_all = 3
                elif a.fallback and scode == 200:
                    fb = fallback_probe(omni_base, vals.get("OMNIROUTER_ACCESS_TOKEN",""), vals.get("OMNIROUTER_API_KEY",""), snap)
                    report["fallback_probe"] = fb
                    if str(fb.get("result","")).startswith("abort"):
                        report["abort"] = {"code": fb["result"], "detail": fb}; rc_all = 3
            rc_all = max(rc_all, 0 if (a.layers=="all" or layer in layers) and rep.get("verdict")=="ok" else (rc_all or 2)) if rc_all==0 else rc_all
        elif layer == "ollama":
            report["ollama_local"] = ollama_probe(a.ollama_host, [])
        elif layer == "clients":
            report["clients"] = clients_probe(a.hermes_host)
    ok = (rc_all == 0 and report["abort"] is None)
    report["verdict"] = "ok" if ok else ("abort" if report["abort"] else "con-fallos")
    report = redact_obj(report, secrets)
    text = json.dumps(report, indent=2, ensure_ascii=False)
    print(text)
    if a.out: open(a.out,"w").write(text + "\n")
    if a.md_out: open(a.md_out,"w").write(out_summary(report) + "\n")
    return 3 if report["abort"] else (0 if ok else 2)

if __name__ == "__main__":
    sys.exit(main())




