#!/usr/bin/env python3
"""
Audita proveedores conectados a OpenCode para detectar inutilizables.

1. Lista literal de proveedores y modelos en selector
2. Probe mínimo a modelo gratuito candidato por proveedor
3. Clasifica: usable / sin credenciales / solo pago / error proveedor
4. Propuesta: conservar usables con whitelist, disabled_providers el resto
"""

import json
import sys
import os
import subprocess
import time
from pathlib import Path
from typing import Dict, List, Any, Optional
import urllib.request
import urllib.error


CONFIG_PATH = Path.home() / ".config" / "opencode" / "opencode.jsonc"


def read_config() -> Dict[str, Any]:
    content = CONFIG_PATH.read_text()
    try:
        return json.loads(content)
    except json.JSONDecodeError:
        # Strip comments fallback
        lines = []
        in_block = False
        for line in content.split('\n'):
            if in_block:
                if '*/' in line:
                    line = line[line.index('*/')+2:]
                    in_block = False
                else:
                    continue
            if '/*' in line:
                if '*/' in line:
                    line = line[:line.index('/*')] + line[line.index('*/')+2:]
                else:
                    line = line[:line.index('/*')]
                    in_block = True
            if '//' in line:
                line = line[:line.index('//')]
            lines.append(line)
        return json.loads('\n'.join(lines))


def get_free_candidates(provider_name: str, models_config: Dict[str, Any]) -> List[str]:
    """Obtiene candidatos gratuitos configurados para un proveedor."""
    known_free = {
        'freellmapi': {
            'auto', 'auto:solo-gratuitos', 'gemini-3.8-flash', 'deepseek-v4-flash',
            'gemini-3.5-flash-lite', 'glm-4.7-flash', 'nemotron-3-ultra',
            'nemotron-3-ultra-550b', 'gemini-3.7-flash', 'gemini-3.6-flash',
            'gemini-3.5-flash', 'deepseek-v4-flash-0731', 'qwen3.8-flash',
            'qwen3.7-flash', 'qwen3.6-flash', 'qwen3.5-flash', 'qwen3-coder',
            'minimax-m3', 'minimax-m3.1-flash', 'kimi-k3', 'llama-3.1-8b',
            'llama-3.1-70b', 'gemma-4-26b-a4b', 'gemma-4-31b', 'phi-4',
            'codestral', 'command-r', 'command-r7b', 'command-a',
        },
        'omniroute': {
            'gratuito', 'calidad', 'blog', 'codigo',
            'auto/coding:free', 'auto/cheap', 'auto/best-free',
            'freellmapi/deepseek-v4-pro', 'freellmapi/nemotron-3-ultra-550b',
            'freellmapi/gemini-3.5-flash-lite',
            'huggingchat/google/gemma-4-31b-it', 'huggingchat/google/gemma-4-31B-it',
            'openrouter/qwen/qwen3-coder-next',
        }
    }
    free_set = known_free.get(provider_name.lower(), set())
    configured = set(models_config.keys())
    return [m for m in configured if m in free_set]


def probe_provider(provider_name: str, base_url: str, api_key: str, model_id: str, timeout: int = 30) -> Dict[str, Any]:
    """Probe mínimo: lista modelos y test chat simple."""
    result = {
        'provider': provider_name,
        'model_tested': model_id,
        'status': 'unknown',
        'error': None,
        'latency_ms': None,
        'tool_call_ok': False
    }
    
    # 1. Test /models endpoint
    try:
        url = base_url.rstrip('/') + '/models'
        req = urllib.request.Request(url)
        req.add_header('Authorization', f'Bearer {api_key}')
        req.add_header('Content-Type', 'application/json')
        
        start = time.time()
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = json.load(resp)
            models = data.get('data', [])
        result['models_available'] = len(models)
        result['latency_ms'] = int((time.time() - start) * 1000)
    except urllib.error.HTTPError as e:
        result['status'] = 'error'
        result['error'] = f"HTTP {e.code}: {e.reason}"
        return result
    except Exception as e:
        result['status'] = 'error'
        result['error'] = str(e)
        return result
    
    # 2. Test chat completion (sin tools, solo health check)
    try:
        url = base_url.rstrip('/') + '/chat/completions'
        payload = {
            'model': model_id,
            'messages': [{'role': 'user', 'content': 'OK'}],
            'max_tokens': 5,
            'temperature': 0
        }
        req = urllib.request.Request(url, data=json.dumps(payload).encode())
        req.add_header('Authorization', f'Bearer {api_key}')
        req.add_header('Content-Type', 'application/json')
        
        start = time.time()
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = json.load(resp)
        result['chat_latency_ms'] = int((time.time() - start) * 1000)
        
        # Check if response has content
        choices = data.get('choices', [])
        if choices and choices[0].get('message', {}).get('content'):
            result['status'] = 'usable'
        else:
            result['status'] = 'error'
            result['error'] = 'Respuesta vacía'
            
    except urllib.error.HTTPError as e:
        err_body = e.read().decode() if e.fp else ''
        result['status'] = 'error'
        if e.code == 401 or e.code == 403:
            result['error'] = f"Auth error (401/403): {err_body[:200]}"
        elif e.code == 402:
            result['error'] = f"Payment required (402): {err_body[:200]}"
        elif e.code == 429:
            result['error'] = f"Rate limited (429): {err_body[:200]}"
        else:
            result['error'] = f"HTTP {e.code}: {err_body[:200]}"
    except Exception as e:
        result['status'] = 'error'
        result['error'] = str(e)
    
    return result


