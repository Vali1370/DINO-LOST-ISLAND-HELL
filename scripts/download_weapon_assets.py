#!/usr/bin/env python3
"""Download pinned CC0 weapon GLBs with safe retries for transient CDN failures."""
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen
import hashlib
import random
import time

REV = "1009454e3be1490de7e25a14191a3f3248b06a6d"
BASE = f"https://raw.githubusercontent.com/Touhid-HZ/shooter-asset-library/{REV}/"
ASSETS = {
    "assault_rifle.glb": "assets/weapons/q-guns50-assaultrifle-2.glb",
    "shotgun.glb": "assets/weapons/q-guns50-shotgun-2.glb",
    "smg.glb": "assets/weapons/q-guns50-submachinegun-2.glb",
    "bazooka.glb": "assets/weapons/k-weapon-rocketlauncher.glb",
}
ROOT = Path("assets/weapons")
ROOT.mkdir(parents=True, exist_ok=True)

def download_with_retry(url: str, label: str) -> bytes:
    request = Request(url, headers={"User-Agent": "DINO-LOST-ISLAND-HELL asset importer"})
    for attempt in range(1, 9):
        try:
            with urlopen(request, timeout=90) as response:
                return response.read()
        except HTTPError as error:
            if error.code not in (408, 425, 429, 500, 502, 503, 504) or attempt == 8:
                raise
            retry_after = error.headers.get("Retry-After")
            delay = min(45.0, float(retry_after)) if retry_after and retry_after.isdigit() else min(45.0, 2.0 ** attempt)
            delay += random.uniform(0.2, 1.5)
            print(f"Temporary HTTP {error.code} for {label}; retry {attempt + 1}/8 in {delay:.1f}s", flush=True)
            time.sleep(delay)
        except URLError as error:
            if attempt == 8:
                raise
            delay = min(45.0, 2.0 ** attempt) + random.uniform(0.2, 1.5)
            print(f"Temporary network error for {label}: {error}; retry {attempt + 1}/8 in {delay:.1f}s", flush=True)
            time.sleep(delay)
    raise RuntimeError(f"Could not download {label} after retries")

for target, source in ASSETS.items():
    destination = ROOT / target
    payload = download_with_retry(BASE + source, source)
    if len(payload) < 4096 or not payload.startswith(b"glTF"):
        raise SystemExit(f"Invalid or unexpectedly small GLB: {source} ({len(payload)} bytes)")
    temporary = destination.with_suffix(destination.suffix + ".tmp")
    temporary.write_bytes(payload)
    temporary.replace(destination)
    print(f"WEAPON_ASSET_OK: {destination} | {len(payload)} bytes | sha256={hashlib.sha256(payload).hexdigest()}", flush=True)
