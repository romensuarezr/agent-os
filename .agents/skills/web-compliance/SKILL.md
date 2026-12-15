---
name: web-compliance
description: Protocolo de cumplimiento normativo web (cookies AEPD/RGPD con vanilla-cookieconsent v3, páginas legales obligatorias LSSI/RGPD y endurecimiento de cabeceras HTTP de seguridad).
---

# Skill: Web Compliance & Security Headers

Guía integral y estandarizada para garantizar que cualquier satélite web del ecosistema Agent OS cumpla con la legislación europea y española en materia de privacidad (RGPD, ePrivacy, LSSI-CE, directrices AEPD de cookies) y cuente con defensas perimetrales mediante cabeceras HTTP seguras en producción.

---

## 1. Cuándo Activar este Skill

- **Desarrollo o auditoría previa al despliegue** de cualquier aplicación web satélite (Next.js, Remix, Astro, etc.).
- **Detección de ausencia de CMP**: Cuando una web satélite utiliza cookies técnicas, analíticas o de terceros (ej. Google Analytics, Calendly, Stripe, píxeles) sin un banner de consentimiento simétrico.
- **Auditoría legal**: Cuando falten las rutas legales mínimas exigidas por la LSSI-CE y el RGPD (`/aviso-legal`, `/politica-privacidad`, `/politica-cookies`).
- **Endurecimiento HTTP**: Cuando el satélite no tenga configuradas cabeceras como CSP, HSTS, X-Frame-Options o nosniff en su servidor o framework.

---

## 2. Bloque 1: Cookies & Consentimiento (AEPD / RGPD) con `vanilla-cookieconsent` v3

### 2.1 Por qué `vanilla-cookieconsent` v3
- **Cero dependencias**: No requiere librerías pesadas externas ni suscripciones SaaS mensuales.
- **Ligero**: ~5 KB gzipped, con excelente rendimiento Core Web Vitals.
- **Cumplimiento estricto AEPD**: Permite simetría total en botones («Aceptar todo» y «Rechazar todo» con idéntico contraste visual, tamaño y nivel de jerarquía).
- **Control granular**: Bloqueo y categorización (necesarias, analíticas, publicidad) con `autoClear` para purgar cookies en caso de revocación.
- **Compatible con Next.js App Router**: Se integra limpiamente como Client Component (`'use client'`).

### 2.2 Instalación en el Satélite
```bash
npm install vanilla-cookieconsent
```

### 2.3 Implementación con la Plantilla
Copiar la plantilla desde el catálogo de Agent OS:
```bash
# Desde la raíz del satélite:
cp .agents/skills/web-compliance/templates/CookieBanner.tsx.template components/legal/CookieBanner.tsx
```

E inyectar `<CookieBanner />` en el `layout.tsx` raíz del satélite:
```tsx
import { CookieBanner } from '@/components/legal/CookieBanner';

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="es">
      <body>
        {children}
        <CookieBanner />
      </body>
    </html>
  );
}
```

### 2.4 Reglas Críticas AEPD
1. **Simetría obligatoria**: El botón de "Rechazar todo" debe estar al mismo nivel que "Aceptar todo". Está prohibido forzar al usuario a entrar en configuración para rechazar.
2. **Cero pre-marcados**: Las casillas no técnicas deben estar desmarcadas por defecto.
3. **Revocabilidad**: Debe existir un enlace en el footer o en `/politica-cookies` que permita reabrir el panel de configuración en cualquier momento usando el atributo `data-cc="show-preferencesModal"`.

---

## 3. Bloque 2: Páginas Legales Obligatorias en España / UE

Toda web con actividad económica, profesional, captación de leads o formularios debe contar con tres páginas accesibles desde el footer:

| Ruta | Normativa | Propósito |
|---|---|---|
| `/aviso-legal` | LSSI-CE art. 10 | Identificación del responsable (nombre/razón social, NIF/CIF, domicilio, email de contacto, registro mercantil o titulación colegiada). |
| `/politica-privacidad` | RGPD art. 13 | Responsable del tratamiento, finalidad, base legal, plazos de conservación, cesiones a terceros y ejercicio de derechos ARCO/RGPD. |
| `/politica-cookies` | Directiva ePrivacy / LSSI art. 22.2 | Inventario de cookies utilizadas, fines, caducidad, y botón de reapertura del modal de configuración. |

