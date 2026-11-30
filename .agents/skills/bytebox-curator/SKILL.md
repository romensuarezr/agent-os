---
name: bytebox-curator
description: Cliente y curador soberano de snippets de código, comandos CLI y recetas operativas en la instancia de ByteBox de la flota.
---

# ByteBox Curator

La habilidad `bytebox-curator` permite a los agentes de Agent OS y a los operadores interactuar de forma determinista y a $0 tokens con la instancia de ByteBox desplegada en la flota, facilitando la catalogación, búsqueda y recuperación de snippets de código, comandos CLI complejos y recetas operativas.

---

## 1. Principio Anti-Ruido (HITL)

Para evitar saturar la base de conocimiento con comandos triviales o efímeros, la interacción con ByteBox debe regirse estrictamente por los siguientes criterios:

### Cuándo USAR ByteBox
- **Comandos no triviales de despliegue o infraestructura**: Comandos Docker complejos, pipelines de migración, flags de Coolify/Infisical o utilidades con sintaxis avanzada descubierta durante un sprint.
- **Snippets de código reusable**: Funciones auxiliares probadas, consultas SQL/ORM optimizadas, scripts de migración o plantillas de configuración.
- **Petición explícita del operador**: Cuando el usuario instruye directamente *"guarda este comando en ByteBox"* o *"registra este snippet"*.
- **Cierre de tareas arquitectónicas complejas**: Al finalizar una tarea que introduce un nuevo comando operativo relevante para otros agentes o desarrolladores de la flota.

### Cuándo NO USAR ByteBox
- **Comandos habituales de desarrollo**: `git status`, `git checkout`, `npm install`, `npm run dev`, `pnpm build`.
- **Logs de ejecución o trazas temporales**.
- **Secretos, tokens o credenciales**: **ESTRICTAMENTE PROHIBIDO** registrar passwords, API keys, private keys o credenciales reales. Todo parámetro sensible debe usar placeholders (`<API_KEY>`, `<TOKEN>`).

---

## 2. Cliente CLI: `scripts/agent/bytebox.sh`

El cliente determinista `scripts/agent/bytebox.sh` proporciona subcomandos estándar para interactuar con la API REST de ByteBox:

```bash
# Ayuda y opciones
bash scripts/agent/bytebox.sh --help

# Guardar un comando operativo
bash scripts/agent/bytebox.sh save \
  --title "Poda segura de imágenes Docker" \
  --type command \
  --content "docker image prune -a --filter 'until=72h' -f" \
  --desc "Elimina imágenes Docker huérfanas con más de 72 horas sin afectar volúmenes" \
  --tags "docker,devops,mantenimiento"

# Guardar un snippet desde stdin
cat <<'EOF' | bash scripts/agent/bytebox.sh save --title "Helper redacción bash" --type snippet --tags "bash,security"
sed -E 's/(sk-[A-Za-z0-9]{32,}|ghp_[A-Za-z0-9]{30,})/[REDACTED]/g'
EOF

# Listar tarjetas registradas (humano y JSON)
bash scripts/agent/bytebox.sh list
bash scripts/agent/bytebox.sh list --json

# Buscar tarjetas por texto libre o tags
bash scripts/agent/bytebox.sh search "coolify"
bash scripts/agent/bytebox.sh search "docker" --json

# Recuperar tarjeta por ID
bash scripts/agent/bytebox.sh get <CARD_ID>
```

---

## 3. Tipos de Tarjetas Admitidos

ByteBox clasifica las tarjetas en tres tipos principales:
- `command`: Comandos de terminal de una o varias líneas diseñados para ser copiados y ejecutados.
- `snippet`: Fragmentos de código en cualquier lenguaje de programación (TypeScript, Python, Bash, SQL, etc.).
- `note`: Documentación concisa, cheatsheets rápidos o notas de diseño operativo.

---

## 4. Configuración y Topología

`bytebox.sh` resuelve automáticamente la URL base en el siguiente orden de precedencia:
1. Argumento explícito `--url <URL>`.
2. Variable de entorno `BYTEBOX_URL`.
3. Extracción determinista desde `.agents/config/fleet.yaml` o `.agents/config/fleet.example.yaml` (`nodes.<nodo-orquestacion>.services.bytebox.url`).
4. Fallback local: `http://localhost:1334`.

Si la instancia requiere autenticación Bearer, puede suministrarse mediante:
- Argumento `--token <TOKEN>`.
- Variable de entorno `BYTEBOX_API_KEY`.
