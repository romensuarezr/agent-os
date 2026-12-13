# Delegación a OpenCode (Ahorro de Cuota)

> Regla global siempre activa. `sync.sh` la deposita plana en `.agents/rules/opencode-delegation.md` en cada satélite.

## Principio duro
El **Coordinador (Antigravity)** planifica, instruye, revisa diffs y aplica compuertas.  
**OpenCode** ejecuta el código de tarea (ahorro de cuota del operador).

**Excepción**: ≤3 archivos triviales bajo *playbook directo* si el operador **no** pide delegar.

## Comando canónico
```bash
bash scripts/agent/opencode-dispatch.sh \
  --task-id <ID> \
  --model <provider/model> \
  --auto-fallback \
  --max-fallbacks 3 \
  --skill <nombre> \
  --instruction "..." \
  --json
```

## Precondición: inventario vivo (< 7 días)
Si falta o caduca `.agents/config/model-inventory.yaml`, regenerar **antes** de despachar:
```bash
python3 scripts/ops/opencode-models-cleanup.py --check --inventory-out
```

## Selección de modelos
- Solo modelos `tool_ok` vigentes **fuera** de `.agents/config/model-denylist.yaml`.

## Circuit breaker
Errores upstream (`timeout` / `429` / `paused` / `empty_completion`) rotan con `--auto-fallback` hasta `--max-fallbacks`.  
**3 FAIL lógicos del juez** → `/gate`.

## Skills
Siempre pasar `--skill <nombre>` explícito si aplica una skill. **Nunca** asumir autodescubrimiento.

## Merge / Promote
Nunca mergear ni `/promote` sin **OK explícito del operador**.  
Cero secretos en Git.

## Skills de referencia
- `.agents/skills/orchestrator/SKILL.md`: playbooks, umbral, `/gate` e informe de enrutamiento.
- `.agents/skills/inferencia-gratuita/SKILL.md`: pasarelas, combos auditados, inventario y probes.