### 3.1 Scaffolding desde Plantillas
```bash
# En satélites Next.js App Router:
mkdir -p app/aviso-legal app/politica-privacidad app/politica-cookies

cp .agents/skills/web-compliance/templates/aviso-legal.tsx.template app/aviso-legal/page.tsx
cp .agents/skills/web-compliance/templates/politica-privacidad.tsx.template app/politica-privacidad/page.tsx
cp .agents/skills/web-compliance/templates/politica-cookies.tsx.template app/politica-cookies/page.tsx
```

Reemplazar los marcadores entre corchetes (`[NOMBRE_DEL_RESPONSABLE]`, `[NIF_O_CIF]`, `[EMAIL_CONTACTO]`, etc.) con la información del proyecto o cliente.

---

## 4. Bloque 3: Cabeceras de Seguridad HTTP (Hardening)

Las cabeceras HTTP defensivas protegen a los usuarios contra ataques comunes como Clickjacking, Cross-Site Scripting (XSS) y sniffing MIME.

### 4.1 Inyección en `next.config.js` / `next.config.ts`
Copiar el fragmento desde:
`.agents/skills/web-compliance/templates/security-headers.snippet.ts`

Ejemplo de configuración recomendada:
```ts
const securityHeaders = [
  { key: 'X-DNS-Prefetch-Control', value: 'on' },
  { key: 'Strict-Transport-Security', value: 'max-age=63072000; includeSubDomains; preload' },
  { key: 'X-Frame-Options', value: 'SAMEORIGIN' },
  { key: 'X-Content-Type-Options', value: 'nosniff' },
  { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
  { key: 'Permissions-Policy', value: 'camera=(), microphone=(), geolocation=(), browsing-topics=()' },
  {
    key: 'Content-Security-Policy',
    value: "default-src 'self'; script-src 'self' 'unsafe-eval' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; font-src 'self' data:; connect-src 'self' https:; frame-src 'self' https:;"
  }
];

const nextConfig = {
  async headers() {
    return [
      {
        source: '/:path*',
        headers: securityHeaders,
      },
    ];
  },
};
```

---

## 5. Verificación Determinista con `audit-web-compliance.sh` y `ui-dynamic-audit.sh`

Para verificar el cumplimiento técnico del satélite sin consumo de tokens, ejecutar:

```bash
# Diagnóstico estático de un proyecto satélite:
bash scripts/agent/audit-web-compliance.sh --path /ruta/al/satelite --json
```

El script inspecciona:
1. Presencia de `vanilla-cookieconsent` o solución de CMP activa.
2. Rutas legales `/aviso-legal`, `/politica-privacidad` y `/politica-cookies`.
3. Cabeceras HTTP de seguridad configuradas en el config del framework **o en `middleware.*`** (fuente habitual de la CSP con nonce).
4. Presencia de `robots.txt` y `sitemap.xml`.
5. Solo con `--geo` (opt-in): `llms.txt`, crawlers de IA permitidos en `robots.*` y JSON-LD (`application/ld+json`). Sin `--geo` el comportamiento es idéntico al histórico, para no romper satélites no-web.

### 5.1 Auditoría Dinámica de Accesibilidad Web (WCAG A/AA con axe-core)

Para verificar dinámicamente la conformidad con WCAG y descartar barreras de accesibilidad en la UI en ejecución:

```bash
# Auditoría dinámica headless con Playwright y @axe-core/playwright:
bash scripts/agent/ui-dynamic-audit.sh --url http://localhost:3000 --strict
```

---

## 6. Bloque 4: Seguridad Proactiva Continua (Shift-Left)

Además del cumplimiento normativo inicial, mantener la seguridad de forma proactiva exige:

