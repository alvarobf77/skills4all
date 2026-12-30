#!/bin/sh
# Prueba de punta a punta: construye una brida de 5 agujeros en mm, exporta GLB + STEP,
# renderiza el preview PNG, dibuja el plano SVG y sondea el servidor MCP.
#
#   sh scripts/smoke_test.sh [directorio_de_salida]
#
# Usa el binario nativo si existe; si no, cae a `npx -y sculta-3d` (WASM).
set -eu

OUT="${1:-${TMPDIR:-/tmp}/sculta-smoke-test}"
mkdir -p "$OUT"

if command -v sculta >/dev/null 2>&1; then
  SCULTA="sculta"; MCP="sculta-mcp"
elif [ -x "$HOME/.local/bin/sculta" ]; then
  SCULTA="$HOME/.local/bin/sculta"; MCP="$HOME/.local/bin/sculta-mcp"
else
  SCULTA="npx -y sculta-3d"; MCP="npx -y -p sculta-3d sculta-mcp"
fi
echo "smoke: usando '$SCULTA' ($($SCULTA --version))"

report=$($SCULTA eval --strict \
  --out "$OUT/flange.glb,$OUT/flange.step" \
  --render "$OUT/flange.png" \
  --draw "$OUT/flange.svg" <<'SCULTA_EOF'
units("mm")
flange = box(40, 20, 4)
  | mat("steel", color=(0.55, 0.68, 0.85), metallic=0.9, roughness=0.25)
  | cut(cyl(5, 10))
  | cut(cyl(2.5, 10), at=[(-14,-5,0), (-14,5,0), (14,-5,0), (14,5,0)])
section(flange, 0.0)
features(flange)
SCULTA_EOF
)
echo "$report"

fail=0
for needle in "unit=mm" "WT=ok" "NM=0" "B=0" "g=5" "loops=6" "planes(6):" "cylinders(5):"; do
  case "$report" in
    *"$needle"*) ;;
    *) echo "smoke: FALTA '$needle' en el reporte" >&2; fail=1 ;;
  esac
done
for f in flange.glb flange.step flange.png flange.svg; do
  [ -s "$OUT/$f" ] || { echo "smoke: no se generó $OUT/$f" >&2; fail=1; }
done

tools=$(printf '%s\n%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}' \
  | $MCP --root "$OUT" | tail -n 1)
for t in '"name":"eval"' '"name":"inspect"' '"name":"tx"' '"name":"export"'; do
  case "$tools" in
    *"$t"*) ;;
    *) echo "smoke: el servidor MCP no lista $t" >&2; fail=1 ;;
  esac
done

if [ "$fail" -ne 0 ]; then
  echo "smoke: FALLÓ" >&2
  exit 1
fi
echo "smoke: OK — CLI y MCP funcionando. Archivos en $OUT"
