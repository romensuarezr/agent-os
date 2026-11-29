---
version: "1.0.0"
category: media-production
name: media-storyboard-gate
description: Plantilla declarativa de compuerta de aprobación de storyboard (5-6 fotogramas) previa a renderizado o generación de vídeo.
created_at: "2026-11-29"
---

# Workflow Template: Media Storyboard Decision Gate

> **Objetivo**: Bloquear la invocación masiva de pipelines de renderizado pesado, APIs de generación de vídeo o pipelines GPU hasta que el operador o el Revisor haya validado formalmente el guión y el guión gráfico (storyboard de 5–6 fotogramas clave).

---

## 1. Metadatos de la Producción

- **ID de Producción / Campaña**: `PROD-XXXX`
- **Proyecto / Satélite**: `nombre-satelite`
- **Objetivo Audiovisual**: Explicativo / Demo de Producto / Spot Publicitario / Tutorial
- **Duración Estimada Total**: 30–60 segundos
- **Formato y Ratio**: 16:9 (Horizontal) / 9:16 (Vertical/Reels/TikTok) / 1:1 (Social)
- **Resolución Objetivo**: 1080p / 4K

---

## 2. Storyboard Estructurado (5–6 Fotogramas Clave)

Antes de cualquier generación audiovisual, completa la siguiente matriz de escenas:

| Fotograma | Tiempo (s) | Escena / Plano Visual | Guión / Locución (Voiceover) | Asset / Prompt de Generación | Criterio de Aprobación |
|:---:|:---:|---|---|---|---|
| **#1: Hook** | 00–05s | Primer plano impactante o problema inicial. | *"¿Cansado de la fricción operativa...?"* | Prompt visual de apertura o vector UI en alta resolución. | Claridad del gancho en los primeros 3 segundos. |
| **#2: Problema** | 05–12s | Demostración visual de la fricción actual o bloqueo. | *"Gestionar procesos manuales cuesta horas..."* | Captura contextual o animación de error/bloqueo. | El dolor del usuario queda claramente identificado. |
| **#3: Revelación** | 12–20s | Introducción de la solución o interfaz del producto. | *"Con nuestra plataforma, todo fluye..."* | Mockup de UI en funcionamiento / render de producto. | Identidad visual y branding alineados con la marca. |
| **#4: Beneficio** | 20–35s | Secuencia dinámica con las 2 o 3 características clave. | *"Despliega en minutos, escala sin fricción..."* | Animación de interfaz o metraje B-roll relevante. | Ritmo ágil, sin texto saturado en pantalla. |
| **#5: Prueba Social** | 35–45s | Métrica de impacto, logo o testimonio resumido. | *"Validado por más de 500 equipos..."* | Infografía o badge visual de validación. | Datos legibles y contraste óptimo (WCAG AA). |
| **#6: CTA** | 45–60s | Pantalla final de llamada a la acción clara. | *"Visita satelite.example.com y pruébalo gratis."* | Logo principal + URL + botón de acción visual. | URL y oferta 100% visibles y sin ambigüedades. |

---

## 3. Lista de Verificación Pre-Render (Checklist)

- [ ] **Coherencia de Estilo**: Mismo estilo visual (ilustración, 3D, UI realista) en los 6 fotogramas.
- [ ] **Tono de Voz**: El guión sonoro refleja la voz de marca del satélite.
- [ ] **Derechos de Assets**: Todas las imágenes, tipografías y audios son libres de regalías o con licencia corporativa.
- [ ] **Sin Secretos ni PII**: Ningún fotograma expone claves de API, emails privados ni URLs de staging privadas.
- [ ] **Duración de Lectura**: Cada texto en pantalla tiene tiempo suficiente para ser leído cómodamente.

---

## 4. Compuerta de Decisión (Decision Gate)

> 🛑 **COMPUERTA OBLIGATORIA (L3)**: Queda estrictamente prohibido lanzar tareas de renderizado (Blender, Remotion, FFmpeg, APIs de vídeo generativo) sin que el estado siguiente sea `APROBADO`.

- **Estado de la Compuerta**: `[PENDIENTE | APROBADO | RECHAZADO]`
- **Evaluador**: Humano (Operador) o Revisor designado
- **Fecha de Decisión**: `YYYY-MM-DD HH:MM UTC`
- **Observaciones o Correcciones**:
  - *(Anotar ajustes de copy, timings o referencias visuales antes de renderizar)*
