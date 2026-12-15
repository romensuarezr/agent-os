# AGENTS.md — agent-os

> Guía de arquitectura y operación para agentes que trabajan sobre el propio core de agent-os.

---

## ¿Qué es agent-os?

Sistema de trabajo portable para agentes de IA. Se instala en cualquier repositorio de código y proporciona una estructura operativa estándar: workflows, skills, rules y scripts bash que el agente usa para planificar, ejecutar y registrar su trabajo.

agent-os es ciudadano de primera clase de sí mismo — tiene su propio sprint, sus propias tareas, y usa sus propias herramientas para evolucionar.

---

## Estructura del repositorio

```
agent-os/
├── AGENTS.md                    ← este archivo (arquitectura y contrato de operación)
├── README.md                    ← intro pública
├── changelog.md                 ← historial de cambios del core
├── roadmap.md                   ← roadmap de evolución del core
├── .agents/
│   ├── AGENT_ONBOARDING.md      ← secuencia de boot determinista y pre-flights
│   ├── config/                  ← agent-registry.yaml, routing-policy.yaml, fleet.example.yaml
│   ├── profiles/                ← registro declarativo de perfiles de agentes (.yaml y .md)
│   ├── rules/                   ← reglas globales (agnósticas de stack)
│   ├── skills/                  ← skills globales instalables en proyectos hijos
│   ├── tasks/                   ← contratos de tareas activas del sprint
│   ├── workflows/               ← workflows globales (session-start, sprint-planning...)
│   ├── templates/               ← plantillas de tareas, sprints y onboarding de satélites
│   └── context/                 ← marcas de sincronización e inventario de skills
├── scripts/agent/
│   ├── install.sh               ← instalación en proyectos hijos (--self para bootstrapping)
│   ├── sync.sh                  ← sincroniza assets globales → proyectos hijos
│   ├── contribute.sh            ← promueve mejoras de hijos → core
│   ├── deliberate-plan.sh       ← motor determinista de arbitraje Coder-Reviewer ($0)
│   ├── design-digest.sh         ← generador de registro histórico de diseño con redacción
│   ├── check-sprint.sh          ← verifica estado del sprint activo
│   ├── check-session.sh         ← contexto de sesión para el agente
│   ├── check-inbox.sh           ← auditoría y lectura de inboxes
│   ├── check-inference-gateway.sh ← pre-flight de pasarelas de inferencia OpenAI-compatible
│   ├── secret-locate.sh          ← localizador y auditoría de secretos (solo lectura)
│   ├── generate-secrets-catalog.sh ← catálogo de secretos del repo (generado, sin valores)
│   ├── materialize-secrets.sh     ← vuelca la bóveda al .env del repo (inverso de import-secrets.sh)
│   ├── close-sprint.sh          ← cierra y archiva el sprint
│   ├── close-task.sh            ← cierra una tarea individual
│   ├── audit-repo.sh            ← detecta incompatibilidades en repos con vida previa
│   ├── audit-satellites.sh      ← auditoría determinista de integridad de scripts en satélites
│   ├── generate-digest.sh       ← genera resumen del estado del proyecto
│   ├── inventory-check.sh       ← firewall anti-duplicación de código
│   ├── scout.sh                 ← prospección OSS determinista (GitHub/npm/PyPI)
│   ├── verify-goal.sh           ← validador desacoplado de metas
│   ├── worktree-dispatch.sh     ← aprovisionamiento de ramas y worktrees
│   ├── worktree-merge.sh        ← integración controlada de cambios
│   └── lib/                     ← utilidades compartidas (detect-stack.sh, etc.)
├── docs/
│   ├── sprints/                 ← sprints del core (sprint-01-core.md, ...)
│   ├── adrs/                    ← Architecture Decision Records
│   ├── architecture/            ← topología y diseño de sistemas
│   ├── runbooks/                ← guías operativas paso a paso
│   ├── external-inbox/          ← entrada canónica de requerimientos externos
│   └── idea-inbox/              ← entrada canónica de ideas de mejora
├── templates/
│   ├── docs/                    ← plantillas de mvp-tracker, implemented, etc.
│   ├── freellmapi/              ← plantillas docker-compose y config freellmapi
│   ├── goals/                   ← plantillas de contratos de meta declarativos
│   ├── homepage/                ← plantillas compose y configuración dashboard
│   └── root/                    ← plantillas de changelog, roadmap
└── tests/                       ← suite de validación no destructiva (validate-control-plane.sh)
```


