#!/usr/bin/env python3
"""Download pinned Quaternius CC0 animated dinosaur GLBs and audit their rigs."""
from __future__ import annotations
import json
import struct
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/third_party/quaternius/dinosaurs"
SOURCE_REPO = "https://github.com/trebeljahr/quaternius-showcase"
SOURCE_COMMIT = "e47a86cdc6a7c57ea8c8e515602953da2e24c50e"
SOURCE_PAGE = "https://quaternius.com/packs/animateddinosaurs.html"
MODELS = {
    "Apatosaurus": "Apatosaurus.glb",
    "Parasaurolophus": "Parasaurolophus.glb",
    "Stegosaurus": "Stegosaurus.glb",
    "T-Rex": "Trex.glb",
    "Triceratops": "Triceratops.glb",
    "Velociraptor": "Velociraptor.glb",
}

def inspect_glb(data: bytes, name: str) -> dict:
    if len(data) < 20 or data[:4] != b"glTF":
        raise RuntimeError(f"{name}: not a binary GLB")
    version, declared = struct.unpack_from("<II", data, 4)
    if version != 2 or declared != len(data):
        raise RuntimeError(f"{name}: invalid GLB v2 header/length")
    offset, doc = 12, None
    while offset + 8 <= len(data):
        length, kind = struct.unpack_from("<II", data, offset)
        offset += 8
        chunk = data[offset:offset + length]
        offset += length
        if kind == 0x4E4F534A:
            doc = json.loads(chunk.rstrip(b" \\x00").decode("utf-8"))
            break
    if doc is None:
        raise RuntimeError(f"{name}: missing JSON chunk")
    skins = doc.get("skins", [])
    animations = [a.get("name", "") for a in doc.get("animations", [])]
    vertices = sum(
        int(doc.get("accessors", [])[p.get("attributes", {}).get("POSITION", -1)].get("count", 0))
        for mesh in doc.get("meshes", [])
        for p in mesh.get("primitives", [])
        if 0 <= p.get("attributes", {}).get("POSITION", -1) < len(doc.get("accessors", []))
    )
    meshes = len(doc.get("meshes", []))
    if not skins or not animations or vertices < 1000 or meshes < 1:
        raise RuntimeError(
            f"{name}: rig/animation/geometry check failed "
            f"(skins={len(skins)}, clips={len(animations)}, vertices={vertices}, meshes={meshes})"
        )
    return {"skins": len(skins), "animations": animations, "vertices": vertices, "meshes": meshes}

def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    records = []
    for display_name, filename in MODELS.items():
        url = f"https://raw.githubusercontent.com/trebeljahr/quaternius-showcase/{SOURCE_COMMIT}/public/glb/dinosaurs_pack/{filename}"
        request = urllib.request.Request(url, headers={"User-Agent": "DINO-LOST-ISLAND-HELL/1.0"})
        payload = None
        for attempt in range(1, 7):
            try:
                with urllib.request.urlopen(request, timeout=180) as response:
                    payload = response.read()
                break
            except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError) as error:
                if attempt == 6:
                    raise RuntimeError(
                        f"{display_name}: download failed after 6 attempts: {error}"
                    ) from error
                delay = min(15 * (2 ** (attempt - 1)), 120)
                print(
                    f"RETRY: {display_name} download attempt {attempt}/6 failed "
                    f"({error}); waiting {delay}s",
                    flush=True,
                )
                time.sleep(delay)
        if not payload:
            raise RuntimeError(f"{display_name}: downloaded an empty file")
        stats = inspect_glb(payload, display_name)
        target = OUT / filename
        target.write_bytes(payload)
        record = {
            "name": display_name,
            "file": filename,
            "path": target.relative_to(ROOT).as_posix(),
            "bytes": len(payload),
            "license": "CC0-1.0",
            "source_page": SOURCE_PAGE,
            "source_repository": SOURCE_REPO,
            "source_commit": SOURCE_COMMIT,
            **stats,
        }
        records.append(record)
        print(
            f"QUATERNIUS ANIMATED MODEL OK: {display_name}; "
            f"{stats['vertices']} vertices; {stats['skins']} skin(s); "
            f"{len(stats['animations'])} clips: {', '.join(stats['animations'])}; {len(payload)} bytes"
        )
    (OUT / "asset-register.json").write_text(json.dumps(records, indent=2) + "\\n", encoding="utf-8")
    print(f"QUATERNIUS CC0 ANIMATED ASSET AUDIT PASSED: {len(records)} models")

if __name__ == "__main__":
    main()
