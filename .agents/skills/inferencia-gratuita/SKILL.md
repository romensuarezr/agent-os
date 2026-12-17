---
name: inferencia-gratuita
description: Qué pila de inferencia gratuita hay (FreeLLMAPI, OmniRoute), qué combo usar cuándo y cómo verificar antes de confiar, incluido tool calling. Solo modelos gratuitos verificados; Ollama local no apto para agentes.
---

# Inferencia gratuita (FreeLLMAPI + OmniRoute)

## Cuándo usar

- Elegir endpoint/modelo para una tarea sin gastar cuota de pago.
- Antes de lanzar un agente: verificar que la pasarela responde de verdad.
- Cuando un combo falla y hay que decidir el fallback.

## Qué hay

Datos verificados en la corrida E2E del 2026-12-11 y en la re-ejecución
del 2026-12-12 (`docs/sprints/sprint-51.md`).

- **OmniRoute** (`http://<nodo-inferencia>:20128/v1`, clave
  `OMNIROUTER_API_KEY` en Infisical `/shared`): combos solo con modelos
  gratuitos verificados. Sin combo por defecto: pedir el combo por nombre.
- **FreeLLMAPI** (`http://<nodo-inferencia>:3001/v1`, clave
  `FREELLMAPI_API_KEY`): 42/108 proveedores, 224 modelos en catálogo (2026-12-12),
  `auto` con estrategia «El más fiable» y búsqueda web
  (Tavily > Exa > Firecrawl > Linkup > Brave > Parallel > Keenable).
  Inventario en `.agents/config/freellmapi-providers.yaml`.
- **Ollama local** en el nodo de inferencia: `qwen2.5:3b` sí emitió una
  tool call válida en la re-ejecución del 2026-12-12 (`tools_http=200`,
  `eco(valor=42)`, ~4,7 s), así que se mantiene como último fallback de
  Hermes remoto. El resto de modelos locales no está verificado. Sigue
  fuera de los combos de OmniRoute. Regla: un modelo local solo entra en
  combos o fallbacks de agentes tras probar tool calling modelo a modelo;
  para texto sin herramientas y embeddings vale cualquiera.

## Herramienta canónica: limpieza y descubrimiento del selector

`scripts/ops/opencode-models-cleanup.py` es la vía para mantener el selector
de OpenCode con solo gratuitos usables (90 modelos visibles, todos gratuitos,
tras la corrida y depuración del 2026-12-17; +3 FreeLLMAPI, +11 OmniRoute
verificados y 3 fallos duros retirados).
Las otras dos herramientas de abajo quedan para diagnosis de
pasarela/combos; el inventario y las altas pasan por esta.

```bash
# Informe (no toca config): clasificación, límites models.dev/OpenRouter,
# discrepancias de contexto declarado, rate-limit observado y fecha de probe
python3 scripts/ops/opencode-models-cleanup.py --check

# Probe e2e solo a gratuitos de un proveedor (secuencial, con pausa y
# reintento único ante fallos transitorios; persiste veredictos)
python3 scripts/ops/opencode-models-cleanup.py --check --probe-only freellmapi

# Re-probar TODOS los gratuitos visibles con probe ausente/None o caducado
# (>= probe_max_age) en TODOS los proveedores del selector (openrouter,
# opencode, unorouter, freellmapi, omniroute...). Secuencial con --pause,
# reintenta 1 vez si fallo transitorio; si sigue transitorio, registra
# como temporary y NO oculta el modelo. Requiere --check; nunca modifica
# opencode.jsonc sin --apply. Inventario refleja veredictos recién guardados.
python3 scripts/ops/opencode-models-cleanup.py --check --probe-missing --inventory-out

# Descubrir candidatos en gateways y probarlos con tool call directo
python3 scripts/ops/opencode-models-cleanup.py --check \
  --discover freellmapi --discover omniroute --probe-discovered

# Digest sin red (lo ejecuta check-session.sh en cada arranque):
# pendientes de declarar, contextos estimados y veredictos caducados (>7 días)
python3 scripts/ops/opencode-models-cleanup.py --digest

# Inventario persistido SOLO de gratuitos (contexto, salida, tools, precio y
# último probe). Ruta por defecto: .agents/config/model-inventory.yaml del
# repo actual (gitignored; cada satélite la regenera al ejecutar el script).
python3 scripts/ops/opencode-models-cleanup.py --check --inventory-out
# o con ruta explícita (YAML o JSON por extensión):
python3 scripts/ops/opencode-models-cleanup.py --check --inventory-out /ruta/inv.yaml
```