def main():
    config = read_config()
    providers = config.get('provider', {})
    disabled = config.get('disabled_providers', [])
    
    print(f"=== AUDITORÍA PROVEEDORES OPENCODE ===")
    print(f"Config: {CONFIG_PATH}")
    print(f"Proveedores totales: {len(providers)}")
    print(f"Disabled actuales: {disabled}")
    print()
    
    audit_results = []
    
    for name, pconfig in providers.items():
        options = pconfig.get('options', {})
        base_url = options.get('baseURL', '')
        api_key = options.get('apiKey', '')
        models_config = pconfig.get('models', {})
        
        free_candidates = get_free_candidates(name, models_config)
        
        print(f"--- {name} ---")
        print(f"  Base URL: {base_url}")
        print(f"  Modelos configurados: {len(models_config)}")
        print(f"  Candidatos gratuitos: {len(free_candidates)}")
        if free_candidates:
            print(f"  Primer candidato: {free_candidates[0]}")
        
        if name in disabled:
            print(f"  Estado: DISABLED (en disabled_providers)")
            audit_results.append({
                'provider': name,
                'classification': 'disabled',
                'models_configured': len(models_config),
                'free_candidates': free_candidates,
                'probe': None
            })
            print()
            continue
        
        if not base_url or not api_key:
            print(f"  Estado: SIN CREDENCIALES (falta baseURL/apiKey)")
            audit_results.append({
                'provider': name,
                'classification': 'sin_credenciales',
                'models_configured': len(models_config),
                'free_candidates': free_candidates,
                'probe': None
            })
            print()
            continue
        
        if not free_candidates:
            print(f"  Estado: SOLO PAGO (no hay gratuitos configurados)")
            audit_results.append({
                'provider': name,
                'classification': 'solo_pago',
                'models_configured': len(models_config),
                'free_candidates': [],
                'probe': None
            })
            print()
            continue
        
        # Probe con primer candidato gratuito
        model_to_test = free_candidates[0]
        print(f"  Probando: {model_to_test}...")
        probe_result = probe_provider(name, base_url, api_key, model_to_test)
        print(f"  Resultado: {probe_result['status']}")
        if probe_result['error']:
            print(f"  Error: {probe_result['error']}")
        if probe_result.get('latency_ms'):
            print(f"  Latency /models: {probe_result['latency_ms']}ms")
        if probe_result.get('chat_latency_ms'):
            print(f"  Latency chat: {probe_result['chat_latency_ms']}ms")
        
        classification = probe_result['status']
        if classification == 'usable':
            classification = 'usable'
        elif '401' in probe_result.get('error', '') or '403' in probe_result.get('error', '') or 'auth' in probe_result.get('error', '').lower() or 'accountid' in probe_result.get('error', '').lower():
            classification = 'sin_credenciales'
        elif '402' in probe_result.get('error', '') or 'payment' in probe_result.get('error', '').lower():
            classification = 'solo_pago'
        else:
            classification = 'error_proveedor'
        
        audit_results.append({
            'provider': name,
            'classification': classification,
            'models_configured': len(models_config),
            'free_candidates': free_candidates,
            'probe': probe_result
        })
        print()
    
    # Resumen y propuesta
    print("=" * 80)
    print("CLASIFICACIÓN FINAL")
    print("=" * 80)
    print(f"{'PROVEEDOR':<20} {'CLASIFICACIÓN':<18} {'MODELOS':>8} {'FREE':>5} {'ERROR'}")
    print("-" * 80)
    
    to_keep = []
    to_disable = []
    
    for r in audit_results:
        p = r['provider']
        cls = r['classification']
        models = r['models_configured']
        free = len(r['free_candidates'])
        err = r['probe']['error'][:50] if r['probe'] and r['probe']['error'] else ''
        
        if cls == 'disabled':
            print(f"{p:<20} {'DISABLED':<18} {models:>8} {free:>5} {err}")
        else:
            print(f"{p:<20} {cls:<18} {models:>8} {free:>5} {err}")
        
        if cls == 'usable':
            to_keep.append(p)
        elif cls in ('sin_credenciales', 'solo_pago', 'error_proveedor', 'disabled'):
            to_disable.append(p)
    
    print()
    print("=" * 80)
    print("PROPUESTA")
    print("=" * 80)
    print(f"CONSERVAR (usable): {to_keep}")
    print(f"DISABLED_PROVIDERS: {to_disable}")
    print()
    
    # JSON output
    json_out = {
        'timestamp': time.strftime('%Y-%m-%dT%H:%M:%S'),
        'results': audit_results,
        'proposal': {
            'keep': to_keep,
            'disable': to_disable
        }
    }
    print("JSON:")
    print(json.dumps(json_out, indent=2, ensure_ascii=False))


if __name__ == '__main__':
    main()