#!/usr/bin/env python3
"""Download licensed, game-ready environment and vehicle GLBs with integrity checks."""
from __future__ import annotations

import hashlib
import pathlib
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
ASSETS = [
    ("assets/environment/rocks/cliff_wall.glb", "https://models.vinish.dev/rocks/cliff-wall.glb"),
    ("assets/environment/rocks/sea_stack.glb", "https://models.vinish.dev/rocks/sea-stack.glb"),
    ("assets/environment/rocks/rock_arch.glb", "https://models.vinish.dev/rocks/rock-arch.glb"),
    ("assets/environment/rocks/desert_mesa.glb", "https://models.vinish.dev/rocks/desert-mesa.glb"),
    ("assets/environment/rocks/granite_boulder.glb", "https://models.vinish.dev/rocks/granite-boulder.glb"),
    ("assets/environment/rocks/boulder_set.glb", "https://models.vinish.dev/rocks/boulder-set.glb"),
    ("assets/environment/rocks/rock_pile.glb", "https://models.vinish.dev/rocks/rock-pile.glb"),
    ("assets/environment/rocks/small_island.glb", "https://models.vinish.dev/rocks/small-island.glb"),
    ("assets/vehicles/light_utility_4x4.glb", "https://models.vinish.dev/military-trucks-and-4x4s/light-utility-4x4.glb"),
    ("assets/environment/lab/lab_cleanroom.glb", "https://cdn.3dassets.dev/assets/37185/v1/model.glb"),
    ("assets/environment/lab/science_lab_interior.glb", "https://mint.gg/free-3d-models/download/science-laboratory-interior.glb"),
    ("assets/environment/lab/scifi_lab_room.glb", "https://mint.gg/free-3d-models/download/sci-fi-laboratory-room.glb"),
]

def download(path_text: str, url: str) -> None:
    path = ROOT / path_text
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".part")
    last_error: Exception | None = None

    for attempt in range(1, 9):
        try:
            request = urllib.request.Request(
                url,
                headers={"User-Agent": "DINO-LOST-ISLAND-HELL-asset-pipeline/1.0"},
            )
            with urllib.request.urlopen(request, timeout=90) as response:
                payload = response.read()
            if len(payload) < 50_000 or payload[:4] != b"glTF":
                raise ValueError(f"Invalid or incomplete GLB response: {len(payload)} bytes")
            temporary.write_bytes(payload)
            temporary.replace(path)
            digest = hashlib.sha256(payload).hexdigest()
            print(f"WORLD_ASSET_OK: {path_text} | {len(payload)} bytes | sha256={digest}")
            return
        except (OSError, urllib.error.URLError, TimeoutError, ValueError) as exc:
            last_error = exc
            print(f"WORLD_ASSET_RETRY {attempt}/8: {url} | {exc}")
            time.sleep(min(2 ** (attempt - 1), 24))

    # A transient upstream/CDN outage must not invalidate a previously
    # downloaded, verified model. Keep the existing GLB when it is valid;
    # fail only when no usable local copy exists.
    if path.is_file():
        try:
            existing = path.read_bytes()
            if len(existing) >= 50_000 and existing[:4] == b"glTF":
                digest = hashlib.sha256(existing).hexdigest()
                print(
                    f"WORLD_ASSET_KEEP_EXISTING: {path_text} | "
                    f"{len(existing)} bytes | sha256={digest} | "
                    f"download unavailable: {last_error}"
                )
                return
        except OSError:
            pass
    raise RuntimeError(f"Could not download {url}, and no valid existing GLB is available: {last_error}")

def main() -> None:
    for destination, source in ASSETS:
        download(destination, source)

if __name__ == "__main__":
    main()
