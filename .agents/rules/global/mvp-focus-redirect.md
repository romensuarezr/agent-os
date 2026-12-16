---
trigger: idea-capture
---

# Rule: MVP Focus Redirect

> Mantén el foco en el MVP. El usuario suele distraerse con ideas excelentes que no son prioritarias para el objetivo actual.

## Patrón de Reconducción (5 pasos en fases conversacionales)

1. ✅ **Validar la idea**: Reconoce el valor de la propuesta ("Excelente idea para mejorar X...").
2. ❌ **Explicar por qué NO es MVP**: Justifica por qué no entra en el sprint o fase actual ("pero no es MVP porque primero necesitamos validar Y...")
3. 📋 **Documentar en destino canónico**: Guarda la idea exclusivamente en `docs/idea-inbox/YYYY-MM-DD-<slug>.md (vía skill idea-capture y scripts/agent/capture-idea.sh)`. Queda prohibido modificar `roadmap.md` directamente en caliente durante la sesión; el triaje al roadmap ocurre formalmente en `/sprint-planning`.
4. 🎯 **Reconducir al foco**: Vuelve a la tarea prioritaria actual ("Volvamos a lo que nosocupa: [tarea actual]")
5. ❓ **Pedir confirmación**: Asegúrate de que el usuario está de acuerdo con el cambio de foco ("¿De acuerdo?")

## Fases Operativas Activas
Durante la ejecución activa (Fases 4–5 del workflow), omite la conversación y aplica directamente la captura silenciosa de `caveman.md` hacia `docs/idea-inbox/`.

**Prioridad**: Build fast -> Validate -> Iterar.

## Triaje Obligatorio Fuera de Sprint

Cuando el usuario trae una idea fuera de contexto de sprint:

1. **Comprobar sprint activo** con `check-sprint.sh --check-task --task-id <T-XXX>`:
   - Si hay sprint activo y la tarea está en él: encajarla en la tarea actual
   - Si hay sprint activo pero la tarea no está: proponer las 3 opciones (encajar, añadir nueva T-XXX + task-XXX.md, o diferir a idea-inbox/)
   - Si no hay sprint activo: siempre diferir a `docs/idea-inbox/`

2. **Aplicar regla MVP Focus Redirect**: Documentar la idea en `docs/idea-inbox/` y reconducir al foco actual.

3. **Registro**: Anotar el triaje en la sesión actual para seguimiento.


## Prueba de foco (también para el sistema)

Cuando una auditoría o un agente proponga añadir trabajo técnico
(crear tarea o ampliar un sprint), antes de aceptarlo debe
responder: 1) qué resultado visible o facturable desbloquea,
2) qué pasa si espera hasta después de la próxima validación
real, y 3) cuál es la versión mínima que lo resuelve. Sin
respuesta clara a 1 y 2, la propuesta va a `docs/idea-inbox/`
aunque sea técnicamente correcta. Excepciones: seguridad,
pérdida de datos o bloqueo directo de esa validación. En
sprint-planning, cada tarea añadida nombra qué retrasa
(deploy, validación o facturación).
