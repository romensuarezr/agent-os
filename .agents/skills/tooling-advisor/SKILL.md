---
name: tooling-advisor
description: Prospección pasiva y periódica de servicios desplegados en VPS/Coolify y de CLIs locales de la flota (OpenCode, Hermes, Orca, Infisical, Glances) mediante check-tooling-updates.sh ($0 tokens) y comprensión estructural complementaria de repositorios públicos vía DeepWiki MCP post-scout para formular propuestas técnicas estructuradas en docs/idea-inbox/ bajo el principio estricto de cero auto-ejecución, y contrato de actualización vía adaptadores declarados en .agents/config/tooling-registry.yaml (sin adaptador, prohibido improvisar: se propone crearlo).
---

# 🔭 Tooling Advisor (Prospección Pasiva de Flota y Propuestas)

Esta habilidad proporciona a los agentes de **Agent OS** un procedimiento estandarizado para auditar de forma determinista la obsolescencia o evolución de los CLIs y componentes de la flota, formulando propuestas estructuradas y redactadas en `docs/idea-inbox/`.

---

## ⛔ Principio Rector Inviolable: CERO AUTO-EJECUCIÓN

> [!CAUTION]
> **La habilidad `tooling-advisor` es estrictamente consultiva y propositiva.**  
> - **TERMINANTEMENTE PROHIBIDO** ejecutar actualizaciones desatendidas, instalaciones de binarios o modificaciones de paquetes en el sistema (`npm update`, `npm install -g`, `pip install --upgrade`, `git pull` en dependencias, `curl ... | bash`, etc.).  
> - **Única salida autorizada**: redacción de documentos de propuesta en `docs/idea-inbox/YYYY-MM-DD-<slug>.md` en estado `💡 REGISTRADA, NO APROBADA`.  
> - La decisión final de actualizar, descartar o postergar cualquier herramienta pertenece de forma soberana al operador humano o al consenso sellado en sprint planning.

---

## 🎯 Cuándo Usar Esta Habilidad

- **Rituales de Sprint Planning**: Durante la prospección scout de tooling para evaluar qué versiones de CLIs o motores están disponibles upstream.
- **Consultas del operador**: Cuando el usuario pregunte "¿qué herramientas tienen actualizaciones pendientes?" o "¿qué novedades hay en OpenCode / Hermes / Orca?".
- **Revisiones periódicas de gobernanza**: Para auditar la obsolescencia técnica de la flota sin consumir tokens de inferencia en la fase de descubrimiento.

---

## ⚙️ Protocolo Operativo Paso a Paso

```
┌─────────────────────────────────┐
│ check-tooling-updates.sh --json │  ──▶ Descubrimiento determinista ($0 tokens)
└────────────────┬────────────────┘
                 │
                 ▼
     ¿Hay versiones nuevas?
        ├── NO  ──▶ Informar "Flota al día" y finalizar
        │
        └── SÍ  ──▶ Prospección de changelog redactado (filtro anti-volcados)
                         │
                         ▼
             Generar propuesta formal en:
             docs/idea-inbox/YYYY-MM-DD-<slug>.md
             (💡 REGISTRADA, NO APROBADA)
```

### Paso 1: Ejecución Determinista de la Sonda ($0 Tokens)

**Por defecto, la sonda mira lo que no se autoactualiza: los servicios desplegados.**

```bash
# Inventario completo de servicios desplegados (SSH + upstream, solo lectura)
bash scripts/agent/check-tooling-updates.sh

# Informe estructurado o filtrado por servicio
bash scripts/agent/check-tooling-updates.sh --json
bash scripts/agent/check-tooling-updates.sh --tool umami --json
```

- Lee `.agents/config/tooling-registry.yaml` y `.agents/config/fleet.yaml`, y consulta cada nodo por SSH (`BatchMode=yes`, timeout corto).
- Compara tags fijados por versión y tags flotantes por digest local vs remoto (Docker Hub / GHCR / GitHub releases / PyPI).
- Estados posibles: `update_available`, `up_to_date`, `self_managed` (Coolify), `built_locally`, `stopped`, `unverified`, `not_found`, `host_unreachable`.
- Si un host, token o registro no responde, degrada a `unverified`/`host_unreachable`; nunca inventa un "al día".

Para los CLIs del host local y la generación de borradores:

```bash
bash scripts/agent/check-tooling-updates.sh --local --json
bash scripts/agent/check-tooling-updates.sh --local --generate-inbox
```

Si no hay actualizaciones confirmadas (`updates_available_count: 0` o `summary.updates_available: 0`), informa "flota al día" y detén el flujo.

