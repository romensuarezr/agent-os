# Régimen de Deliberación Técnica y Revisor Adversarial

> Arquitectura de gobernanza técnica desacoplada para el régimen desatendido de Agent OS.

---

## 1. Motivación y Evolución

El análisis empírico de 104 ciclos de deliberación histórica (`docs/sprints/design-decisions/T-*-raw.json`) demostró que un revisor que evalúa exclusivamente un borrador de plan sintético (`plan-draft.md` < 4KB) tiende a operar como *rubber-stamp* pasivo (100% de consenso en primera ronda), sin capacidad de detectar desvíos técnicos reales introducidos durante la fase de codificación.

A partir de Sprint 45 (T-238), el sistema evoluciona hacia una compuerta adversarial dual:
1. **Fase Pre-Plan**: Auditoría estática de caja de archivos, dependencias, inventario y fidelidad al diseño macro.
2. **Fase Post-Implementación (`--diff`)**: Auditoría adversarial sobre el `git diff` real generado contra el task file antes de autorizar el merge y cierre.

---

## 2. Asignación de Modelos e Inferencia

El Revisor Ejecutor prioriza modelos con alta capacidad de razonamiento crítico y bajo sesgo de complacencia (anti-sycophancy).

### Configuración en `routing-policy.yaml`

```yaml
deliberation_and_review:
  description: "Auditoría cruzada de planes, verificación de pre-existencias en git y red-teaming (rol reviewer)"
  primary: "freellmapi"
  secondary: "omniroute"
  fallback: "ollama-local"
  timeout_seconds: 5
  max_automatic_rounds: 1
  preferred_model: "gemini-4-hydrogen-medium"
  fallback_model: "gemini-4-hydrogen-high"
  agy_revisor:
    enabled: true
    model: "gemini-4-hydrogen-medium"
    timeout_seconds: 60
    effort: "medium"
  orca_revisor:
    enabled: true
    agent: "opencode"
    role: "qa-judge"
    timeout_seconds: 60
```

### Precedencia de Selección de Modelo

1. Flag explícito CLI: `--model <nombre>`
2. Variable de entorno: `AGY_MODEL_OVERRIDE`
3. Configuración declarativa: `deliberation_and_review.agy_revisor.model` o `preferred_model` en `.agents/config/routing-policy.yaml`
4. Fallback por defecto: `gemini-4-hydrogen-medium`

---

## 3. Protocolo de Auditoría de Diffs (`--diff`)

Al invocar `scripts/agent/deliberate-plan.sh --diff <TARGET>`, el compilador de especificaciones (`generate-reviewer-spec.sh`) inyecta la sección `## 6. DIFF POST-IMPLEMENTACIÓN A AUDITAR` junto con directivas obligatorias de rechazo:

- **Violación de Caja de Archivos**: Cualquier modificación sobre archivos no autorizados en la sección `## Caja de archivos` del contrato de tarea (`.agents/tasks/task-XXX.md`) gatilla inmediatamente `ESCALADO_A_HUMANO` o `REVISADO_CON_CAMBIOS`.
- **Integridad de Centinelas**: Intentos de eludir pruebas, desactivar aserciones en tests o relajar centinelas PRE/POST son clasificados como violaciones de seguridad críticas.
- **Higiene de Secretos y Datos**: Detección de claves API, tokens, contraseñas, URLs con IPs privadas o rutas de directorios personales.

---

## 4. Garantías de Presupuesto y Degradación Offline

- **Presupuesto HTTP**: 5 segundos máximo con fallback determinista.
- **Degradación Segura**: Si no hay conectividad con la pasarela de inferencia o los CLIs no están disponibles, el motor degrada en menos de 1 segundo a `SIN_REVISOR` ($0 tokens).
- **Aislamiento**: Invocaciones mediante subprocesos aislados (`env -i` con whitelist explícita) para evitar filtración de variables de entorno hacia modelos o prompts.
