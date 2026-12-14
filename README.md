# Agent OS

Sistema de trabajo portable para agentes de IA: se instala en cualquier repositorio y le da una estructura operativa estándar —workflows, skills, reglas y scripts deterministas— para que el agente planifique, ejecute, se revise y registre su trabajo sin quemar cuota en lo que un script puede resolver a coste $0.

Pensado para quien coordina varios agentes y proyectos a la vez: tú decides, el coordinador planifica e instruye, los workers ejecutan en worktrees aislados y las compuertas deterministas verifican antes de integrar.

## Cómo funciona

```mermaid
flowchart LR
    O[Operador decide] --> C[Coordinador<br/>planifica e instruye]
    C --> W[Workers en worktrees<br/>modelos gratuitos verificados]
    W --> J[Juez determinista<br/>verify-goal + CI]
    J -->|PASS| I[Integración según perfil<br/>direct · pr-main · staging-gate]
    J -->|FAIL| C
    I --> O
```

- **Playbooks de orquestación** según tamaño y riesgo: ejecución directa, scout-then-build, plan-big-execute-small, worktrees paralelos y review-gate.
- **Delegación con inventario vivo**: solo modelos gratuitos con probe e2e reciente entran en la allowlist; combo o modelo directo se decide con benchmark, no a ojo.
- **Perfiles de integración por satélite**: cada repo declara si integra directo, por PR a main o con staging y puerta humana.
- **Informes con evidencia**: veredicto primero y marcas [H] hecho, [I] inferencia, [S] sin comprobar. Lo no comprobado no se presenta como hecho.
- **Agnóstico**: el core no contiene IPs, dominios ni rutas privadas; la flota y los satélites reales viven en configuración local fuera de git.

## Instalación

Instalador pineado a un tag de release explícito, nunca a una rama flotante:

```bash
# En el directorio del proyecto destino:
curl -fsSL https://raw.githubusercontent.com/romensuarezr/agent-os/v1.11.0/scripts/agent/install.sh | bash -s -- --tag v1.11.0 .

# Simulación sin tocar disco:
curl -fsSL https://raw.githubusercontent.com/romensuarezr/agent-os/v1.11.0/scripts/agent/install.sh | bash -s -- --tag v1.11.0 --check .
```

Es idempotente: reejecutarlo preserva tu onboarding, tu configuración local de flota y tus reglas modificadas.

Desde un clon local del core:

```bash
bash scripts/agent/install.sh --check /ruta/al/proyecto   # simulación y pre-flights
bash scripts/agent/install.sh /ruta/al/proyecto           # instalación adaptativa
bash scripts/agent/install.sh --minimal /ruta/al/proyecto # solo base universal
bash scripts/agent/install.sh --full /ruta/al/proyecto    # con módulos de infraestructura
```

En un repositorio con vida previa, primero auditoría de solo lectura y luego aplicación:

```bash
bash /ruta/a/agent-os/scripts/agent/audit-repo.sh          # genera docs/agent-os-audit.md
bash /ruta/a/agent-os/scripts/agent/audit-repo.sh --apply  # aplica renames y migra trackers
```

## Sincronizar y contribuir

```bash
bash scripts/agent/sync.sh --dry-run /ruta/al/proyecto  # simular
bash scripts/agent/sync.sh /ruta/al/proyecto            # sincronizar protegiendo personalizaciones
bash scripts/agent/contribute.sh                        # desde un hijo: proponer mejoras al core
```

## Estructura

- `.agents/skills/` — habilidades transversales: orquestación, inferencia gratuita, auditoría, planificación.
- `.agents/workflows/` — ciclo de vida de sesiones y sprints.
- `.agents/config/` — playbooks, inventario de modelos, esquemas de flota y satélites.
- `scripts/agent/` — instalación, sincronización, despacho a workers y compuertas.
- `templates/` — plantillas de tareas, sprints, informes y relevos.

## Para agentes y para humanos

- Si eres un agente trabajando en este repo, tu contrato es [AGENTS.md](AGENTS.md).
- Si quieres contribuir, empieza por [CONTRIBUTING.md](CONTRIBUTING.md).
- Las reglas nacidas de errores reales están en [docs/reglas-de-la-casa.md](docs/reglas-de-la-casa.md).
- Versión e historial: [changelog.md](changelog.md). Dirección del proyecto: [roadmap.md](roadmap.md).
