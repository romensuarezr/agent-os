---
name: security-audit
description: Escáner estático determinista para satélites — autorización de rutas, firma JWT, IDOR, sinks XSS en UIs públicas y exposición de secretos en builds cliente — con digest de severidad archivo:línea, sin red ni ejecución de exploits.
tools:
  - scripts/agent/security-scan.sh
  - grep
  - rg
---

# Skill: Security Audit (Auditoría Defensiva Estática de UIs y Satélites)

Escanea código de aplicaciones satélite (web, UIs públicas, APIs) con patrones estáticos deterministas y la utilidad ejecutable `scripts/agent/security-scan.sh` ($0 tokens, sin red).

Detecta fallos de autorización, sinks XSS en el DOM (`dangerouslySetInnerHTML`, `innerHTML`, `eval`), exposición accidental de secretos en variables de build públicas (`NEXT_PUBLIC_`, `VITE_`), políticas CSP permisivas, Server Actions desprotegidas y vulnerabilidades JWT/IDOR.

---

## 1. Cuándo Activar este Skill

- Auditoría defensiva de un satélite (web/app/API) antes de publicar o tras tocar autenticación, autorización o componentes UI frontend.
- Revisión de seguridad solicitada explícitamente por el operador.
- Pre-flight de seguridad antes del merge y despliegue en Coolify.
- NO para: escaneo de vulnerabilidades dinámico, pentesting activo o explotación (fuera de alcance).

---

## 2. Invocación y Herramienta Canónica

El núcleo proporciona el script determinista ejecutable:

```bash
# Escaneo estándar del proyecto o directorio
bash scripts/agent/security-scan.sh --path src

# Escaneo estricto con salida JSON estructurada
bash scripts/agent/security-scan.sh --path . --strict --json

# Escaneo incremental acotado a los archivos modificados en un diff
bash scripts/agent/security-scan.sh --diff HEAD~1
```

Opcionalmente, `security-scan.sh` aprovecha herramientas del sistema presentes en `$PATH` (`gitleaks`, `semgrep`, `osv-scanner`) con fallback limpio a reglas nativas si no están instaladas.

---

## 3. Familias de Patrones y Severidades

| Familia | Patrón detectado | Severidad |
|---|---|---|
| A. Sinks XSS y DOM | `dangerouslySetInnerHTML`, `innerHTML =`, `document.write(`, `eval(`, `new Function(` | HIGH / CRITICAL |
| B. Variables Públicas | `NEXT_PUBLIC_*KEY*`, `VITE_*SECRET*`, `REACT_APP_*TOKEN*` con credenciales | CRITICAL |
| C. CSP Permisivo | Cabeceras con `'unsafe-eval'` o `'unsafe-inline'` sin hash o nonce | MED |
| D. Server Actions | Archivos con `'use server'` exportando funciones async sin comprobación de sesión | HIGH |
| E. Autorización / JWT | `alg: none`, `verify: false`, endpoints con ID ajena sin middleware de propiedad | CRITICAL / HIGH |

---

## 4. Salida (Digest Estándar)

```markdown
## Security Audit — <satélite> (<fecha>)
| Sev | Regla | Ubicación | Evidencia |
|---|---|---|---|
| CRITICAL | EXPOSED_PUBLIC_SECRET | .env.production:4 | NEXT_PUBLIC_PRIVATE_KEY=... |
| HIGH | XSS_DANGEROUS_HTML | src/components/Post.tsx:42 | dangerouslySetInnerHTML={{...}} |

Resumen: CRITICAL=1 HIGH=1 MED=0 LOW=0 | Método: security-scan.sh ($0 tokens) | Red: no ejecutada
```

---

## 5. Límites (declarar siempre)

- Solo análisis estático: no detecta flujos dinámicos en runtime, condiciones de carrera ni lógica de negocio fuera de patrones.
- No sustituye auditorías dinámicas de penetración ni escaneos DAST.
- Sin llamadas de red externas no autorizadas y sin ejecución de exploits durante el escaneo.
