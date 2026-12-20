#!/bin/sh
# One-time: create a Python venv with esptool, PlatformIO and the map tooling.
set -eu
. "$(dirname "$0")/common.sh"
python3 -m venv "$VENV"
"$VENV/bin/pip" -q install --upgrade pip
"$VENV/bin/pip" -q install esptool platformio pillow meshcore-cli
"$ESPTOOL" version | tail -1
"$PIO" --version
[ -f "$HERE/config.env" ] || { cp "$HERE/config.example.env" "$HERE/config.env"; echo "created config.env: edit it before building"; }
