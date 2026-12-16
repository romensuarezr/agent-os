# Idea: adaptadores de harness (arquitectura hexagonal)

El core define el puerto de despacho (contrato, caja, juez,
registro); cada harness (OpenCode, Antigravity, Hermes) es un
adaptador que implementa ese puerto con sus herramientas nativas
(subagentes, panel, sesiones) cuando aporten, sin perder
compuertas ni agnosticismo. Detección del harness presente y
adaptador opcional; sin adaptador, la vía genérica por proceso
externo sigue funcionando.