- Estado de probes (veredicto, fecha, rate-limit, modelo servido):
  `~/.local/share/opencode/opencode-gateway-probes.jsonl` (XDG state).
  El `--apply` desde registro solo usa `tool_ok` de ≤7 días (`--probe-max-age`).

- **Inventario persistido de gratuitos** (`--inventory-out`): escribe
  `.agents/config/model-inventory.yaml` del repo actual (o la ruta indicada,
  YAML/JSON por extensión) con los modelos gratuitos visibles y su metadata:
  id, nombre declarado, motivo de gratuidad, contexto/salida/tools con fuente,
  precio, valores declarados de contexto/salida/tools y último probe. **Solo
  gratuitos**: un modelo de pago no es usable sin pago y no entra. Sin
  secretos (nunca `apiKey` ni `baseURL`; `credentials` solo guarda el *nombre*
  de la fuente). Versionado en el core desde Sprint 53 (T-274) para trazabilidad
  de la delegación `Antigravity → OpenCode`. La salida de `--check` sigue siendo
  la referencia para el informe humano; el YAML es la foto legible por agentes.
- **Gate obligatorio de frescura y exclusiones para delegación (`<7 días`)**:
  Antes de delegar con `scripts/agent/opencode-dispatch.sh`, el inventario debe
  tener `generated_at` con antigüedad `<7 días` (si caduca, regenerar con
  `python3 scripts/ops/opencode-models-cleanup.py --check --inventory-out`),
  solo se permiten modelos con `probe.status == tool_ok` vigente, y se respeta
  `.agents/config/model-denylist.yaml` (excluye `freellmapi/auto:solo-gratuitos`,
  `omniroute/auto/best-free`, `omniroute/auto/cheap` y `omniroute/static-best-free`
  por falta de garantía de solo-gratuitos).
- **Un probe `rate_limit`/`cooldown`/`timeout`/5xx es temporal, no un
  bloqueo**: el modelo sigue disponible, solo no respondió en la ventana de
  la prueba. El inventario lo marca en `probe.temporary` y ese estado jamás
  se usa para ocultar o deshabilitar; los gratuitos con cuota agotada siguen
  visibles (regla 7).

## Capa «declared» (T-273) — verificación de modelos declarados (solo lectura)

`scripts/ops/inference-matrix-declared.sh` es el adaptador de la capa
«declared» del orquestador inference-matrix (Sprint 52, T-273). A diferencia
de `opencode-models-cleanup.py` (que mantiene el selector: descubre, declara
y puede aplicar cambios de config), la capa declared **solo valida** los
modelos ya declarados en `~/.config/opencode/opencode.jsonc`: extrae solo
proveedor e IDs (nunca claves ni `baseURL`), y con `--probe`/`--report`
hace probe de texto + `--tools eco(valor=42)` x3 secuencial con pausa,
clasificando `ok`/`cooldown`/`429`/`error`/`no-tool-call`. Sin `--apply`:
nunca modifica config. Por defecto va en `--stub` (sin red, salidas
literales para tests); `--no-stub` es explícito y directo contra la
`baseURL` declarada. Tests: `tests/ops/inference-matrix-declared.sh` (16/16).

```bash
# Contrato --check (JSON T-269, apply_allowed:false, exit 0/20/30/64)
bash scripts/ops/inference-matrix-declared.sh --check

# Solo inventario declarado, sin probes ni red
bash scripts/ops/inference-matrix-declared.sh --declared

# Probe + clasificación con stubs (defecto seguro en T-273) y tabla MD
bash scripts/ops/inference-matrix-declared.sh --probe --pause 0
bash scripts/ops/inference-matrix-declared.sh --report --md-out /tmp/declared.md
```
- Cadenas FreeLLMAPI declaradas en OpenCode: `auto:contexto-1m` (contexto
  declarado 1000000 por el filtro 1M+, catálogo 800000: discrepancia marcada),
  `auto:codigo` (209715), `auto:blog` (800000), `auto:vision` (209715).
  `auto:default` sigue activa en el servidor; no tocar sin probe.
