#!/bin/sh
# Copy the staged map set onto the L2 Pro's microSD card (must be FAT32, MBR).
# usage: tools/copy_to_sd.sh /Volumes/<CARD_NAME>
set -eu
CARD="${1:?usage: copy_to_sd.sh /Volumes/<CARD_NAME>}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
[ -d "$CARD" ] || { echo "no such volume: $CARD" >&2; exit 1; }
FS="$(diskutil info "$CARD" | awk -F: '/File System Personality/ {gsub(/^ +/,"",$2); print $2}')"
case "$FS" in
  *FAT32*) ;;
  *) echo "card is '$FS', the firmware only reads FAT32. Reformat first:" >&2
     echo "  diskutil eraseDisk FAT32 L2MAPS MBRFormat <diskN>   (erases the card)" >&2; exit 1 ;;
esac
# extended attributes would become "._name" sidecar files on FAT32 (doubling the file count)
xattr -rc "$HERE/sdcard" 2>/dev/null || true
rsync -rt --info=progress2 --exclude '.DS_Store' "$HERE/sdcard/maps" "$HERE/sdcard/maps_dark" "$CARD/" 2>/dev/null \
  || rsync -rt --exclude '.DS_Store' "$HERE/sdcard/maps" "$HERE/sdcard/maps_dark" "$CARD/"
# macOS litter confuses nothing but wastes clusters
dot_clean -m "$CARD/maps" "$CARD/maps_dark" 2>/dev/null || true
find "$CARD/maps" "$CARD/maps_dark" -name '._*' -delete 2>/dev/null || true
sync
echo "done. Eject with: diskutil eject \"$CARD\""
