# Task-239: Auditoría Heurística de Seguridad para UIs Públicas (`security-scan.sh`)

## Objetivo
Implementar `scripts/agent/security-scan.sh` como escáner estático determinista ($0 tokens) para auditar aplicaciones con UI pública y frontend web, conectándolo con `.agents/skills/security-audit/SKILL.md` y las compuertas de verificación del core.

## Contexto técnico
Actualmente la skill `security-audit` es puramente descriptiva y carece de un script ejecutable determinista, mientras que `audit-web-compliance.sh` se enfoca solo en páginas legales y cabeceras. Las aplicaciones web con UI pública desplegadas en satélites requieren comprobaciones automáticas contra sinks XSS (`dangerouslySetInnerHTML`, `eval`), exposición no intencionada de secretos en variables cliente (`NEXT_PUBLIC_*`, `VITE_*`), Server Actions sin validación de sesión y políticas CSP excesivamente permisivas.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 45 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - Crear `scripts/agent/security-scan.sh` con salida formateada estándar compatible con el harness (digest resumido, códigos de salida: 0=clean/info, 1=findings bloqueantes/severos, 2=error de uso).
  - Reglas heurísticas estáticas ($0 tokens) obligatorias:
    1. Sinks XSS y bypass de sanitización (`dangerouslySetInnerHTML`, `innerHTML`, `document.write`, `eval`).
    2. Filtrado de credenciales / claves privadas en variables públicas de build (`NEXT_PUBLIC_`, `VITE_`, `REACT_APP_`).
    3. Rutas y Server Actions públicas sin guardas de autenticación o verificación de sesión.
    4. Detección de CSP permisivas (`unsafe-eval`, `unsafe-inline` en directivas críticas).
  - Wrapper opcional y degradable si existen herramientas CLI en `$PATH` (`semgrep`, `gitleaks`, `osv-scanner`).
  - Actualizar `.agents/skills/security-audit/SKILL.md` para convertirla en skill ejecutable respaldada por el nuevo script.
  - Integrar llamada opcional/pre-flight en `scripts/agent/verify-goal.sh` y/o `close-task.sh`.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/security-scan.sh` (nuevo)
- `.agents/skills/security-audit/SKILL.md`
- `scripts/agent/verify-goal.sh`
- `scripts/agent/close-task.sh`
- `tests/validate-control-plane.sh` (añadir validación del nuevo script)

## Criterios de done
- [x] `scripts/agent/security-scan.sh` creado con permisos de ejecución (+x) y compatible con Linux y macOS.
- [x] Escaneo heurístico determinista ($0 tokens) detecta patrones de riesgo XSS, variables públicas de build con nombres sensibles y CSP laxas.
- [x] Wrapper transparente para `semgrep`/`gitleaks`/`osv-scanner` con fallback limpio si no están instalados.
- [x] `.agents/skills/security-audit/SKILL.md` actualizada referenciando el script determinista.
- [x] `validate-control-plane.sh` valida la presencia y sintaxis de `security-scan.sh`.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `CONSENSO` (Tier: agy / Modelo: gemini-4-hydrogen-medium)
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5) — Régimen Desatendido (Aprobado en planning: "A, aprobado")
- [x] APROBADO recibido — fecha/hora: 2026-11-29 11:38 UTC
- [x] Rama creada: multi-agent
- [x] Lock activo: no requerido en commit directo
- [x] Sesión cerrada correctamente