- Contextos marcados `(contexto estimado)` en el nombre: declarados con valor
  de muestra (104857/128000) porque el catálogo no daba contexto. Pueden
  compactar pronto si el modelo real admite más; revisarlos cuando el
  catálogo dé el dato (el `--check` los marca como discrepancia).

## Qué combo usar cuándo

| Uso | Combo | Contexto declarado |
|---|---|---|
| Conversación y tareas de Hermes | `calidad` | 131072 |
| Uso general, cuota amplia primero | `gratuito` | 128000 |
| Editorial / blog | `blog` | 128000 |
| Código / agentes locales | `codigo` | 128000 |
| Búsqueda web | FreeLLMAPI search | — |
| Texto sin herramientas / embeddings | Ollama local | según modelo |

Hermes remoto usa `calidad` con fallbacks Gemini 3.5 Flash → Flash Lite →
FreeLLMAPI `auto` → `qwen2.5:3b` (tool calling verificado el 2026-12-12).
Hermes local usa `auto` con fallback `auto/best-free`. No cambies ese orden
sin datos nuevos de la corrida E2E.

Verificado en la corrida del 2026-12-11: modelo servido y latencia por
combo, fallback forzado con combo efímero y limpieza, y endpoint de
búsqueda de FreeLLMAPI (`/v1/search`, 5 resultados). Sigue pendiente la
entrada de FreeLLMAPI en los combos de OmniRoute (posiciones propuestas,
sin aplicar: `gratuito` 3.º, `calidad` penúltimo, `blog`/`codigo` 4.º) y la
cuota de los proveedores que no exponen cabeceras («sin señal»).

## Reglas

1. **Solo gratuitos verificados.** Si un modelo no consta gratuito, no va
   en combos ni en tareas desatendidas. Nada de recargas ni métodos de pago.
2. **El panel no es la verdad.** Un proveedor puede figurar «correctos» y
   fallar en tráfico real. Antes de confiar, prueba.
3. **Claves solo por nombre.** Se inyectan con `infisical run --path=/shared`;
   nunca valores en chat, Git, documentos ni informes.
4. **Probes mínimos y secuenciales** para no quemar cuota.
5. **Sin tool calling verificado, fuera de agentes.** Responder texto no
   basta: el modelo debe emitir una llamada válida con argumentos
   correctos. Ollama local queda fuera de combos y fallbacks de agentes
   hasta demostrarlo modelo a modelo.
6. **Ocultar o deshabilitar exige evidencia e2e de fallo duro en el mismo
   run.** Nada de decisiones por detección estática (sufijo, credenciales):
   el probe manda, y un rate-limit/cooldown/timeout/5xx no es evidencia.
7. **Los gratuitos que fallan por cuota se quedan visibles.** No ocultar
   gratuitos con `Free usage limit reached`/429: pueden volver al renovar.
8. **`paso2 sin centinela` en modelos de razonamiento = reprobar antes de
   descartar.** Suele ser el presupuesto de tokens truncando su *thinking*
   (paso 2 con ≥1024). El 2026-12-12 rescató 11/14 candidatos así.
9. **Consentimientos y accesos por proveedor se anotan literales.**
   UnoRouter: consentir en `https://unorouter.com/consents`; sin acceso del
   token a un modelo el error es `This token has no access to model …`
   (no es consentimiento). Groq directo: tier con TPM tan bajo que el
   payload de OpenCode no cabe nunca (deshabilitado en el selector).
10. **Ojo con saldos de terceros en las cadenas.** Varios miembros 1M de
    `auto:contexto-1m` dependen de ElectronHub con saldo cero: pueden fallar
    hasta que renueve su crédito. El combo espejo en OmniRoute no se crea
    hasta que el probe de la cadena pase.
