# Idea: sandbox del asistente de n8n en <nodo-inferencia>

> **Fecha**: 2026-12-21
> **Origen**: Operador
> **Estado**: 💡 REGISTRADA, NO APROBADA

## Contexto y Motivación
Propuesta de sandbox para el asistente de n8n en el <nodo-inferencia>, con los siguientes requisitos: 1) tres servicios (n8n server, worker DinD con privilegios, y worker de código); 2) runner DinD con privilegios para ejecutar contenedores; 3) aviso oficial de no producción en <nodo-servicios>; 4) claves gestionadas en Infisical; 5) puertos expuestos solo a través de Tailscale; 6) límites de memoria y CPU definidos; 7) endpoint healthz accesible desde <nodo-servicios>; 8) prueba mínima de ejecución de código (p. ej., script hello world). 9) estudio del uso de n8n para mejorar nuestro stack y operativa: identificar flujos actuales que puedan ser migrados a n8n, diseñar flujos nuevos que encajen con nuestra arquitectura, definir qué procesos se automatizan y cuáles permanecen manuales, y proponer una prueba de concepto MVP enfocada en una tarea de automatización ligera.

## Cambio respecto a la propuesta inicial
- **Runner privilegiado DinD descartado**: equivale a root en el host; n8n lo reserva a máquina dedicada sin nada más. Por tanto, queda descartado tanto en <nodo-inferencia> como en <nodo-servicios>.
- **Variante a estudiar**: Sysbox edición comunitaria gratuita, Docker-in-Docker sin privilegiar, comprobando soporte de distro/kernel antes de usarlo.

## Fase 0 (solo lectura, sin instalación)
1. Dry-run de Sysbox (verificación de compatibilidad de distro y kernel).
2. Comprobación de límites de RAM y puertos disponibles.
3. Prueba de conectividad: contenedor n8n en <nodo-servicios> alcanzando <nodo-inferencia> por la tailnet (Tailscale).
Ninguna de estas acciones instala software ni modifica entornos existentes.

## Evaluación de Impacto
- **Complejidad estimada**: M
- **Riesgo**: Por evaluar
- **Acción requerida**: Si el operador aprueba en planning, se formaliza como tarea.
