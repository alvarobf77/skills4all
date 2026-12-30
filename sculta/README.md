# 🧊 Sculta — Modelado 3D para agentes — Skill para Claude

Describe una pieza en unas líneas de texto y obtén un modelo 3D verificado, una imagen de
preview y un archivo CAD. Sin Blender, sin GPU. Tú solo dices "hazme una brida de 40×20 mm
con 5 agujeros en STEP" y la skill se encarga de todo: script paramétrico, verificación
geométrica, render y exportación.

Esta skill empaqueta [**Sculta**](https://github.com/wrong-nebula/sculta) (motor 3D headless
en Rust, licencia MIT, de wrong-nebula) con la configuración que usamos en Infinitix Group:
**binario nativo**, **CLI + servidor MCP** y **milímetros** como unidad por defecto.

- 🧩 **Hecho para modelos de lenguaje**: scripts cortos; las aristas se eligen por nombre
  (`top_rim`, `vertical`), no por número
- ✅ **Los errores no se cuelan**: cada resultado se revisa (huecos, aristas rotas); un paso
  que falla se revierte con un error que explica por qué
- 👁️ **El agente ve su trabajo**: cada corrida reporta tamaño, volumen y defectos en texto,
  y puede renderizar un preview PNG de 4 vistas
- 📦 **Ligero**: binarios nativos de ~7 MB cada uno; modelos en milisegundos
- 🔁 **~20 formatos**: `.glb`, `.step`, `.3mf`, `.stl`, `.obj`, `.dxf`, `.svg` y más

---

## ⚙️ Cómo funciona (por dentro)

```
petición → script Sculta-Pipe (units("mm"), primitivas | operaciones encadenadas)
         → sculta eval --strict → reporte: WT=ok NM=0 B=0, size, vol
         → preview PNG (el agente lo mira y corrige) → export .glb / .step / .3mf / .stl / .svg
```

Analogía para quien viene de software: Sculta es un **compilador de geometría**. El script
es el código fuente, `--strict` equivale a compilar con `-Werror`, el reporte
`WT=ok NM=0 B=0` es la suite de tests en verde, y el `.step`/`.glb` es el binario que
entregas.

- **`WT=ok`** sólido estanco · **`NM=0`** sin aristas no-manifold · **`B=0`** sin bordes
  abiertos. Si alguno falla, la pieza no sirve para imprimir ni para CAD.
- No usa ninguna API de pago ni API key. Solo necesita descargar el binario una vez.
- Costo: $0.

---

## 📥 Instalación

Son dos piezas: **(1) el motor** (binarios `sculta` y `sculta-mcp`) y **(2) la skill**
(las instrucciones para Claude). Opcionalmente, **(3) el servidor MCP**.

### 1. El motor (binario nativo)

macOS (Apple Silicon / Intel) y Linux (x86_64 / aarch64). Instala en `~/.local/bin`, verifica
el SHA-256 de la release y no modifica tu perfil de shell:

```bash
git clone https://github.com/alvarobf77/skills4all.git
sh skills4all/sculta/scripts/install.sh
```

Si `~/.local/bin` no está en tu `PATH`, el script te lo indica. Agrégalo tú (p. ej. en
`~/.zshrc`): `export PATH="$HOME/.local/bin:$PATH"`.

El script instala la versión que esta skill verificó (**v0.6.0**). Para otra:
`SCULTA_VERSION=latest sh skills4all/sculta/scripts/install.sh`.

- **Windows:** usa el instalador oficial
  `irm https://raw.githubusercontent.com/wrong-nebula/sculta/main/scripts/install.ps1 | iex`
- **Sin instalar nada (Node 18+):** `npx -y sculta-3d` funciona como reemplazo de `sculta`
  (versión WASM; no incluye `convert` ni `inspect` de archivos). La skill cae sola a este
  modo si no puede instalar el binario.

Comprueba que todo funciona (CLI + MCP):

```bash
sh skills4all/sculta/scripts/smoke_test.sh
# → smoke: OK — CLI y MCP funcionando.
```

