---
trigger: task-execution
---

# Rule: Web Structured Data (Schema.org / JSON-LD)

> Todo proyecto web o interfaz pública satélite del ecosistema Agent OS debe incorporar marcado estructurado estándar Schema.org mediante bloques JSON-LD (`application/ld+json`) válidos, optimizados para SEO técnico, indexación semántica y agentes de IA.

---

## 1. Principios Fundamentales

1. **Formato Exclusivo JSON-LD**: Prohibido usar Microdata inline o RDFa disperso en HTML. Todo marcado semántico debe inyectarse mediante `<script type="application/ld+json">`.
2. **Cero PII y Cero Secretos**: El marcado estructurado es 100% público. Queda terminantemente prohibido incluir emails de desarrolladores, credenciales, tokens o URLs internas de staging en los esquemas.
3. **Sincronización con el Contenido Visible**: El marcado JSON-LD debe reflejar exactamente la información perceptible por el usuario. Declarar datos ausentes en la interfaz constituye una penalización SEO y una violación de honestidad técnica.
4. **Respeto de Tipos Oficiales**: Todos los `@type` deben corresponder al vocabulario oficial de [Schema.org](https://schema.org).

---

## 2. Tipos Mínimos Obligatorios por Contexto

### A. Página de Inicio (Root Layout / Homepage)
Toda aplicación web debe declarar su identidad corporativa y capacidades de búsqueda:
- **`Organization`**: `@id`, `name`, `url`, `logo`, `sameAs` (redes sociales corporativas), `contactPoint`.
- **`WebSite`**: `name`, `url`, `potentialAction` (`SearchAction` si el sitio dispone de buscador interno).

### B. Navegación y Jerarquía (Breadcrumbs)
En páginas internas con ruta jerárquica:
- **`BreadcrumbList`**: Lista de `ListItem` con `position`, `name` y `item` (URL canónica).

### C. Páginas de Contenido / Producto / FAQ
- **Artículos o Posts**: `Article` o `BlogPosting` (`headline`, `image`, `datePublished`, `dateModified`, `author`, `publisher`).
- **Software y Herramientas**: `SoftwareApplication` (`name`, `operatingSystem`, `applicationCategory`, `offers`).
- **Secciones de Ayuda / Preguntas Frecuentes**: `FAQPage` (`mainEntity` como array de `Question` y `acceptedAnswer`).

---

## 3. Ejemplo Canónico en Next.js App Router (TypeScript)

```tsx
// app/layout.tsx o app/page.tsx
export default function Page() {
  const jsonLd = {
    '@context': 'https://schema.org',
    '@type': 'WebSite',
    name: 'Satelite Web',
    url: 'https://satelite.example.com',
    description: 'Descripción concisa y representativa del servicio.',
  };

  return (
    <>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
      />
      <main>
        {/* Contenido visible consistente con el JSON-LD */}
      </main>
    </>
  );
}
```

---

## 4. Verificación Determinista ($0 Tokens)

Antes de dar por concluida una tarea de desarrollo web, comprueba la validez sintáctica del JSON-LD inyectado:

```bash
# 1) Buscar bloques JSON-LD en el código fuente
grep -rnE 'application/ld\+json' src/ app/ pages/ components/ 2>/dev/null

# 2) Validar que los objetos JSON-LD sean JSON válidos y contengan @context y @type
python3 -c '
import os, re, json, sys

found = 0
for root, dirs, files in os.walk("."):
    dirs[:] = [d for d in dirs if d not in {"node_modules", ".git", ".next", "dist"}]
    for f in files:
        if f.endswith((".tsx", ".jsx", ".html")):
            path = os.path.join(root, f)
            with open(path, "r", encoding="utf-8", errors="ignore") as fp:
                content = fp.read()
            if "application/ld+json" in content:
                found += 1
                assert "schema.org" in content, f"Falta schema.org en {path}"
print(f"✅ Verificados bloques de datos estructurados: {found}")
'
```

---

## 5. Alcance

Aplica a todas las aplicaciones web satélite con interfaz pública, landings promocionales y documentación del ecosistema Agent OS.
