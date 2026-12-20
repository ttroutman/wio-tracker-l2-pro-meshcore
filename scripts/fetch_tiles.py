#!/usr/bin/env python3
"""Build an offline map set for the Wio Tracker L2 Pro SD card.

Source: USGS National Map "USGSTopo" basemap - US public domain, no API key,
US coverage only, zoom 16 max. tile.openstreetmap.org is deliberately NOT
used: its usage policy forbids bulk/offline downloads. For other countries,
point TILE_URL at a source whose terms allow offline use.

Areas come from config/map-areas.json. Output, relative to <dest> (default
./sdcard):
    maps/{z}/{x}/{y}.png        day tiles   (256 px, 8-bit palette PNG)
    maps_dark/{z}/{x}/{y}.png   night tiles (derived locally from the day tiles)

That is the layout the ui-lvgl map screen reads from the FAT32 card.
Resumable: existing files are skipped, so re-run after editing the areas.

usage: fetch_tiles.py [dest_dir]
"""
import io
import json
import math
import os
import sys
import threading
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

DEST = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sdcard")
TILE_URL = "https://basemap.nationalmap.gov/arcgis/rest/services/USGSTopo/MapServer/tile/{z}/{y}/{x}"
USER_AGENT = "offline-map-prep/1.0 (personal one-time use, throttled)"
WORKERS = 6
DELAY_SECS = 0.25         # per worker; measured overall rate was ~12 tiles/s
COLORS = 64               # palette size: keeps PNGs small and fast to decode

AREAS_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "config", "map-areas.json")
with open(AREAS_FILE) as _f:
    AREAS = [tuple(a) for a in json.load(_f)["areas"]]   # (name, lon_min, lat_min, lon_max, lat_max, z_min, z_max)


def tile_range(lon_min, lat_min, lon_max, lat_max, z):
    def to_tile(lon, lat):
        n = 2 ** z
        x = int((lon + 180.0) / 360.0 * n)
        y = int((1.0 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2.0 * n)
        return max(0, min(n - 1, x)), max(0, min(n - 1, y))
    x0, y1 = to_tile(lon_min, lat_min)
    x1, y0 = to_tile(lon_max, lat_max)
    return range(x0, x1 + 1), range(y0, y1 + 1)


def all_tiles():
    seen = set()
    for _, lon0, lat0, lon1, lat1, z0, z1 in AREAS:
        for z in range(z0, z1 + 1):
            xs, ys = tile_range(lon0, lat0, lon1, lat1, z)
            for x in xs:
                for y in ys:
                    if (z, x, y) not in seen:
                        seen.add((z, x, y))
                        yield z, x, y


def to_png(img):
    buf = io.BytesIO()
    img.quantize(colors=COLORS, dither=Image.Dither.NONE).save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def darken(img):
    # invert luminance, keep hue: light labels on a near-black ground
    y, cb, cr = img.convert("YCbCr").split()
    y = y.point(lambda v: 16 + (255 - v) * 220 // 255)
    return Image.merge("YCbCr", (y, cb, cr)).convert("RGB")


lock = threading.Lock()
stats = {"done": 0, "skip": 0, "fail": 0}


def handle(tile):
    z, x, y = tile
    day = os.path.join(DEST, "maps", str(z), str(x), f"{y}.png")
    night = os.path.join(DEST, "maps_dark", str(z), str(x), f"{y}.png")
    if os.path.exists(day) and os.path.exists(night):
        with lock:
            stats["skip"] += 1
        return
    for attempt in range(4):
        try:
            req = urllib.request.Request(TILE_URL.format(z=z, x=x, y=y), headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=30) as resp:
                img = Image.open(io.BytesIO(resp.read())).convert("RGB")
            for path, data in ((day, to_png(img)), (night, to_png(darken(img)))):
                os.makedirs(os.path.dirname(path), exist_ok=True)
                with open(path + ".tmp", "wb") as f:
                    f.write(data)
                os.replace(path + ".tmp", path)
            with lock:
                stats["done"] += 1
                n = stats["done"]
            if n % 500 == 0:
                print(f"progress: {n} downloaded, {stats['fail']} failed", flush=True)
            time.sleep(DELAY_SECS)
            return
        except Exception as e:
            time.sleep(2 ** attempt * 3)
            err = e
    print(f"gave up on z{z}/{x}/{y}: {err}", flush=True)
    with lock:
        stats["fail"] += 1


def main():
    tiles = list(all_tiles())
    print(f"plan: {len(tiles)} tiles -> {os.path.abspath(DEST)}", flush=True)
    with ThreadPoolExecutor(max_workers=WORKERS) as pool:
        list(pool.map(handle, tiles))
    print(f"finished: downloaded={stats['done']} skipped={stats['skip']} failed={stats['fail']}", flush=True)


if __name__ == "__main__":
    main()