11. **Editar `~/.config/opencode/opencode.jsonc` siempre con parser JSON,
    nunca con conteo de llaves ni cortes por línea** (lección 2026-12-13: un
    borrado manual por brace-counting dejó el JSON inválido; OpenCode ignoró
    toda la config y el selector mostró el estado por defecto, sin freellmapi
    ni omniroute). Flujo seguro: backup con fecha → `json.loads` → mutar el
    dict → `json.dumps` → revalidar → `opencode reload`.
12. **Retirar un proveedor exige tres pasos, no solo el jsonc** (lección
    AnyAPI 2026-12-13): (1) borrar su bloque de `provider`/`providers` en el
    jsonc, (2) `opencode auth logout <id> <cred_id>` — con credencial en la
    DB, OpenCode sigue descubriendo el catálogo del proveedor aunque no esté
    declarado —, (3) `opencode reload` y verificar con `opencode models`.
    Caso AnyAPI: su cuota `:free` es un fondo diario **compartido entre
    todos los usuarios** («Rate limit reached: free-tier daily cap is shared
    across users»), así que los gratuitos dejan de ser fiables; proveedor
    retirado el 2026-12-13. Los modelos NVIDIA equivalentes siguen
    disponibles vía `openrouter` y `omniroute`. Ojo: el bloque puede vivir en
    `provider` **o** en `providers`; si queda en la otra sección, el catálogo
    sigue apareciendo aunque `auth` esté vacío. Verifica ambas con
    `grep -c anyapi` y `opencode models`.
13. **Rate-limit, cooldown y timeout son estados temporales, no bajas.**
    Los gratuitos que fallan por 429/`retry-after`, cooldown, timeout o 5xx
    siguen disponibles: la ventana se renueva. No ocultar, deshabilitar ni
    borrar por ese resultado; el inventario lo anota como `temporary` y solo
    un fallo duro (auth/acceso/consentimiento o respuesta incompleta) cuenta
    como evidencia para retirar.

## Verificar antes de confiar

```bash
# Selector completo: limpieza, límites y discrepancias (canónica, ver arriba)
python3 scripts/ops/opencode-models-cleanup.py --check

# Una pasarela concreta (modelos + probe mínimo)
infisical run --path=/shared -- bash scripts/agent/check-inference-gateway.sh \
  --url http://<nodo-inferencia>:20128/v1 --key-env OMNIROUTER_API_KEY \
  --model calidad --probe --json

# Matriz completa por capas (directas, FreeLLMAPI, combos) con tool calling
infisical run --path=/shared -- bash scripts/ops/inference-e2e.sh \
  --layer all --tools --targets .agents/config/inference-targets.yaml
```

## Cuota y renovación antes de trabajo largo

Antes de lanzar una tarea larga o desatendida, consulta cuota y renovación
con la capa directa del script E2E: captura las cabeceras de rate-limit del
proveedor (`x-ratelimit-*`, `retry-after`) y contrasta con lo declarado en
el YAML de objetivos (`quota_known`, `quota_period`, `quota_renews`).

```bash
infisical run --path=/shared -- bash scripts/ops/inference-e2e.sh   --layer direct --targets .agents/config/inference-targets.yaml
```

Si el informe dice «sin señal», el proveedor no expone cuota: no asumas que
queda margen; elige un destino con señal y cuota suficiente o espera a la
renovación conocida. Un 429 con `retry-after` manda: espera ese tiempo en
vez de reintentar en bucle quemando la cuota de los demás destinos.

## Si un combo falla

1. Repite el probe con `check-inference-gateway.sh` y anota el error
   clasificado (401/403 credencial, 404/410 modelo retirado, 429 cuota,
   5xx proveedor caído).
2. Baja un escalón: `calidad` → `gratuito` → FreeLLMAPI `auto`. Para
   código, `codigo` → `gratuito`. Nunca bajes a Ollama local en una tarea
   de agente: no llama a herramientas.
3. Si el fallo es 401/403 o 410, no reintentes en bucle: es credencial o
   modelo retirado; déjalo anotado para la revisión y sigue con el
   fallback.
4. Actualiza el YAML/runbook correspondiente con lo observado y la fecha.
