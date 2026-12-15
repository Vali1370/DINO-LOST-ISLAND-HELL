#!/usr/bin/env python3
"""Download and audit selected CC0 models from Grab3D for Godot 4."""
from __future__ import annotations

import json
import struct
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/third_party/grab3d"
BASE = "https://grab3d.com"
USER_AGENT = "DINO-LOST-ISLAND-HELL-AssetPipeline/1.0"

# High-detail dinosaurs are deliberately imported as static references until
# a genuinely rigged dinosaur variant is available. The lightweight T-Rex is
# useful for distant/background LOD experiments; it is not a hero enemy.
MODELS = {
    "spinosaurus": "dinosaur",
    "brachiosaurus": "dinosaur",
    "stegosaurus": "dinosaur",
    "triceratops": "dinosaur",
    "velociraptor": "dinosaur",
    "realistic-t-rex": "dinosaur",
    "t-rex": "dinosaur",
    "low-poly-t-rex": "dinosaur_lod_candidate",
    "jungle-tree": "environment",
    "fern": "environment",
    "rainforest": "environment",
}


def get_bytes(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read()


def decode_model(slug: str) -> dict:
    raw = get_bytes(f"{BASE}/api/v1/models/{slug}.json")
    payload = json.loads(raw.decode("utf-8"))
    # The API currently returns a model object; tolerate a single-item wrapper.
    if isinstance(payload, dict) and isinstance(payload.get("model"), dict):
        payload = payload["model"]
    if not isinstance(payload, dict) or payload.get("slug") != slug:
        raise RuntimeError(f"Grab3D API returned unexpected metadata for {slug}")
    if payload.get("license") != "CC0-1.0":
        raise RuntimeError(f"{slug}: expected CC0-1.0, got {payload.get('license')!r}")
    return payload


def choose_glb(model: dict) -> dict:
    files = [item for item in model.get("files", []) if item.get("format") == "glb"]
    if not files:
        raise RuntimeError(f"{model['slug']}: API lists no downloadable GLB")
    # Prefer the mobile/light variant whenever offered; otherwise use full.
    files.sort(key=lambda item: (item.get("variant") != "light", item.get("variant") != "full"))
    chosen = files[0]
    url = chosen.get("url")
    if not url:
        filename = chosen.get("file")
        if not filename:
            raise RuntimeError(f"{model['slug']}: GLB download URL is missing")
        url = f"{BASE}/dl/{model['slug']}/{filename}"
    return {**chosen, "url": url}


def validate_glb(data: bytes, slug: str) -> dict:
    if len(data) < 20 or data[:4] != b"glTF":
        raise RuntimeError(f"{slug}: downloaded file is not a binary GLB")
    version, declared_size = struct.unpack_from("<II", data, 4)
    if version != 2 or declared_size != len(data):
        raise RuntimeError(f"{slug}: invalid GLB v2 header or declared size")
    offset = 12
    document = None
    while offset + 8 <= len(data):
        chunk_length, chunk_type = struct.unpack_from("<II", data, offset)
        offset += 8
        chunk = data[offset:offset + chunk_length]
        offset += chunk_length
        if chunk_type == 0x4E4F534A:
            document = json.loads(chunk.rstrip(b" \x00").decode("utf-8"))
            break
    if document is None:
        raise RuntimeError(f"{slug}: GLB has no JSON chunk")
    accessors = document.get("accessors", [])
    vertices = 0
    for mesh in document.get("meshes", []):
        for primitive in mesh.get("primitives", []):
            index = primitive.get("attributes", {}).get("POSITION")
            if index is not None and index < len(accessors):
                vertices += int(accessors[index].get("count", 0))
    animations = [clip.get("name", "") for clip in document.get("animations", [])]
    skins = len(document.get("skins", []))
    if vertices < 100:
        raise RuntimeError(f"{slug}: only {vertices} vertices; refusing suspicious model")
    return {
        "vertices": vertices,
        "animations": animations,
        "skins": skins,
        "meshes": len(document.get("meshes", [])),
    }


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    register = []
    for slug, role in MODELS.items():
        metadata = decode_model(slug)
        selected = choose_glb(metadata)
        payload = get_bytes(selected["url"])
        stats = validate_glb(payload, slug)
        target = OUT / f"{slug}.glb"
        target.write_bytes(payload)
        dimensions = (metadata.get("specs") or {}).get("dimensionsMeters")
        record = {
            "slug": slug,
            "name": metadata.get("name"),
            "page": metadata.get("page", f"{BASE}/models/"),
            "source": selected["url"],
            "license": metadata["license"],
            "variant": selected.get("variant", "unknown"),
            "bytes": len(payload),
            "role": role,
            "rigged": bool(metadata.get("rigged")),
            "dimensions_m": dimensions,
            **stats,
            "path": target.relative_to(ROOT).as_posix(),
        }
        register.append(record)
        print(
            "GRAB3D MODEL: "
            f"{slug}; {record['variant']}; {stats['vertices']} vertices; "
            f"{stats['meshes']} meshes; {len(stats['animations'])} animation(s); "
            f"rigged={record['rigged']}; {len(payload)} bytes; CC0-1.0"
        )
        if role == "dinosaur" and not record["rigged"]:
            print(f"STATIC ONLY: {slug} has no rig; do not use as a moving gameplay enemy.")

    register_path = OUT / "asset-register.json"
    register_path.write_text(json.dumps(register, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"GRAB3D REGISTER: {register_path.relative_to(ROOT)} ({len(register)} assets)")
    print("GRAB3D DOWNLOAD AND GLB VALIDATION PASSED")


if __name__ == "__main__":
    main()
