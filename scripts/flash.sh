#!/bin/sh
# usage: scripts/flash.sh full | app | restore <backup.bin>
#   full     erase everything, then write the MeshCore image. New identity; the
#            defaults from config.env take effect.
#   app      update only the application. Keeps identity, contacts and settings
#            (so changed config.env defaults do NOT take effect).
#   restore  write back a full dump made by scripts/backup.sh
# If esptool cannot connect: hold User/Boot, tap RST, release, and retry.
set -eu
. "$(dirname "$0")/common.sh"; need_tools; load_config
MODE="${1:-}"
case "$MODE" in
  full)    "$ESPTOOL" --chip esp32s3 --port "$PORT" --after no-reset erase-flash
           "$ESPTOOL" --chip esp32s3 --port "$PORT" --before no-reset write-flash 0x0 "$HERE/firmware/l2pro-FULL-0x0.bin" ;;
  app)     "$ESPTOOL" --chip esp32s3 --port "$PORT" write-flash 0x10000 "$HERE/firmware/l2pro-APP-0x10000.bin" ;;
  restore) [ -f "${2:-}" ] || { echo "usage: flash.sh restore <backup.bin>" >&2; exit 1; }
           "$ESPTOOL" --chip esp32s3 --port "$PORT" write-flash 0x0 "$2" ;;
  *) sed -n 2,8p "$0" >&2; exit 1 ;;
esac
echo "done. First boot after 'full' takes about a minute while internal storage is formatted."