---

## Principios de diseño

1. **Scripts universales** — ningún script asume un stack concreto. Detección de stack en `lib/detect-stack.sh`.
2. **No destructivo por defecto** — modo detección siempre seguro. Modificaciones requieren `--apply` y working tree limpio.
3. **SRP estricto** — cada script, skill y workflow tiene una única responsabilidad.
4. **Global pequeño, local fino** — skills y rules globales son agnósticas. Lo específico vive en el proyecto hijo.
5. **Trazabilidad** — operaciones importantes generan marcas (`last-sync.md`, commits atómicos).
6. **Determinismo y coste 0 de tokens** — si una acción, consulta o auditoría es determinista, se resuelve mediante un script CLI/Bash local que devuelva un digest compacto, no quemando tokens de contexto o inferencia del LLM.
7. **Autonomía acotada por diseño (Régimen Desatendido A)** — El estándar operativo desacopla la gobernanza en dos niveles: Nivel Macro (aprobación humana sellada en sprint planning como única autorización habilitante) y Nivel Micro (deliberación técnica determinista con `deliberate-plan.sh`). En camino limpio (`CONSENSO` estricto, suite verde, diff en caja/allowlist, fidelidad macro, centinelas intactos, juez `PASS`, sin secretos, sin envíos ni contactos reales), el coordinador puede mergear el PR de la tarea y debe cerrar formalmente con `close-task.sh` (marca ✅ y archiva el task) antes de despachar la siguiente; el cierre queda cubierto por la misma autorización condicional. Ante cualquier desviación, el sistema aborta de inmediato a fail-closed escalando al operador en el chat. La puerta de envíos/contactos reales nunca se delega: siempre requiere OK humano explícito. (Nota histórica: corresponde al estándar denominado originalmente como «Opción D»).

---

## Flujo de datos

```
agent-os (core)
    │
    ├──sync.sh──────────────────▶  proyecto hijo (Kanarii, Polymarket, surf-app...)
    │                               assets globales → .agents/ del hijo
    │
    └──◀──contribute.sh──────────  proyecto hijo
                                    mejoras locales → PR al core
```

**Invariante**: `sync.sh` nunca va en dirección inversa. Para promover mejoras de un hijo al core se usa `contribute.sh`, que crea un PR.

---

## Trabajar sobre el propio core

Para operar agent-os sobre sí mismo, el agente usa el mismo flujo que en cualquier proyecto hijo, rigiéndose por el régimen **Desatendido** (avance desatendido en camino limpio tras aprobación del macro en planning, mediado por deliberación determinista y cierre atómico; conocido por el alias histórico «Opción D»):

```bash
# Ver estado del sprint activo
bash scripts/agent/check-sprint.sh

# Iniciar sesión de trabajo
bash scripts/agent/check-session.sh

# Planificar el próximo sprint del core
# Al planificar un sprint del core, usa el mismo workflow sprint-planning.md pero con estas categorías de tareas:
# Universalización / Bug del sistema / Nueva herramienta / DX / Documentación
#
# Fuentes del inbox: docs/external-inbox/ y docs/idea-inbox/
# No hay MVP tracker — el producto son los propios scripts.
```

### Bootstrapping inicial (una sola vez)

Si la estructura operativa del core no existe aún:

```bash
bash scripts/agent/install.sh . --self
```

El flag `--self` omite la copia de scripts (ya están) y solo crea las carpetas operativas que faltan.

---

## Herramientas CLI del Core

Tabla canónica de utilidades operativas y diagnóstico determinista:

| Script CLI | Responsabilidad principal | Coste de Tokens |
|---|---|:--:|
| `scripts/agent/deliberate-plan.sh` | Motor determinista de arbitraje Coder-Reviewer con timeout 5s y degradación offline a `SIN_REVISOR` | $0 |
| `scripts/agent/design-digest.sh` | Generador de registro histórico de diseño con redacción obligatoria (`lib/redact.sh`) y fail-closed | $0 |
| `scripts/agent/check-session.sh` | Diagnóstico de contexto y pre-flight determinista de sesión de desarrollo | $0 |
| `scripts/agent/check-tooling-updates.sh` | Sonda de actualizaciones: servicios desplegados por defecto (`--deployed`), CLIs con `--local` (obligatorio en CI/satélites sin SSH) y dedup offline con `--dedup-check` | $0 |
| `scripts/ops/deployed-inventory.py` | Inventario read-only de contenedores VPS/Coolify por SSH, cruce con el registro y comparación de tag/digest contra upstream | $0 |
| `scripts/agent/check-sprint.sh` | Verificación de estado de tareas del sprint activo | $0 |
| `scripts/agent/close-task.sh` | Cierre atómico de tarea, archivado de task file y digest de diseño | $0 |
| `scripts/agent/close-sprint.sh` | Cierre y empaquetado del sprint con actualización de histórico | $0 |
| `scripts/agent/fleet-doctor.sh` | Diagnóstico de herramientas locales, sondas de pasarela y conectividad de flota | $0 |
| `scripts/agent/check-inference-gateway.sh` | Pre-flight y validación de conectividad con pasarelas de inferencia | $0 |
| `scripts/agent/secret-locate.sh` | Localizador y auditoría de referencias a secretos sin filtrar valores | $0 |
| `scripts/agent/inventory-check.sh` | Firewall anti-duplicación de código antes de nuevas implementaciones | $0 |
| `scripts/agent/verify-goal.sh` | Validador desacoplado de metas de orquestación | $0 |
| `scripts/agent/merge-conditional.sh` | Verificador determinista del merge condicional del Régimen A: las 7 condiciones de §11.1 en código, fail-closed sin evidencia (CI, juez, test del comportamiento, caja, secretos, envíos, contactos) | $0 |
| `scripts/agent/security-scan.sh` | Escáner heurístico de seguridad estática para UIs públicas y satélites | $0 |
| `scripts/agent/ui-dynamic-audit.sh` | Auditoría dinámica headless de accesibilidad WCAG y excepciones de renderizado UI | $0 |
| `scripts/agent/promote-to-main.sh` | Promoción controlada de ramas de trabajo hacia `main` | $0 |
| `scripts/agent/audit-satellites.sh` | Auditoría determinista de integridad, permisos (+x) y desvíos en satélites | $0 |
| `scripts/agent/generate-skills-manifest.sh` | Generador determinista de inventario de skills y assets en skills-manifest.yaml | $0 |
| `scripts/agent/bytebox.sh` | Cliente determinista CLI para gestión soberana de snippets y comandos en ByteBox | $0 |
| `scripts/agent/adr-advisor.sh` | Evaluador determinista de memoria arquitectónica para sugerir formalización de ADRs | $0 |

---

## Política de breaking changes

Un cambio en el core es **breaking** si:
- Renombra o elimina un script que los proyectos hijos ya tienen instalado
- Cambia la firma de argumentos de un script existente
- Modifica la estructura de carpetas que los scripts esperan encontrar

Ante un breaking change:
1. Documenta el cambio en `docs/adrs/` con fecha y razonamiento
2. Actualiza `changelog.md`
3. Notifica en el commit con `BREAKING:` en el subject
4. Los proyectos hijos deberán re-ejecutar `sync.sh` para recibir la actualización

---

## Cuándo editar directamente vs. usar contribute.sh

| Situación | Acción |
|---|---|
| Eres el mantenedor del core y trabajas en el repo agent-os | Edita directamente, commit atómico |
| Encontraste una mejora trabajando en un proyecto hijo | Usa `contribute.sh` para crear PR al core |
| El cambio afecta solo al proyecto hijo | No lo subas al core |
| Tienes duda | Abre issue en agent-os con el contexto |

---

## Definición de Terminado (Definition of Done)

Todo trabajo, tarea o sprint desarrollado en el ecosistema de Agent OS debe satisfacer los criterios de calidad y completitud estipulados en la plantilla canónica [.agents/templates/DEFINITION_OF_DONE.md](.agents/templates/DEFINITION_OF_DONE.md):
- Pruebas y validaciones ejecutadas sin regresiones (`tests/validate-control-plane.sh` 38/38).
- Cero infraestructura personal ni secretos commiteados en el repositorio.
- Scripts y utilidades 100% deterministas y portables entre Linux y macOS.
- Documentación, changelog y roadmap sincronizados atómicamente antes del cierre.

---

## Convenciones de commits

```
feat(scope): descripción
fix(scope): descripción  
refactor(scope): descripción
docs(scope): descripción
BREAKING: descripción
```

Scopes habituales: `install`, `sync`, `audit`, `self`, `workflows`, `skills`, `rules`, `lib`
