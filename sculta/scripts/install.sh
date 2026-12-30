#!/bin/sh
# Instala los binarios nativos `sculta` (CLI) y `sculta-mcp` (servidor MCP) desde
# GitHub Releases, verificando el SHA-256 publicado junto a cada release.
# Linux (x86_64, aarch64; musl estático) y macOS (Apple Silicon, Intel).
#
# Adaptado de scripts/install.sh de https://github.com/wrong-nebula/sculta (MIT,
# ver ../LICENSE-sculta.txt). Único cambio funcional: la versión por defecto está
# fijada a la que esta skill verificó, en lugar de `latest`.
#
# Variables: SCULTA_VERSION=v0.6.0 | latest   (default: v0.6.0)
#            SCULTA_INSTALL_DIR               (default: ~/.local/bin)
# Windows: usa scripts/install.ps1 del repo oficial. Con Node 18+: `npx -y sculta-3d`.
set -eu

REPO="wrong-nebula/sculta"
VERSION="${SCULTA_VERSION:-v0.6.0}"
DIR="${SCULTA_INSTALL_DIR:-$HOME/.local/bin}"

os=$(uname -s)
arch=$(uname -m)
case "$arch" in
  x86_64|amd64) arch=x86_64 ;;
  arm64|aarch64) arch=aarch64 ;;
  *) echo "sculta: CPU '$arch' no soportada; usa 'npx -y sculta-3d'" >&2; exit 1 ;;
esac
case "$os" in
  Linux) asset="sculta-linux-$arch-musl.tar.gz" ;;
  Darwin) asset="sculta-macos-$arch.tar.gz" ;;
  *) echo "sculta: SO '$os' no soportado; en Windows usa install.ps1 o 'npx -y sculta-3d'" >&2; exit 1 ;;
esac

if [ "$VERSION" = latest ]; then
  url="https://github.com/$REPO/releases/latest/download/$asset"
else
  url="https://github.com/$REPO/releases/download/$VERSION/$asset"
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
echo "sculta: descargando $url"
download() {
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$1" -o "$2"
  else
    wget -qO "$2" "$1"
  fi
}
download "$url" "$tmp/$asset"
download "${url%.tar.gz}.sha256" "$tmp/checksums"
expected=$(awk -v name="$asset" '$2 == name { print $1 }' "$tmp/checksums")
if command -v sha256sum >/dev/null 2>&1; then
  digest=$(sha256sum "$tmp/$asset")
else
  digest=$(shasum -a 256 "$tmp/$asset")
fi
if [ -z "$expected" ] || [ "$expected" != "${digest%% *}" ]; then
  echo "sculta: falló la verificación SHA-256 de $asset" >&2
  exit 1
fi
tar -xzf "$tmp/$asset" -C "$tmp" sculta sculta-mcp
mkdir -p "$DIR"
for bin in sculta sculta-mcp; do
  install -m 0755 "$tmp/$bin" "$DIR/$bin"
  echo "sculta: instalado $DIR/$bin"
done

"$DIR/sculta" --version
case ":$PATH:" in
  *":$DIR:"*) ;;
  *) echo "sculta: agrega $DIR a tu PATH, p. ej.  export PATH=\"$DIR:\$PATH\"" ;;
esac