### Paso 1.5: Lectura del Inventario Desplegado (Local vs. VPS)
La sonda cruza el registro declarativo con la realidad de la flota:
- **Hosts**: `fleet.yaml` declara rol y alias SSH; `deployed-inventory.py` inventaría contenedores en ejecución y detenidos.
- **Match**: imagen normalizada, alias de contenedor (`container_aliases`) y labels de Coolify (`coolify.resourceName`, `coolify.projectName`) para servicios construidos en local.
- **Versión actual**: tag fijado > label OCI `org.opencontainers.image.version` > digest. Los labels OCI implausibles (p. ej. la versión de Ubuntu de la imagen base) se descartan.
- **Auto-gestión**: `self_updates: true` (Coolify) se reporta como `self_managed` y no cuenta como actualización manual.
- **Imágenes construidas en local**: se marcan `built_locally`; su actualización pertenece al repo de la aplicación, no a un tag upstream.
- **Secretos**: la sonda no imprime variables de entorno ni credenciales; solo nombres de contenedor, imagen, tag y digest.

### Paso 2: Análisis Cualitativo y Filtro Anti-Volcados
Si una o más herramientas presentan `update_available: true`:
1. Identifica la herramienta, la versión instalada/declarada y la versión upstream.
2. Consulta el changelog o notas de la versión en el repositorio oficial o registro.
3. **Filtro Estricto de Contexto**:
   - ❌ **PROHIBIDO** volcar el markdown completo de releases o changelogs crudos extensos en la propuesta.
   - ✅ **OBLIGATORIO** sintetizar en 3-5 puntos clave:
     - Nuevas capacidades o comandos relevantes para Agent OS.
     - Correcciones de seguridad o bugs críticos.
     - Breaking changes o cambios en flags CLI.
     - Impacto operativo estimado (alto, medio, bajo).

### Paso 2.5: Comprensión Estructural Profunda con DeepWiki MCP (Fuente Secundaria Post-Scout)
Cuando se requiera comprender cómo una herramienta de código abierto implementa un patrón técnico o subsistema complejo sin clonar su repositorio completo en disco local, el agente puede apoyarse de forma complementaria en **DeepWiki MCP** (`https://mcp.deepwiki.com/mcp`, declarado en `.agents/config/fleet.example.yaml`):

1. **Gate Previo Scout-First**:
   - DeepWiki consume tokens de contexto y opera sobre una wiki generada en el momento de indexación.
   - Es estrictamente **posterior** al cribado determinista inicial con `scout.sh` o `check-tooling-updates.sh` ($0 tokens).
2. **Tres Guardarraíles Vinculantes**:
   - 🛡️ **Seguridad fail-closed (Repositorios Públicos Exclusivamente)**:
     - Queda **TERMINANTEMENTE PROHIBIDO** indexar o consultar repositorios que contengan credenciales privadas, secretos o código propietario interno. Su uso está acotado con exclusividad a repositorios públicos de código abierto.
   - 🔍 **Verdad Arquitectónica (HEAD First / Contraste Obligatorio)**:
     - DeepWiki es una **fuente secundaria**. Como la wiki puede sufrir deriva temporal frente al código fuente vivo, **toda conclusión, interfaz o patrón inferido debe contrastarse obligatoriamente contra el árbol real (HEAD de Git o descarga de archivos fuente específicos)** antes de ser aceptado en una propuesta técnica o diseño de sprint.
   - ⛔ **Cero Auto-Ejecución**:
     - Las conclusiones derivadas de DeepWiki sirven exclusivamente como insumo de comprensión para enriquecer la propuesta en `docs/idea-inbox/`. Nunca habilitan cambios de configuración ni despliegues desatendidos.

### Paso 3: Redacción de la Propuesta en `docs/idea-inbox/`
Crea un archivo nuevo siguiendo la convención de nomenclatura:
`docs/idea-inbox/YYYY-MM-DD-<herramienta>-v<version>.md`

La propuesta debe utilizar obligatoriamente la plantilla canónica a continuación.

---

## 📄 Plantilla Canónica de Propuesta (`docs/idea-inbox/`)

```markdown
# Idea: Actualización de [Nombre Herramienta] a v[X.Y.Z]

- **Fecha:** YYYY-MM-DD
- **Origen:** Sonda determinista check-tooling-updates.sh (T-174 / tooling-advisor).
- **Estado:** 💡 REGISTRADA, NO APROBADA
- **Tipo:** Tooling / Evolución de Flota.

## QUÉ (tareas para el planning, no el cómo)

1. **Evaluar compatibilidad:** Validar si la nueva versión introduce cambios en flags o configuración que afecten a la flota.
2. **Actualizar inventario:** Actualizar `.agents/config/fleet.yaml` y `.agents/config/fleet.example.yaml` con la nueva versión una vez aprobada.
3. **Verificar control plane:** Comprobar que la suite `tests/validate-control-plane.sh` permanece en 38/38 tras la actualización.

## Por qué (Justificación y Novedades Relevantes)

- **Versión actual**: [vX.Y.A]
- **Nueva versión upstream**: [vX.Y.Z] (vía [npm | GitHub | PyPI])
- **Síntesis de cambios clave** (extracto redactado, sin volcados crudos):
  - [Novedad 1 relevante para el sistema]
  - [Fix de estabilidad o seguridad]
  - [Compatibilidad o breaking change identificado]

## Impacto Estimado

- **Riesgo**: [Bajo | Medio | Alto]
- **Ámbito**: [Host local | Nodo de inferencia | Nodo de orquestación]
- **Coste de tokens**: $0 (inspección previa determinista).

## Hechos de entrada (verificados)

- Registro verídico upstream verificado con éxito vía `check-tooling-updates.sh`.
- Binario actual funcional en la flota.
- No existen dependencias rotas detectadas en el pre-flight.

## Descartado con motivo / Fuera de alcance

- Aplicar la actualización de forma desatendida o automática (violación de gobernanza).
- Modificar configuraciones en caliente sin validación previa del operador.
```

