#!/bin/sh
# Fetch MeshCore at the pinned tag, apply the L2 Pro patch, build with config.env.
# Output: firmware/l2pro-FULL-0x0.bin (clean install) and firmware/l2pro-APP-0x10000.bin (update).
set -eu
. "$(dirname "$0")/common.sh"; need_tools; load_config

if [ ! -d "$SRC/.git" ]; then
  mkdir -p "$HERE/build"
  git clone --quiet --depth 1 --branch "$MESHCORE_TAG" "$MESHCORE_REPO" "$SRC"
  git -C "$SRC" apply --whitespace=nowarn "$PATCH"
  echo "MeshCore $MESHCORE_TAG checked out and patched in build/MeshCore"
fi

"$VENV/bin/python" "$HERE/scripts/gen_local_ini.py" "$HERE/config.env" "$SRC/platformio.local.ini"
( cd "$SRC" && "$PIO" run -e "$PIO_ENV" )

B="$SRC/.pio/build/$PIO_ENV"
BOOT_APP0="$(find "$HOME/.platformio/packages/framework-arduinoespressif32" -name boot_app0.bin | head -1)"
mkdir -p "$HERE/firmware"
"$ESPTOOL" --chip esp32s3 merge-bin -o "$HERE/firmware/l2pro-FULL-0x0.bin" \
  --flash-mode qio --flash-freq 80m --flash-size 16MB \
  0x0 "$B/bootloader.bin" 0x8000 "$B/partitions.bin" 0xe000 "$BOOT_APP0" 0x10000 "$B/firmware.bin" >/dev/null
cp "$B/firmware.bin" "$HERE/firmware/l2pro-APP-0x10000.bin"
( cd "$HERE/firmware" && shasum -a 256 l2pro-*.bin > SHA256SUMS.txt && cat SHA256SUMS.txt )
