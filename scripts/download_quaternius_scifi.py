#!/usr/bin/env python3
"""Download the official free Quaternius Modular Sci-Fi MegaKit (CC0)."""
from __future__ import annotations

import json
import urllib.request
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/third_party/quaternius/modular_scifi"
URL = "https://store.godotengine.org/asset/quaternius/modular-sci-fi-megakit/download/143/"
USER_AGENT = "DINO-LOST-ISLAND-HELL/1.0 (Godot 4.3 asset importer)"


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    archive = ROOT / "assets/third_party/quaternius/modular_scifi_megakit.zip"
    request = urllib.request.Request(URL, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=180) as response:
        payload = response.read()
        final_url = response.geturl()
    if len(payload) < 10_000_000:
        raise RuntimeError(f"Quaternius archive is unexpectedly small: {len(payload)} bytes ({final_url})")
    archive.write_bytes(payload)
    if not zipfile.is_zipfile(archive):
        raise RuntimeError(f"Quaternius download is not a ZIP archive: {final_url}")
    model_paths: list[str] = []
    with zipfile.ZipFile(archive) as zf:
        for info in zf.infolist():
            member = PurePosixPath(info.filename)
            if member.is_absolute() or ".." in member.parts:
                raise RuntimeError(f"Unsafe Quaternius archive path rejected: {info.filename}")
            if info.is_dir():
                continue
            suffix = member.suffix.lower()
            if suffix in {".glb", ".gltf", ".fbx", ".obj"}:
                model_paths.append(member.as_posix())
            target = OUT.joinpath(*member.parts)
            target.parent.mkdir(parents=True, exist_ok=True)
            with zf.open(info) as source, target.open("wb") as destination:
                destination.write(source.read())
    if len(model_paths) < 20:
        raise RuntimeError(f"Quaternius kit contains too few 3D models: {len(model_paths)}")
    register = {
        "name": "Quaternius Modular Sci-Fi MegaKit",
        "source": "https://quaternius.com/packs/modularscifimegakit",
        "download": final_url,
        "license": "CC0-1.0",
        "models": sorted(model_paths),
    }
    (OUT / "asset-register.json").write_text(json.dumps(register, indent=2) + "\\n", encoding="utf-8")
    (OUT / "LICENSE.txt").write_text(
        "Quaternius Modular Sci-Fi MegaKit; CC0 1.0 Universal.\\n"
        "Source: https://quaternius.com/packs/modularscifimegakit\\n"
        "Free standard edition downloaded from the Godot Asset Store.\\n",
        encoding="utf-8",
    )
    print(f"QUATERNIUS MODULAR SCI-FI CC0: {len(model_paths)} model files; {len(payload)} archive bytes")
    import_paths = [path for path in sorted(model_paths) if Path(path).suffix.lower() in {".glb", ".gltf"}]
    print(f"QUATERNIUS GLTF/GLB MODEL COUNT: {len(import_paths)}")
    for path in import_paths:
        print(f"QUATERNIUS GLTF MODEL: {path}")
    architectural = [path for path in sorted(model_paths) if any(token in Path(path).stem.lower() for token in ("wall", "floor", "ceiling", "door", "window", "corridor", "room", "console", "computer", "lab"))]
    for path in architectural:
        print(f"QUATERNIUS ARCHITECTURE MODEL: {path}")


if __name__ == "__main__":
    main()