---

---

## 🔧 Actualizar una herramienta (contrato de adaptadores)

Esta sección no relaja el principio de cero auto-ejecución: ninguna actualización se aplica sin aprobación explícita del operador. Lo que regula es **cómo** se ejecuta una actualización ya aprobada, para que el agente no improvise comandos.

### Antes de actualizar: consultar el manifiesto

Antes de actualizar cualquier herramienta, el agente **debe** consultar `.agents/config/tooling-registry.yaml`, el manifiesto agnóstico del núcleo. Por cada herramienta declara:

- Fuente de la versión instalada/declarada.
- Registro oficial donde se comprueba la última versión.
- Adaptador de actualización declarado (ruta) o `manual`.

El núcleo —`check-tooling-updates.sh` y esta skill— es agnóstico: no conoce ninguna herramienta en concreto, solo lee el manifiesto.

### Si hay adaptador declarado: usarlo siempre

- Ejecutar primero el adaptador con `--check` y presentar su salida JSON al operador: versión actual, versión destino, precondiciones y riesgos.
- Ejecutar `--apply` **solo** con aprobación explícita del operador para esa herramienta y esa versión.
- Respetar las precondiciones del adaptador (copias previas, ventanas, servicios afectados) y su verificación posterior; si la verificación falla, reportar el fallo literal y no dar la actualización por buena.
- Prohibido saltarse el adaptador aunque el comando equivalente parezca trivial.

### Si no hay adaptador: prohibido improvisar

- **TERMINANTEMENTE PROHIBIDO** inventar el procedimiento de actualización: nada de `npm update`, `pip install --upgrade`, `curl ... | bash`, cambiar tags de imagen a mano en un panel o compose, ni equivalentes.
- La única salida es generar una propuesta en `docs/idea-inbox/` para crear el adaptador de esa herramienta, en estado `💡 REGISTRADA, NO APROBADA`, y esperar la decisión en sprint planning.
- `check-tooling-updates.sh --local --generate-inbox` propone la creación del adaptador cuando detecta una actualización disponible para un CLI local sin adaptador declarado. Los servicios desplegados no generan borradores automáticos: su propuesta se redacta a partir del inventario y del adaptador declarado.

### Adaptadores locales por satélite

- Los adaptadores viven en la capa local de cada satélite (`scripts/ops/` local o el repo de operaciones correspondiente); el manifiesto solo los referencia por ruta.
- Un adaptador **no viaja** a satélites que no usan esa herramienta, ni los scripts particulares de un satélite viajan al núcleo o a otros satélites. Cada satélite declara en su manifiesto solo las herramientas que usa.
- El conocimiento específico de cada herramienta lo encapsula su adaptador. Las skills específicas existentes (p. ej. `infisical-secrets`, `coolify-admin`) son ese conocimiento: el agente las consulta para entender precondiciones y riesgos, pero ejecuta siempre vía adaptador, nunca a mano.

### Herramientas con componentes separados

- Cuando una herramienta tiene componentes con ciclos distintos (p. ej. Infisical: CLI local frente a servidor en Coolify), se actualizan por **subcomandos separados** del adaptador, cada uno con su `--check`, su aprobación y su verificación. Nunca en una sola operación mezclada.
- El componente servidor, y en especial un gestor de secretos, exige **copia reciente verificada** antes de cambiar el tag de imagen; la imagen va siempre fijada por versión, **nunca `latest`**.

## 🛡️ Guardarraíles y Frontera Portable

1. **Higiene de localizadores (Check 22)**:
   - Prohibido incluir rutas absolutas personales (`/home/<usuario>/...`) o direcciones IP privadas en las propuestas o reportes.
   - Utilizar siempre placeholders canónicos (`<nodo-inferencia>`, `<nodo-orquestacion>`, etc.).
2. **Compatibilidad Multiplataforma**:
   - La sonda y la skill operan de forma agnóstica entre Linux y macOS.
3. **Sin Regresiones en Control Plane**:
   - Todo cambio o propuesta debe preservar el denominador inmutable de **38/38** en `tests/validate-control-plane.sh`.
