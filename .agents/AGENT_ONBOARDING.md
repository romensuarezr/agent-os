# AGENT_ONBOARDING.md — agent-os Core

> Secuencia canónica de arranque determinista (boot sequence) para agentes de IA que operan sobre el repositorio del núcleo de **agent-os**.

---

## 🎯 Secuencia Canónica de Arranque (Boot Sequence)

Sigue estrictamente estos pasos numerados al iniciar cualquier interacción con este repositorio:

### 1. Lectura de Arquitectura y Contrato Base
No leas [AGENTS.md](../AGENTS.md) completo por defecto: el arranque
único (T-297) es el catálogo de `.agents/workflows/session-start.md`.
Consulta AGENTS.md por sección solo cuando una decisión lo necesite.

### 2. Arranque único
Ejecuta solo el catálogo de arranque de
`.agents/workflows/session-start.md` (check-session, digest,
check-sprint --next). Ningún otro documento repite esos checks.

### 3. Descubrimiento de Habilidades (Skills)
Consulta el catálogo consolidado en:
[.agents/context/skills-inventory.md](.agents/context/skills-inventory.md)  
Identifica la skill adecuada para la tarea antes de inventar herramientas o duplicar lógica existente.

### 4. Pre-flights
Solo los que declare el satélite en su configuración local. El core es
agnóstico: no exige GitHub, Infisical, Tailscale ni Docker para arrancar.

### 5. Mapa de Navegación del Repositorio ("¿Dónde está cada cosa?")

| Dominio | Ruta Canónica | Propósito |
|---|---|---|
| **Reglas Globales** | [.agents/rules/global/](.agents/rules/global/) | Reglas agnósticas de comportamiento, calidad y gobernanza para agentes. |
| **Gobernanza Determinista** | [.agents/rules/global/deterministic-execution.md](.agents/rules/global/deterministic-execution.md) | Regla canónica anti-improvisación, pre-flights obligatorios y verificación determinista. |
| **Configuración Runtime** | [.agents/config/](.agents/config/) | Registro de agentes, routing, manifiesto de skills y overlays locales de flota. |
| **Habilidades (Skills)** | [.agents/skills/](.agents/skills/) | Directorios modulares con `SKILL.md` que capacitan al agente en tareas especializadas. |
| **Workflows** | [.agents/workflows/](.agents/workflows/) | Protocolos paso a paso para ceremonias (`session-start`, `session-close`, `sprint-planning`). |
| **Scripts CLI de Agente** | [scripts/agent/](scripts/agent/) | Herramientas deterministas en Bash/Python para auditoría, instalación, sincronización y tests. |
| **Inbox de Requerimientos** | [docs/external-inbox/](docs/external-inbox/) | Requerimientos de producto y manifiestos externos a procesar en sprint planning. |
| **Inbox de Ideas** | [docs/idea-inbox/](docs/idea-inbox/) | Propuestas técnicas e ideas de mejora pendientes de evaluación para el roadmap. |
| **Sprints y Planificación** | [docs/sprints/](docs/sprints/) | Sprints activos y archivo histórico de sprints completados (`_archived/`). |
| **Tareas Activas** | [.agents/tasks/](.agents/tasks/) | Contratos escritos de tareas del sprint activo (`task-XXX.md`). |
| **Plantillas** | [templates/](templates/) | Plantillas de servicios de infraestructura, documentos raíz y metas (`goals`). |

### 6. Mapa de Fases de Auditoría ("¿Qué regla cubre qué fase?")

Para evitar duplicidades o dispersión, las 4 reglas globales de análisis y auditoría cubren fases sucesivas del ciclo de desarrollo:

| Fase del Ciclo | Regla Canónica | Responsabilidad y Pregunta Clave |
|---|---|---|
| **1. Diagnóstico Inicial** | [.agents/rules/global/analysis-principles.md](.agents/rules/global/analysis-principles.md) | **¿Cuál es el problema real?** Análisis riguroso, lectura de logs y evidencia empírica sin asumir causas a ciegas. |
| **2. Selección de Tooling** | [.agents/rules/global/tool-decision-flow.md](.agents/rules/global/tool-decision-flow.md) | **¿Cómo lo resolvemos sin reinventar la rueda?** Árbol de decisión determinista: Flota > OSS > Free > Premium. |
| **3. Prevención de Duplicados** | [.agents/rules/global/dry-architecture.md](.agents/rules/global/dry-architecture.md) | **¿Existe ya esta lógica?** Firewall DRY: reutilizar módulos y helpers existentes antes de crear archivos nuevos. |
| **4. Modificación Segura** | [.agents/rules/global/audit-before-refactor.md](.agents/rules/global/audit-before-refactor.md) | **¿Qué impacto tiene el cambio?** Auditoría de acoplamiento, dependencias y contratos antes de editar código vivo. |

### 7. Gobernanza de Secretos y Fricción Deliberada (.env vs Infisical)

Agent OS impone **fricción explícita e intencional** en la gestión de credenciales y secretos (Decisión 5B):
- **Cero creación mágica de `.env`**: Ningún script ni agente debe generar o autocompletar archivos `.env` sin intervención consciente. El manejo de claves privadas requiere deliberación humana.
- **Fuente Canónica Centralizada**: La flota delega la gestión de secretos en **Infisical**. El acceso se hace **solo** mediante esta lista cerrada: `secret-locate.sh` (leer metadatos), `secrets.sh` (escribir/rotar sin valor por `argv`), `import-secrets.sh` (`.env` → bóveda), `materialize-secrets.sh` (bóveda → `.env` local), `redact.sh` (filtrar diagnósticos) y `verify-secrets.py` (auditar). **No hay vía alternativa**: si ninguno cubre la necesidad, el agente **se para y propone** el script o la ampliación; no improvisa con el CLI crudo.
- **Invariante L3**: Queda estrictamente prohibido versionar o commitear archivos `.env`, tokens o claves privadas (ver [`agent-permissions.md`](.agents/rules/global/agent-permissions.md) nivel L3). Los repositorios deben versionar únicamente plantillas desensibilizadas (`.env.example`).

---

## 🚫 Restricciones Críticas de Gobernanza
- **Ejecución determinista obligatoria**: Regida canónicamente por [.agents/rules/global/deterministic-execution.md](.agents/rules/global/deterministic-execution.md). Prohibido improvisar código o scripts ad-hoc en caliente.
- **Verificación determinista previa**: Nunca asumir que un servicio o endpoint existe sin comprobación previa mediante `bash scripts/agent/fleet-doctor.sh`.
- **Nunca trabajar directamente en la rama principal (`main`)**: utiliza siempre ramas de feature (`feat/T-XXX-...`).

