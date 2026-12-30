---
name: sculta
description: Crea, modifica, inspecciona, convierte, renderiza y exporta modelos 3D sólidos y estancos (watertight) en milisegundos con Sculta, un motor de modelado 3D headless para agentes (sin Blender ni GPU). Úsala siempre que el usuario pida una pieza o modelo 3D, CAD paramétrico, piezas mecánicas, engranes, bridas, soportes, carcasas, roscas, tornillos, algo para imprimir en 3D, un archivo .glb/.step/.3mf/.stl/.obj, convertir entre formatos 3D, un preview PNG de una pieza o un plano SVG acotado. También si pide medir o revisar una malla existente (paredes delgadas, huecos, volumen, dimensiones).
---

# Sculta — Modelado 3D headless

> 📦 ¿Solo quieres instalarla o ver ejemplos de uso? Ve directo a [`README.md`](./README.md).

Sculta evalúa scripts cortos en el lenguaje `Sculta-Pipe` y devuelve geometría sólida
verificada (sin huecos ni aristas rotas), un reporte en texto (tamaño, volumen, defectos),
un preview PNG y archivos CAD. Analogía: es un **compilador de geometría** — el script es
el código fuente, `eval --strict` es compilar con `-Werror`, el reporte `WT=ok NM=0 B=0` es
la suite de tests en verde, y el `.glb`/`.step` es el binario.

**Convenciones de esta skill:** binario nativo (`sculta` + `sculta-mcp`), unidad por
defecto **milímetros**, eje **Z hacia arriba**.

## 1. Preparar el comando (una vez por sesión)

Resuelve qué comando usar, en este orden, y úsalo en todo lo que sigue como `sculta`:

1. **Ya instalado:** `command -v sculta || ls ~/.local/bin/sculta` → úsalo.
2. **Instalar el binario nativo** (verifica SHA-256, instala en `~/.local/bin`, no toca
   perfiles de shell):
   ```bash
   sh scripts/install.sh && export PATH="$HOME/.local/bin:$PATH"
   ```
3. **Fallback si no hay acceso a GitHub Releases o el SO no está soportado:** con Node 18+
   usa `npx -y sculta-3d` en lugar de `sculta` (WASM; no incluye `convert`, ni `inspect`
   de archivos, ni `load()` de archivos locales). Avísale al usuario que estás en modo WASM.

Si algo falla, corre `sh scripts/smoke_test.sh` y muestra la salida exacta. Nunca uses
`--no-strict` ni esquives una verificación fallida para "hacer que pase".

## 2. Interfaz

- **MCP (preferida si el cliente ya tiene el servidor `sculta` conectado):** herramientas
  `eval`, `inspect`, `tx`, `export`. `tools/list` ya trae la referencia compacta del
  lenguaje. Temas avanzados bajo demanda:
  `inspect({ topic: "patterns"|"deform"|"curves"|"uv"|"remesh"|"scene"|"stdlib"|"limits" })`.
- **CLI (siempre disponible tras el paso 1):**
  ```bash
  sculta spec                      # el lenguaje completo en una página (~2 KB): léelo primero
  sculta spec --topic patterns     # temas avanzados, mismos nombres que arriba
  sculta eval --strict --critique --scene --out pieza.glb,pieza.step --render pieza.png pieza.sculta
  sculta draw --out pieza.svg pieza.sculta            # plano acotado de 3 vistas
  sculta lint --json pieza.sculta                     # paredes delgadas, huecos, traslapes
  sculta inspect --unit mm archivo.stl                # medir una malla existente
  sculta convert entrada.glb --to-unit mm -o salida.step,salida.3mf
  ```

No hace falta conectar el MCP para trabajar: el CLI cubre todo. El MCP solo ahorra tokens y
mantiene la escena entre llamadas.

## 3. Flujo de trabajo

1. **Aclara lo mínimo indispensable** si falta: para qué es la pieza (impresión 3D, CAD,
   web/juego) y las dimensiones críticas. Si el usuario no da medidas, propón unas
   razonables en mm y sigue — no bloquees por detalles.
2. **Elige el modo:**
   - **Modo A — pieza con medidas exactas** (dimensiones o tolerancias dadas): escribe el
     script paramétrico completo en **1–2 llamadas `eval`**, con escalares con nombre
     (`w = 40`), macros `def f(a=1) = expr` y comprensiones
     `[expr for i in range(n) if cond]`. Verifica invariantes y haz un solo preview.
   - **Modo B — objeto abierto o de varias piezas** (herramienta, cámara, vehículo, prop,
     sin medidas): **no te quedes en un bloque de primitivas solo porque salió `WT=ok`.**
     1. Carga `sculta spec --topic patterns`.
     2. Descompón en sub-partes funcionales reales, cada una con su `mat(...)` (`color`,
        `metallic`, `roughness`, `transmission`), jerarquía `group("sub/parte")`, perfiles
        `fillet2d([(x,z,r),...])` + `extrude2d(..., plane="xz"|"yz")`,
        `revolve`/`loft`/`sweep`, e `inst(...)` para tornillos o marcas repetidas.
     3. Haz **2–3 pasadas de refinamiento visual**: renderiza con
        `--strict --critique --profile visual --scene --view quad --size 1024`, **mira el
        PNG**, y aplica parches puntuales (no reescribas todo el script) para corregir
        proporciones, biseles, contactos y agregar detalle secundario.