> ⚠️ Descarga Sculta solo desde [GitHub Releases](https://github.com/wrong-nebula/sculta/releases),
> [npm](https://www.npmjs.com/package/sculta-3d) o su repo oficial. Otros sitios no son del
> proyecto.

### 2. La skill

**Claude Code** (terminal, VSCode, JetBrains o la app de escritorio) — en todos tus proyectos:
```bash
cp -r skills4all/sculta ~/.claude/skills/
```

O solo en un proyecto específico (se versiona junto con tu código):
```bash
mkdir -p .claude/skills
cp -r skills4all/sculta .claude/skills/
```

Reinicia Claude Code (o abre una sesión nueva) para que la detecte.

**Claude.ai** (web, escritorio o móvil):

1. Comprime la carpeta `sculta/` en `.zip` (el `.zip` debe contener la carpeta `sculta` en
   su raíz — el nombre debe coincidir con `name: sculta` del frontmatter de `SKILL.md`).
2. Perfil → **Settings → Capabilities → Skills → + Upload skill** (requiere plan
   Pro/Max/Team/Enterprise y *Code execution* activado).
3. Sube el `.zip` y actívala con el toggle.

En Claude.ai el motor se instala dentro del entorno de ejecución de código en cada
conversación (la skill lo hace sola). Si ese entorno no tiene salida a GitHub, usa el modo
`npx`; si tampoco tiene salida a npm, la skill no puede correr ahí.

**Otros IDEs** (Cursor, Windsurf, Antigravity, Codex, etc.): no leen `SKILL.md` de forma
nativa. Conecta el servidor MCP (paso 3) y, si quieres las reglas y recetas, pega el
contenido de [`SKILL.md`](./SKILL.md) en el archivo de reglas del IDE.

### 3. El servidor MCP (opcional, recomendado)

Expone 4 herramientas (`eval`, `inspect`, `tx`, `export`) en menos de 800 tokens y mantiene
la escena entre llamadas. `--root` confina las lecturas y escrituras a esa carpeta.

**Claude Code:**
```bash
claude mcp add sculta -- "$HOME/.local/bin/sculta-mcp" --root /ruta/a/tu/proyecto
```

**Cualquier cliente MCP** (`.mcp.json`, `.cursor/mcp.json`, Claude Desktop, etc.) — usa la
ruta absoluta del binario:
```json
{
  "mcpServers": {
    "sculta": {
      "command": "/Users/tu-usuario/.local/bin/sculta-mcp",
      "args": ["--root", "/ruta/a/tu/proyecto"]
    }
  }
}
```

**Codex** (`~/.codex/config.toml`):
```toml
[mcp_servers.sculta]
command = "/Users/tu-usuario/.local/bin/sculta-mcp"
args = ["--root", "/ruta/a/tu/proyecto"]
```

Reinicia el cliente para que cargue el servidor. Sin MCP la skill funciona igual por CLI.

---

## 🚀 Uso

```
hazme una brida de 40×20×4 mm con un barreno central de 10 mm y 4 de 5 mm, en STEP
```
```
diseña una carcasa de 60×40×20 mm con pared de 2 mm para imprimir en 3D
```
```
necesito un par de engranes módulo 2, 12 y 24 dientes, y un plano acotado
```
```
convierte este .stl a .step y dime si tiene paredes de menos de 1 mm
```

La skill aclara lo mínimo si falta (uso y medidas críticas), escribe el script, verifica la
geometría, te muestra el preview y entrega el script `.sculta` + los archivos pedidos.

### Opciones

- **Unidad**: `mm` por defecto · también `m`, `cm`, `um`, `in`, `ft` (pídelo en el chat)
- **Formato de salida**: `.3mf`/`.stl` (impresión 3D) · `.step` (CAD) · `.glb` (web/juegos,
  siempre en metros) · `.svg` (plano acotado) · `.dxf` (corte 2D)
- **Preview**: vistas `quad` (default), `front`, `top`, `iso`… y modos `shaded`, `section`,
  `wire`, `scale`
- **Revisión**: perfiles de lint `general`, `mechanical`, `print`, `visual`

### Por línea de comandos (sin Claude)

```bash
sculta spec                                      # el lenguaje en una página
sculta eval --out pieza.glb,pieza.step --render pieza.png pieza.sculta
sculta draw --out pieza.svg pieza.sculta         # plano con cotas
sculta lint pieza.sculta                         # paredes delgadas, huecos, traslapes
sculta inspect --unit mm pieza.stl               # medir un archivo existente
sculta convert pieza.glb --to-unit mm -o pieza.step,pieza.3mf
```

---

## 🍬 ¿Por qué es útil?

- **De texto a pieza en segundos**: sin abrir un CAD para piezas paramétricas simples
  (soportes, bridas, carcasas, engranes, tornillería).
- **Verificado, no "a ojo"**: el modelo que recibes ya pasó el chequeo de estanqueidad; no
  descubres el error en el slicer.
- **Reproducible y versionable**: el script `.sculta` es texto — va a git, se revisa en un
  diff y se parametriza.
- **Barato en tokens**: según los benchmarks del proyecto (versión anterior, 12 modelos),
  95.5% de tareas resueltas en ≤3 intentos frente a 79.1% con la API de Python de Blender,
  con 3.5× menos tokens.

---

## 🧰 Requisitos

- Claude Code, o Claude.ai (Pro/Max/Team/Enterprise) con *Code execution*
- macOS o Linux para el binario nativo (Windows: instalador `.ps1` oficial)
- Acceso a `github.com` para descargar el binario — o Node 18+ para el modo `npx`
- `curl` o `wget`, `tar` y `sha256sum`/`shasum` (ya vienen en macOS y Linux)
- Ningún API key ni cuenta de terceros
- Limitaciones del motor: leer `.step` requiere `sculta-cad` (se compila aparte); escribir
  `.fbx` y leer/escribir `.blend` requieren Blender

---

## 📄 Licencia

MIT — úsalo, modifícalo, compártelo.

Sculta es obra de **wrong-nebula y colaboradores** (MIT, ver
[`LICENSE-sculta.txt`](./LICENSE-sculta.txt)). `scripts/install.sh` y las recetas de
`SKILL.md` están adaptados de su repositorio oficial:
<https://github.com/wrong-nebula/sculta>.

Hecho con 🧊 para la comunidad de **Infinitix Group**.
