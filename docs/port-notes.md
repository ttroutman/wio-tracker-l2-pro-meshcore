# Port notes

Background and troubleshooting for the L2 Pro MeshCore build. The procedure is in the README.

## Hardware facts that matter

| Item | Value |
|---|---|
| MCU | Wio-S3 module: ESP32-S3, 16 MB flash (QIO), 8 MB PSRAM (OPI) |
| LoRa | SX1262, DIO2 as RF switch, TCXO on DIO3 at **3.0 V**, 22 dBm max |
| Display / touch | 3.2" 320x240 NV3031B on QSPI, GT911 touch |
| GPS | Quectel L76K, 9600 baud |
| I/O expander | TCA9535 at I2C 0x21 gates power for GPS, LCD, touch, SD, amp, battery ADC |
| SD | SDIO 1-bit (CLK 2, CMD 3, D0 1), FAT32 only |
| USB | Native USB serial/JTAG, `303A:1001` |

No UF2 bootloader, no double-tap reset, no bootloader update: that advice is for nRF52 boards.

## Firmware options considered

| Firmware | Source | Phone companion | Notes |
|---|---|---|---|
| Official MeshCore v1.19.0 | open, MIT | yes | no L2 Pro variant |
| PR #3381 | open, MIT | yes | basic button UI, no touch, no SD; on v1.18.0 |
| nodakmesh fork | open, MIT | basic-UI build only | touch UI ships without Bluetooth; on v1.18.0 |
| Ripple (official flasher) | closed | no, standalone | some features need a paid per-device unlock |
| CAIRN | closed, binaries only | yes | full touch UI, heavy SD use |

This repo builds the nodakmesh fork's code, ported to v1.19.0.

## Changes in the patch beyond the fork

1. **Merge onto `companion-v1.19.0`** (301 upstream commits). Conflicts in `MyMesh.cpp/.h`,
   `CommonRadioPrefs.h`, `CompanionNodePrefs.h`, `CustomSX1262Wrapper.h`,
   `RadioLibWrappers.cpp/.h`. The fork's RX power-saving code is kept, and upstream's new check
   that rejects packets whose header says "no CRC" is carried into the fork's receive path.
2. **TCXO 3.0 V** (`SX126X_DIO3_TCXO_VOLTAGE`), matching Seeed's Meshtastic variant.
3. **v1.19 API moves**: companion UI sources now live in `src/helpers/ui/`, the UI task is
   declared per variant, `NodePrefs.h` became `helpers/CompanionNodePrefs.h`.
4. **GPS**: v1.19 reads GPS through a `GpsDriver`. `NmeaGpsDriver::read()/available()` are made
   virtual so the board's NMEA tap (satellite view, SD NMEA log) still sees the stream.
5. **`Wio_Tracker_L2_companion_lvgl_ble`** build target: touch UI with Bluetooth.
6. **Build-time default flags**, set from `config.env` via `platformio.local.ini`:
   `ADVERT_NAME`, `LORA_FREQ/BW/SF/CR`, `DEFAULT_PATH_HASH_MODE`, `UI_SETUP_PRESEEDED`,
   `UI_DEFAULT_TZ_OFFSET`, `MAP_DEFAULT_LAT/LON/Z`.
7. **Map start position**: with no GPS fix or saved position the fork opens the map at zoom 5
   over the Atlantic, where a regional tile set has nothing. `MAP_DEFAULT_*` fixes that.

Kept from the fork on purpose: all environment-sensor I2C probes are disabled, because the bus
carries six onboard chips and stray matches can hang startup.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `esptool` cannot connect under factory Meshtastic | The default auto-reset did not work there; `--before usb-reset` did (the backup script tries it first). Otherwise hold User/Boot, tap RST, release. |
| Changed `config.env`, nothing changed on the device | Defaults only apply with no saved settings. Use `scripts/flash.sh full`, or change the setting on the device / in the app. |
| Map says "No SD card / tiles" | Card did not mount. It must be FAT32 on an MBR partition table; exFAT is not read. |
| Map is blank with a zoom label | Card mounted, no tile for that place and zoom. Check `config/map-areas.json` covers it; USGS topo stops at zoom 16 and at the US border. |
| Twice as many files on the card as expected | macOS wrote `._name` sidecar files for extended attributes. `scripts/copy_to_sd.sh` strips and cleans them. |
| UI upside-down | Change `offset_rotation` from 1 to 3 in `variants/wio-tracker-l2/WioTrackerL2Display.h`. |
| Green line on a screen edge | Reported by one tester of the upstream PR, possibly a panel revision. Unresolved. |
| Boot log: `Wire setPins(): bus already initialized` | Cosmetic. |
| Boot log: `SPIFFS: mount failed` on first boot after an erase | Expected; storage formats itself, about a minute. |
| Clock is an hour off in summer | The UI has a fixed UTC offset, no daylight saving. Change it in Settings. |

## Following upstream

There is no upstream release to track for this board. For a new MeshCore companion tag:

```sh
cd build/MeshCore
git fetch --tags origin
git stash -u && git checkout companion-vX.Y.Z
git apply --3way ../../patches/l2pro-on-meshcore-v1.19.0.patch   # resolve conflicts
git diff --binary companion-vX.Y.Z > ../../patches/l2pro-on-meshcore-vX.Y.Z.patch
```

then update `MESHCORE_TAG` and `PATCH` in `scripts/common.sh`. If PR #3381 merges or the
nodakmesh fork catches up, prefer theirs plus items 2, 5, 6 and 7 above.

## Regional notes: Austin, TX

Austin Mesh uses the USA/Canada recommended preset unchanged (910.525 MHz, 62.5 kHz, SF 7,
CR 5) and suggests 2-byte path hashes. Channels beyond Public: `#meetup`, `#jokes`, `#music`,
`#bot`, `#testing`. See https://www.austinmesh.org/join/meshcore-setup/.