3. **Verifica el reporte** de cada `eval` antes de entregar:
   - `WT=ok NM=0 B=0` → sólido estanco, sin aristas no-manifold ni bordes abiertos.
   - `size=[...]` y `vol=` coinciden con lo pedido (en mm / mm³).
   - Si `--critique` no imprime líneas `lint[...]`, el lint ya está limpio: no corras
     `sculta lint` aparte.
4. **Mira el preview PNG** antes de entregarlo: una pieza puede ser válida y aun así no
   ser lo que pidió el usuario.
5. **Exporta según el destino** (ver tabla) y entrega: script `.sculta`, preview `.png` y
   el/los archivos del formato pedido. Resume en 2–3 líneas dimensiones finales, volumen y
   cualquier supuesto que hayas tomado.

| Destino | Formato | Nota |
|---|---|---|
| Impresión 3D | `.3mf` (preferido) o `.stl` | `--profile print` en el lint revisa paredes mínimas |
| CAD mecánico (Fusion, SolidWorks, FreeCAD) | `.step` | B-Rep analítico, sale en mm |
| Web, AR, motores de juego | `.glb` | glTF **siempre va en metros**; es normal |
| Plano acotado | `.svg` | `sculta draw`; `--callouts` añade Ø de barrenos |
| Corte láser / 2D | `.dxf` | — |

## 4. Reglas del lenguaje

1. **Unidades y ejes:** el motor arranca en metros. **Empieza todo script con
   `units("mm")`** (o pasa `--unit mm`), salvo que el usuario pida otra unidad. Z arriba.
   Las primitivas se centran en `(0,0,0)` salvo que pases `at=(x,y,z)` o `z0=Z`.
2. **Exporta desde el script, no desde el `.glb`:** `eval --out pieza.step` conserva los
   mm. Si conviertes un `.glb` (metros) a STEP/3MF/STL, agrega `--to-unit mm`.
3. **Nombres:** prefija los auxiliares con `_` (`_corte = ...`) para que no se exporten;
   borra partes obsoletas con `del("nombre")`. Las aristas se eligen por nombre
   (`top_rim`, `vertical`), no por índice.
4. **Varias piezas:** pasa siempre `--scene` (CLI) o `scene: true` (MCP) para
   exportar/renderizar todas las partes con sus materiales. Sin `--scene` solo sale la
   última parte modificada. Nunca fusiones piezas separadas con booleanas solo para verlas.
5. **`--strict` siempre:** revierte solo los pasos que fallan o dejan geometría rota y
   dice por qué. Lee el error y corrige el script; no lo desactives.
6. **Sintaxis y trampas:** `#` inicia comentario (`//` es división entera; `/* */` no
   existe). Una lista de mallas vale como su unión booleana donde se espere una malla
   (`union([a, b])`, `placa | cut(_agujeros)`). Haz los cortadores pasantes **más altos**
   que la pieza, traslapa un poco las uniones `add()` (≈0.2 mm) y aplica `bevel()`
   **antes** de `shell()`.
7. **MCP:** pasa `inline: false` en `eval`/`export` cuando escribas un `.png` a disco y no
   necesites la imagen adjunta en el chat. Modos de diagnóstico:
   `mode: "shaded"|"section"|"wire"|"scale"`.

## 5. Límites (conócelos de entrada)

- **Sentencias por `eval`:** 4,096
- **Caras por parte:** 200,000 (`subsurf` ≤ 4 niveles, `icosphere` subdiv 0..5)
- **Listas / `range()` / `at=[...]` / lotes booleanos:** 512 ítems por llamada, 8,192
  pasos de comprensión por `eval`
- **Patrones:** `array()` / `radial()` máx. 256 copias (64 si son uniones CSG que se
  traslapan) — para repeticiones grandes usa `inst(proto, at=[...])`
- **Macros y anidamiento:** 16 niveles de llamada, 2,048 llamadas por `eval`, ~63
  paréntesis/corchetes anidados

Detalle completo: `sculta spec --topic limits`.

## 6. Recetas verificadas (mm)

Todas pasan `eval --strict` con `WT=ok NM=0 B=0` en Sculta 0.6.0. La cámara además emite 3
avisos `lint[WARN|PART_INTERSECTION]` con `--critique` (el barril del lente se incrusta en
el cuerpo): es un modelo visual, no mecánico.

