# Sourced by the other scripts: locates the repo, the tools and the user's config.
HERE="$(cd "$(dirname "$0")/.." && pwd)"
VENV="$HERE/.venv"
ESPTOOL="$VENV/bin/esptool"
PIO="$VENV/bin/pio"
MESHCORE_TAG="companion-v1.19.0"
MESHCORE_REPO="https://github.com/meshcore-dev/MeshCore.git"
PATCH="$HERE/patches/l2pro-on-meshcore-v1.19.0.patch"
SRC="$HERE/build/MeshCore"
PIO_ENV="l2pro"

need_tools() {
  [ -x "$ESPTOOL" ] && [ -x "$PIO" ] || { echo "run scripts/setup.sh first" >&2; exit 1; }
}
load_config() {
  [ -f "$HERE/config.env" ] || { echo "no config.env: cp config.example.env config.env and edit it" >&2; exit 1; }
  # shellcheck disable=SC1091
  . "$HERE/config.env"
  PORT="${PORT_OVERRIDE:-${PORT:-/dev/cu.usbmodem2101}}"
}
