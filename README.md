# MeshCore on the Seeed Wio Tracker L2 Pro

A repeatable process for putting [MeshCore](https://github.com/meshcore-dev/MeshCore) on a
[Seeed Studio Wio Tracker L2 Pro](https://www.seeedstudio.com/Wio-Tracker-L2-Pro-for-Meshtastic-p-0000.html):
back up the factory firmware, build an open-source MeshCore v1.19.0 image with a touch UI and
Bluetooth phone-app support, flash it, and load offline maps onto the SD card.

Unofficial. Not affiliated with Seeed Studio or the MeshCore project.

## Why this exists

- The L2 Pro ships with Meshtastic. It is an **ESP32-S3** board (Wio-S3 module, SX1262, L76K
  GPS, 3.2" touch screen, microSD), not nRF52 like the Wio Tracker L1, so the UF2 drag-and-drop
  instructions for the L1 do not apply. It is flashed with `esptool`.
- **Official MeshCore v1.19.0 has no L2 Pro build.** Board support is an unmerged pull request
  ([#3381](https://github.com/meshcore-dev/MeshCore/pull/3381)) and its author's fork
  ([plainsbuilder/nodakmesh-firmware](https://github.com/plainsbuilder/nodakmesh-firmware)),
  both based on v1.18.0. The other L2 Pro options (Ripple, CAIRN) are closed source.
- This repo carries that fork forward to v1.19.0 as a single patch, with a few fixes, and wraps
  the whole procedure in scripts.

## What you get

- MeshCore **v1.19.0** companion firmware.
- On-device LVGL touch UI (chats, contacts, repeater admin, map, settings) **and** Bluetooth,
  so the MeshCore phone app works too. The fork ships the touch UI only with Bluetooth removed.
- Offline map on the SD card, day and night tile sets.
- Your node name, radio preset, path hash size, timezone and map start position baked in as
  defaults, from one config file.

## Status: read before flashing

Developed and flashed on one retail L2 Pro in December 2026.

| Checked on hardware | Not independently verified |
|---|---|
| Builds from a clean upstream checkout | LoRa transmit/receive range and reliability |
| Boots, radio initialises, no crash loop | GPS fix, battery gauge accuracy |
| Screen and touch UI come up | Long-term stability |
| Advertises over BLE with the MeshCore service | Touch UI together with BLE under load (a combination the fork author does not ship) |
| Device reads and writes the SD card | |

The upstream port was developed on pre-release hardware. This is a local port, not a supported
release: you are flashing firmware you built yourself, at your own risk. Keep the backup from
step 2.

## Requirements

- macOS or Linux, Python 3.10+, `git`, a USB-C data cable.
- About 3 GB of disk for the toolchain and build.
- For maps: a microSD card formatted **FAT32** (8 to 32 GB) and a card reader. exFAT is not read.

## Procedure

### 1. Set up

```sh
git clone https://github.com/ttroutman/wio-tracker-l2-pro-meshcore.git
cd wio-tracker-l2-pro-meshcore
scripts/setup.sh              # venv with esptool, PlatformIO, Pillow; creates config.env
$EDITOR config.env            # node name, radio preset, port, ...
```

`config.env` is git-ignored. The example values are the USA/Canada recommended preset
(910.525 MHz, 62.5 kHz, SF 7, CR 5) and a map centred on Austin, TX. **Set the radio values for
your own region**; transmitting on the wrong band can be illegal.

Find the port with `ls /dev/cu.usbmodem*` (macOS) or `ls /dev/ttyACM*` (Linux). The L2 Pro shows
up as an Espressif "USB JTAG/serial debug unit", USB ID `303A:1001`.

### 2. Back up the factory firmware

```sh
scripts/backup.sh
```

Reads the full 16 MB flash to `backup/` (about 80 seconds). The dump contains the device's keys,
so it stays out of git. It leaves the board in its bootloader, ready for step 4.

### 3. Build

```sh
scripts/build.sh
```

Clones MeshCore at tag `companion-v1.19.0` into `build/MeshCore`, applies
`patches/l2pro-on-meshcore-v1.19.0.patch`, generates `platformio.local.ini` from `config.env`,
and builds. The first build takes several minutes. Output lands in `firmware/`.

### 4. Flash

```sh
scripts/flash.sh full
```

Erases the board and writes the image. The first boot takes about a minute while internal
storage is formatted. If `esptool` cannot connect: hold **User/Boot**, tap **RST**, release, retry.

### 5. Pair the phone

MeshCore app > Bluetooth > `MeshCore-<your node name>`. The PIN is random and shown on the
device (Settings / About). Check that the radio preset and path hash size match your mesh.

### 6. Offline maps (optional)

```sh
$EDITOR config/map-areas.json                 # bounding boxes and zoom ranges
.venv/bin/python scripts/fetch_tiles.py       # downloads into ./sdcard, resumable
scripts/copy_to_sd.sh /Volumes/<CARD_NAME>    # card in a reader on the computer
```

Put the card back in the L2 Pro and open the Map tab. There is nothing to configure.

- Tiles come from the USGS National Map topo basemap: US public domain, no key, **US only**,
  zoom 16 maximum (the UI goes to 17, which stays blank).
- `tile.openstreetmap.org` is deliberately not used; its policy forbids bulk/offline downloads.
  Outside the US, change `TILE_URL` to a source whose terms allow offline use.
- The example areas (Texas overview, Central Texas, Austin metro to street level) are about
  36,000 tiles per set.
- The card cannot be written over USB while it is in the device; this firmware has no
  mass-storage mode.

## What the SD card is used for

| Feature | Path on card |
|---|---|
| Offline map, day | `/maps/{z}/{x}/{y}.png` |
| Offline map, night (sun/moon button) | `/maps_dark/{z}/{x}/{y}.png` |
| Node backup / restore (from Settings) | written by the device |
| Raw GPS NMEA log | `/gps_nmea.log` |

Stock MeshCore companion, repeater and room-server firmware does not use the SD card at all.

## Updating and going back

| Task | Command |
|---|---|
| Rebuild and update, keeping identity and settings | `scripts/build.sh && scripts/flash.sh app` |
| Apply changed `config.env` defaults (resets the node) | `scripts/build.sh && scripts/flash.sh full` |
| Restore factory Meshtastic | `scripts/flash.sh restore backup/<file>.bin` |

Defaults from `config.env` only apply to a node with no saved settings, which is why changing
them needs `full`.

## What the patch changes

`patches/l2pro-on-meshcore-v1.19.0.patch` is the complete difference from upstream
`companion-v1.19.0`. Most of it is the nodakmesh fork's work (board variant, LVGL touch UI, RX
power saving, map tools). On top of that:

1. Ported to v1.19.0: nine merge conflicts resolved, UI and preference headers relocated, UI
   task wiring updated.
2. **TCXO voltage 1.8 V to 3.0 V.** Seeed's own Meshtastic variant for this board uses 3.0 V
   ([meshtastic/firmware#11960](https://github.com/meshtastic/firmware/pull/11960)); the PR and
   fork still had 1.8. A wrong value can cause weak or failed TX/RX.
3. GPS adapted to v1.19's driver layer so the board's NMEA tap still works.
4. New build target with touch UI and Bluetooth together.
5. Build-time defaults: node name, radio preset, path hash size, timezone, wizard skip, map
   start position.

Details and troubleshooting: [docs/port-notes.md](docs/port-notes.md).

## Credits and licence

- [MeshCore](https://github.com/meshcore-dev/MeshCore), MIT, Scott Powell / rippleradios.com.
- L2 Pro variant and LVGL touch UI by
  [plainsbuilder](https://github.com/plainsbuilder/nodakmesh-firmware), MIT.
- Map tiles: U.S. Geological Survey, The National Map.

Scripts and documentation in this repo are MIT licensed; see [LICENSE](LICENSE). The patch is a
derivative of the MIT-licensed projects above and stays under their terms.
