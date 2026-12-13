# Task T-274 — Inventario vivo y auditoría de exclusiones

## Estado
🟡 En curso

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 53 / 2026-12-13
- **Diseño y arquitectura aprobados por**: Humano (`"A, aprobado, retira de .gitignore."`)
- **Decisiones e interfaces selladas**:
  - Retirar `.agents/config/model-inventory.yaml` de `.gitignore:120-122` para incorporarlo al PR en borrador.
  - Declarar la denylist explícita en `.agents/config/model-denylist.yaml` (incluyendo `freellmapi/auto:solo-gratuitos` aunque salga `tool_ok`).
  - Auditar la composición real de `omniroute/auto/best-free` y `omniroute/auto/cheap`; si no se demuestra que solo sirven gratuitos, añadirlos a la denylist.
  - Actualizar `.agents/skills/inferencia-gratuita/SKILL.md` para documentar la regeneración obligatoria con `python3 scripts/ops/opencode-models-cleanup.py --check --inventory-out` y el gate de frescura `<7 días` (`probe_max_age: 7`) antes de delegar.
  - Cero secretos (`apiKey`, `baseURL`, tokens) en Git.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
- `.gitignore`
- `.agents/config/model-inventory.yaml`
- `.agents/config/model-denylist.yaml`
- `.agents/skills/inferencia-gratuita/SKILL.md`

## Criterios de aceptación
1. `.agents/config/model-inventory.yaml` no está en `.gitignore` y está listo para el PR en borrador (sin secretos).
2. `freellmapi/auto:solo-gratuitos` consta excluido en `.agents/config/model-denylist.yaml` con motivo literal.
3. Evidencia de auditoría de composición de `omniroute/auto/best-free` y `omniroute/auto/cheap` registrada (si no demostrable 100% gratuito, excluidos).
4. `.agents/skills/inferencia-gratuita/SKILL.md` documenta regeneración `--inventory-out` y regla dura `<7 días`.
