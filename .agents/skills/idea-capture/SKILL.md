---
name: idea-capture
description: Captura ideas fuera de foco a docs/idea-inbox/ con capture-idea.sh y sigue con la tarea activa.
---

# Skill: idea-capture

Cuando el operador lance una idea fuera del foco (rule caveman,
Protocolo Captura Silent): no debatas ni analices. Captura con
`scripts/agent/capture-idea.sh --title "..." --context "..."`,
el script commitea y pushea solo ese archivo a main con guardas; responde «💡 Capturado en idea-inbox. Seguimos.» y continúa con
la tarea activa. El triaje al roadmap ocurre en sprint-planning,
nunca en caliente.
