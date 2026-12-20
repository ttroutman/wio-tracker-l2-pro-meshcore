#!/bin/sh
# Dump the full 16 MB flash before changing anything, so the factory firmware
# can be restored with `scripts/flash.sh restore <file>`.
# The dump contains the device's keys: keep it private (backup/ is git-ignored).
set -eu
. "$(dirname "$0")/common.sh"; need_tools; load_config
mkdir -p "$HERE/backup"
OUT="$HERE/backup/factory-$(date +%Y%m%d-%H%M%S)-16MB.bin"
# Under the factory Meshtastic firmware the default auto-reset did not reach the
# bootloader on the unit this was developed on; usb-reset did.
"$ESPTOOL" --chip esp32s3 --port "$PORT" --before usb-reset --after no-reset read-flash 0 0x1000000 "$OUT" \
  || "$ESPTOOL" --chip esp32s3 --port "$PORT" --after no-reset read-flash 0 0x1000000 "$OUT"
shasum -a 256 "$OUT" | tee "$OUT.sha256"
echo "device is left in the bootloader, ready for: scripts/flash.sh full"