1. **CSP estricta con *nonce* por petición (`middleware.ts`)**: evitar `'unsafe-eval'` y `'unsafe-inline'` en `script-src`, generando un *nonce* único con `crypto.randomUUID()` y propagando `x-nonce` hacia el layout raíz.
2. **Verificación humana real (Cloudflare Turnstile)**: validar siempre los tokens en servidor contra `https://challenges.cloudflare.com/turnstile/v0/siteverify` con timeout acotado y fallo cerrado (*fail-closed*). En producción (`NODE_ENV === "production"`), la ausencia de la clave secreta debe rechazar la verificación (`ERR_TURNSTILE_SECRET_MISSING`). En el frontend, el widget se monta con render explícito: sitekey pública en la variable pública del framework, `action` coherente con la superficie protegida, token de un solo uso y `reset()` tras un intento fallido; el envío se bloquea sin token válido cuando hay sitekey configurada. La CSP debe permitir `https://challenges.cloudflare.com` en `script-src` y `frame-src`.
3. **Protección contra IDOR y abuso de correo**: usar identificadores criptográficos (`crypto.randomUUID()`), redactar PII en endpoints públicos de consulta y verificar titularidad antes de reenviar informes por correo.
4. **Sanitización de HTML externo**: cualquier HTML proveniente de CMS (Ghost, WordPress, Markdown) debe pasar por `isomorphic-dompurify` antes de `dangerouslySetInnerHTML`.
5. **Compuertas automáticas en CI y local**:
   - `npm audit --omit=dev --audit-level=high` y `gitleaks` en el workflow de CI.
   - `bash scripts/agent/security-scan.sh --strict` y `bash scripts/agent/audit-web-compliance.sh --strict` (y `--geo` cuando el satélite lo adopte) en CI y en el script local de verificación.
   - Dependabot semanal para `npm` y `github-actions`.

---

## 7. Bloque 5: Visibilidad en IA / GEO (Generative Engine Optimization)

Los motores de respuesta (Perplexity, ChatGPT, Claude, Google AI Overviews) citan webs que exponen oferta clara, respuestas directas y datos estructurados. Este bloque recoge los checks GEO que la auditoría determinista verifica con `--geo`.

### 7.1 `llms.txt` presente y coherente
- Existe `public/llms.txt` (o `llms.txt` en la raíz pública) con la oferta, los precios orientativos y las páginas clave.
- `llms.txt` es estático y no puede importar la fuente: si el proyecto centraliza precios en un único fichero de datos, los literales de `llms.txt` deben coincidir con esa fuente y se actualizan a mano al cambiar un precio.

### 7.2 FAQ con masa crítica y `FAQPage` en JSON-LD
- La FAQ tiene **≥ 10 preguntas** (fichero de datos centralizado o equivalente) y el grafo JSON-LD incluye una entidad `FAQPage` con una `mainEntity` por pregunta.
- Las respuestas citan cifras reales (precios, plazos) en lugar de vaguedades: es lo que los motores de respuesta pueden citar.

### 7.3 `robots` permite los crawlers de IA
- `app/robots.ts` (o `robots.txt`) permite explícitamente con `allow: '/'` a los crawlers de IA — como mínimo `GPTBot`, `ChatGPT-User`, `ClaudeBot`, `anthropic-ai`, `PerplexityBot`, `Google-Extended`, `Applebot-Extended` y `CCBot` — sin un `disallow` general que los bloquee. Solo se excluyen rutas no indexables (`/api/`).

### 7.4 JSON-LD citable
- El grafo JSON-LD (`components/seo/json-ld.tsx` o equivalente) incluye los bloques que el proyecto decida publicar (organización, oferta con `priceSpecification` si hay precios, `FAQPage`). El auditor con `--geo` verifica la presencia de `application/ld+json`; la validez del grafo (parseo y esquema) la cubren los tests del satélite.

### 7.5 Verificación
```bash
bash scripts/agent/audit-web-compliance.sh --geo --strict
```
Con `--geo --strict`, cada check GEO ausente es una advertencia y, por tanto, un fallo de la auditoría (código de salida 1). Sin `--geo` no se evalúan estos checks.
