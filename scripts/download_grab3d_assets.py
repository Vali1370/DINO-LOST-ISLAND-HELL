#!/usr/bin/env python3
"""Download and audit Grab3D CC0 dinosaurs for Godot 4."""
from __future__ import annotations

import json
import struct
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/third_party/grab3d"
BASE = "https://grab3d.com"
API = f"{BASE}/api/v1"
USER_AGENT = "DINO-LOST-ISLAND-HELL-AssetPipeline/1.1"

# These exact slugs are listed in Grab3D's public dinosaur catalogue.
# The static models are visual reference assets, not animated enemy replacements.
STATIC_DINOSAURS = (
    "spinosaurus",
    "brachiosaurus",
    "stegosaurus",
    "triceratops",
    "velociraptor",
    "realistic-t-rex",
    "t-rex",
    "low-poly-t-rex",
)


def get_bytes(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=180) as response:
        return response.read()


def get_json(url: str):
    return json.loads(get_bytes(url).decode("utf-8"))


def model_name(model: dict) -> str:
    name = model.get("name", "")
    return name.get("en", model.get("slug", "")) if isinstance(name, dict) else str(name)


def choose_glb(files: list[dict], slug: str) -> dict:
    choices = [item for item in files if item.get("format") == "glb"]
    if not choices:
        raise RuntimeError(f"{slug}: API lists no downloadable GLB")
    choices.sort(key=lambda item: (item.get("variant") != "light", item.get("variant") != "full"))
    chosen = choices[0]
    if not chosen.get("url"):
        raise RuntimeError(f"{slug}: API GLB entry has no direct URL")
    return chosen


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


def download_model(model: dict, role: str, folder: Path, files: list[dict] | None = None) -> dict:
    slug = model["slug"]
    selected = choose_glb(files if files is not None else model.get("files", []), slug)
    payload = get_bytes(selected["url"])
    stats = validate_glb(payload, slug)
    folder.mkdir(parents=True, exist_ok=True)
    target = folder / f"{slug}.glb"
    target.write_bytes(payload)
    specs = model.get("specs") or {}
    record = {
        "slug": slug,
        "name": model_name(model),
        "page": model.get("page"),
        "source": selected["url"],
        "license": model.get("license"),
        "variant": selected.get("variant", "unknown"),
        "bytes": len(payload),
        "role": role,
        "rigged": bool(model.get("rigged")),
        "dimensions_m": specs.get("dimensionsMeters"),
        "triangles": specs.get("trianglesLight") if selected.get("variant") == "light" else specs.get("triangles"),
        **stats,
        "path": target.relative_to(ROOT).as_posix(),
    }
    print(
        "GRAB3D MODEL: "
        f"{slug}; {record['variant']}; {stats['vertices']} vertices; "
        f"{stats['meshes']} meshes; {len(stats['animations'])} animation(s); "
        f"{stats['skins']} skin(s); {len(payload)} bytes; {record['license']}"
    )
    return record


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    payload = get_json(f"{API}/models.json")
    models = payload.get("models") if isinstance(payload, dict) else None
    if not isinstance(models, list):
        raise RuntimeError("Grab3D models API did not return a models array")
    by_slug = {model.get("slug"): model for model in models if isinstance(model, dict)}

    register = []
    for slug in STATIC_DINOSAURS:
        model = by_slug.get(slug)
        if model is None:
            raise RuntimeError(f"Grab3D catalogue no longer contains expected dinosaur slug: {slug}")
        if model.get("license") != "CC0-1.0":
            raise RuntimeError(f"{slug}: expected CC0-1.0, got {model.get('license')!r}")
        rigged = model.get("rigged")
        if rigged:
            print(f"NOTICE: {slug} is marked rigged by the catalogue; checking its rigged GLB files.")
            rigged_files = rigged.get("files", []) if isinstance(rigged, dict) else []
            files = rigged_files or model.get("files", [])
            register.append(download_model(model, "rigged_dinosaur_candidate", OUT / "rigged_candidates", files))
        else:
            register.append(download_model(model, "static_dinosaur_reference", OUT / "static", model.get("files", [])))
            print(f"STATIC ONLY: {slug} has no rig; it is not a moving gameplay enemy replacement.")

    # Also discover rigged dinosaurs published under new names. Keep this bounded
    # so a catalogue update cannot unexpectedly pull hundreds of large assets.
    candidates = []
    for model in models:
        if not isinstance(model, dict) or not model.get("rigged"):
            continue
        tags = [str(tag).lower() for tag in model.get("tags", [])]
        name_and_slug = (model.get("slug", "") + " " + model_name(model)).lower()
        if not (any("dinosaur" in tag or tag == "dino" for tag in tags) or "dinosaur" in name_and_slug):
            continue
        if model.get("slug") in STATIC_DINOSAURS or model.get("license") != "CC0-1.0":
            continue
        candidates.append(model)
    candidates.sort(key=lambda item: int((item.get("specs") or {}).get("trianglesLight") or (item.get("specs") or {}).get("triangles") or 10**9))
    for model in candidates[:8]:
        rigged = model.get("rigged")
        rigged_files = rigged.get("files", []) if isinstance(rigged, dict) else []
        if not rigged_files and not model.get("files"):
            print(f"SKIP RIGGED CANDIDATE: {model.get('slug')} has no downloadable GLB entry.")
            continue
        register.append(download_model(model, "rigged_dinosaur_candidate", OUT / "rigged_candidates", rigged_files or model.get("files", [])))

    rigged_count = sum(1 for item in register if item["role"] == "rigged_dinosaur_candidate" and item["skins"] > 0 and item["animations"])
    register_path = OUT / "asset-register.json"
    register_path.write_text(json.dumps(register, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"GRAB3D REGISTER: {register_path.relative_to(ROOT)} ({len(register)} assets)")
    print(f"GRAB3D RIGGED DINOSAUR CANDIDATES WITH SKIN+ANIMATION: {rigged_count}")
    print("GRAB3D DOWNLOAD AND GLB VALIDATION PASSED")


if __name__ == "__main__":
    main()
