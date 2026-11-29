# Calibración de Paralelismo de Workers (Orca Worktrees $C=2$ & Hydrogen) — Sprint 45

> **Documento Canónico de Evaluación de Gate**  
> **Fecha**: 29 de Noviembre de 2026  
> **Autor**: Antigravity Control Plane Maintenance  
> **Compuerta Contractual Evaluada**: Gate formalizado en T-140 (`docs/sprints/sprint-24-observation-report.md`) y reevaluado en T-240  
> **Estado de la Calibración**: Finalizado con éxito  
> **Dictamen Vinculante**: 🟢 **GO** (Cumplimiento de 100% de umbrales cuantitativos y cualitativos)

---

## 1. Resumen Ejecutivo y Dictamen Vinculante

En el Sprint 25, la compuerta de paralelismo arrojó un veredicto contractual vinculante de `NO-GO` debido a la contención y saturación de pasarelas de inferencia locales (P95 de 63.28s, 0% en Tier 1 < 10s, degradación universal a `SIN_REVISOR`).

Con la introducción en el Sprint 45 del **Revisor Desatendido Adversarial con Hydrogen** (T-238) y el aprovechamiento del runtime moderno de Antigravity CLI (`agy`) junto a `orca-reactive-wait.sh`, se re-ejecutó la batería de calibración contractual estipulada en el Gate T-140:
- **10 ejecuciones sintéticas** (`T-BENCH-01` a `T-BENCH-10`).
- **5 lotes de concurrencia** ($C=2$).
- **Método de Percentiles**: Nearest-Rank ($rank = \lceil (P/100) \times N \rceil$).

### Evaluación Matemática de la Compuerta de T-140

| Criterio Evaluado | Umbral Contractual (T-140) | Tanda Sprint 25 (Full-Stack T-145) | Tanda Sprint 45 (T-240 Hydrogen C=2) | Veredicto Criterio |
|---|:---:|:---:|:---:|:---:|
| **1. Latencia P95** | **< 45.0s** | 63.28s | **9.93s** | ✅ **CUMPLE** (-84.3%) |
| **2. Latencia Máxima Individual** | **< 60.0s** | 63.28s | **9.93s** | ✅ **CUMPLE** (-84.3%) |
| **3. Disponibilidad Tier 1** | **≥ 95.0%** | 0.0% (0/10) | **100.0% (10/10)** | ✅ **CUMPLE** (+100.0%) |
| **4. Terminales Huérfanas** | **Exactamente 0** (`delta_active == 0`) | 0 | **0 (0 activas antes y después)** | ✅ **CUMPLE** |

### ⚖️ Dictamen Vinculante
**DICTAMEN: GO**.  
La batería de calibración $C=2$ satisface holgadamente todos y cada uno de los umbrales del Gate contractual de T-140. La combinación del Revisor Hydrogen con aislamiento estricto y ejecución reactiva elimina el cuello de botella histórico de inferencia, habilitando el levantamiento progresivo de la restricción de paralelismo.

---

## 2. Marco Contractual del Gate de Paralelismo (T-140)

Las condiciones contractuales verificadas determinísticamente son:
1. **Presupuesto Temporal Estricto**: P95 inferior a 45.0 segundos (obtenido: **9.93s**).
2. **Tope Absoluto por Ejecución**: Máxima individual inferior a 60.0 segundos (obtenido: **9.93s**).
3. **Resiliencia Tier 1**: Al menos el 95.0% de las deliberaciones resueltas en Tier 1 sin degradación a cascadas secundarias (obtenido: **100.0%**).
4. **Higiene Absoluta de Runtime**: Cero procesos zombies o terminales en estado `active` tras la finalización de los lotes (`delta == 0`).

---

## 3. Desglose de Ejecución y Métricas

### 3.1 Resumen Estadístico (Nearest-Rank)

```
N = 10 ejecuciones | Concurrencia C = 2 (5 lotes)
Mínima:              7.7822s
Mediana (P50):       8.5996s
P90:                 9.5688s
P95:                 9.9330s
Máxima:              9.9330s
Tasa Tier 1:         100.0% (10/10 resueltos por agy / gemini-4-hydrogen-medium)
Veredicto Revisor:   10/10 CONSENSO
Censo Terminales:    0 activas pre / 0 activas post / 0 huérfanas
```

### 3.2 Desglose Individual por Lote

| Lote | Tarea A | Latencia A | Tier A | Veredicto A | Tarea B | Latencia B | Tier B | Veredicto B |
|:---:|---|:---:|:---:|:---:|---|:---:|:---:|:---:|
| **1** | `T-BENCH-01` | 8.88s | agy (Hydrogen) | CONSENSO | `T-BENCH-02` | 7.78s | agy (Hydrogen) | CONSENSO |
| **2** | `T-BENCH-03` | 8.21s | agy (Hydrogen) | CONSENSO | `T-BENCH-04` | 9.11s | agy (Hydrogen) | CONSENSO |
| **3** | `T-BENCH-05` | 9.02s | agy (Hydrogen) | CONSENSO | `T-BENCH-06` | 8.60s | agy (Hydrogen) | CONSENSO |
| **4** | `T-BENCH-07` | 7.93s | agy (Hydrogen) | CONSENSO | `T-BENCH-08` | 9.57s | agy (Hydrogen) | CONSENSO |
| **5** | `T-BENCH-09` | 9.93s | agy (Hydrogen) | CONSENSO | `T-BENCH-10` | 8.59s | agy (Hydrogen) | CONSENSO |

---

## 4. Factores Determinantes de la Mejora

1. **Inferencia de Alta Capacidad y Baja Latencia**:  
   El reemplazo de la inferencia local sobrecargada por modelos Hydrogen (`gemini-4-hydrogen-medium`) a través del harness de Antigravity redujo los tiempos de deliberación de >60s por turno a una media de ~8.6s, absorbiendo dos solicitudes simultáneas sin degradación ni contención de sockets.

2. **Aislamiento POSIX y Limpieza en /tmp**:  
   La ejecución concurrente no produjo colisiones de contexto ni archivos huérfanos gracias al particionado temporal por tarea y a los centinelas PRE/POST de `deliberate-plan.sh`.

3. **Cero Polling Innecesario**:  
   La arquitectura orientada a eventos previene la saturación de CPU observada en versiones tempranas del arnés.

---

## 5. Recomendaciones de Gobernanza

1. **Autorización de Concurrencia $C=2$**:  
   Se recomienda autorizar el modo experimental concurrente ($C=2$) para tareas independientes en el sprint planning a partir de Sprint 46, manteniendo compuertas de rollback a modo secuencial si se detecta saturación en pasarelas externas.

2. **Evidencia Estructurada**:  
   Los resultados numéricos completos quedan archivados en `.agents/context/bench-results-sprint45.json`.
