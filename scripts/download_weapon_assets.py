#!/usr/bin/env python3
"""Download pinned CC0 weapon GLBs used by the first-person weapon viewmodels."""
from pathlib import Path
from urllib.request import Request, urlopen
import hashlib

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
for target, source in ASSETS.items():
    destination = ROOT / target
    request = Request(BASE + source, headers={"User-Agent": "DINO-LOST-ISLAND-HELL asset importer"})
    with urlopen(request, timeout=60) as response:
        payload = response.read()
    if len(payload) < 4096 or not payload.startswith(b"glTF"):
        raise SystemExit(f"Invalid or unexpectedly small GLB: {source} ({len(payload)} bytes)")
    destination.write_bytes(payload)
    print(f"WEAPON_ASSET_OK: {destination} | {len(payload)} bytes | sha256={hashlib.sha256(payload).hexdigest()}")