### Brida de montaje de 5 agujeros
```sculta
units("mm")
flange = box(40, 20, 4)
  | mat("brushed_steel", color=(0.55, 0.68, 0.85), metallic=0.9, roughness=0.25)
  | cut(cyl(5, 10))
  | cut(cyl(2.5, 10), at=[(-14,-5,0), (-14,5,0), (14,-5,0), (14,5,0)])
section(flange, 0.0)
features(flange)
```

### Par de engranes rectos (ensamble paramétrico en una llamada)
```sculta
units("mm")
m = 2.0
z1 = 12
z2 = 24
h = 8.0
cd = m * (z1 + z2) / 2

def ring(n, r, z=0) = [(r * cos(2 * pi * i / n), r * sin(2 * pi * i / n), z) for i in range(n)]

_hole = cyl(2.5, h + 4)
pinion = gear(z1, module=m, h=h, bore=3, z0=0)
  | mat("steel", color=(0.62, 0.68, 0.76), metallic=0.9, roughness=0.25)
wheel = gear(z2, module=m, h=h, bore=4, z0=0)
  | cut(_hole, at=ring(6, 13, h / 2))
  | rot(0, 0, 180 / z2)
  | move(cd, 0, 0)
  | mat("brass", color=(0.82, 0.66, 0.28), metallic=0.88, roughness=0.28)
```

### Carcasa hueca con esquinas biseladas
```sculta
units("mm")
enclosure = box(60, 40, 20, z0=0)
  | bevel(vertical, 4, segs=3)
  | shell(2, open_top=true)
  | mat("anodized_teal", color=(0.18, 0.56, 0.60), metallic=0.7, roughness=0.35)
```

### Tornillo hexagonal con rosca helicoidal
```sculta
units("mm")
_head = cyl(7, 4, segs=6, z0=0)
_shank = thread(3.2, 4.2, 1.6, 6) | align_z0(3.8)
bolt = _head | add(_shank)
  | mat("titanium", color=(0.74, 0.78, 0.84), metallic=0.92, roughness=0.22)
```

### Taza de cerámica (vaciado + asa en arco)
```sculta
units("mm")
_body = cyl(40, 90, segs=32, z0=0) | shell(4, open_top=true)
_handle = arc_tube(center=(38, 0, 45), rx=22, rz=25, start=-85, end=85, r=5.5)
mug = _body | add(_handle)
  | mat("terracotta", color=(0.72, 0.36, 0.24), metallic=0.0, roughness=0.72)
```

### Cámara telemétrica multi-parte (`fillet2d` + `plane="xz"` + varios materiales, `--scene`)
```sculta
units("mm")
w = 132.0
d = 34.0
h = 74.0

_body_plan = fillet2d([(-w/2, -d/2, 9), (w/2, -d/2, 9), (w/2, d/2, 9), (-w/2, d/2, 9)], segs=8)
body_wrap = extrude2d(_body_plan, 7.0, h - 14.0)
  | mat("vulcanite", color=(0.11, 0.11, 0.12), metallic=0.05, roughness=0.82)
top_plate = extrude2d(_body_plan, h - 14.0, h)
  | mat("satin_chrome", color=(0.78, 0.80, 0.82), metallic=0.92, roughness=0.22)
base_plate = extrude2d(_body_plan, 0.0, 7.0)
  | mat("satin_chrome", color=(0.78, 0.80, 0.82), metallic=0.92, roughness=0.22)

lens_barrel = revolve([
  (18, 0), (27, 0), (27, 8), (24, 10), (24, 24), (26, 26), (26, 36), (22, 36), (22, 32), (18, 32)
], segs=48)
  | rot(90, 0, 0) | move(4, -d/2 + 1.0, h * 0.48)
  | mat("black_anodized", color=(0.09, 0.09, 0.10), metallic=0.82, roughness=0.34)
lens_glass = sphere(17.5, segs=32, rings=16) | scale(1.0, 0.28, 1.0)
  | move(4, -d/2 - 31.0, h * 0.48)
  | mat("coated_glass", color=(0.35, 0.52, 0.72, 0.42), metallic=0.05, roughness=0.06, transmission=0.85, ior=1.52)

_crank_profile = fillet2d([(0, 0, 0), (16, 0, 1.5), (20, 6, 1.5), (17, 9, 1.5), (12, 4, 1.0), (0, 4, 0)], segs=4)
rewind_crank = extrude2d(_crank_profile, -2.5, 2.5, plane="xz")
  | move(-48, 0, h)
  | mat("satin_chrome", color=(0.78, 0.80, 0.82), metallic=0.92, roughness=0.22)
```
Renderiza y verifica todo junto:
`sculta eval --strict --critique --profile visual --scene --render camera.png --view quad --size 1024 --out camera.glb camera.sculta`

---

Sculta es un proyecto de [wrong-nebula](https://github.com/wrong-nebula/sculta) (MIT). Las
recetas y reglas están adaptadas de su skill oficial; ver [`LICENSE-sculta.txt`](./LICENSE-sculta.txt).
