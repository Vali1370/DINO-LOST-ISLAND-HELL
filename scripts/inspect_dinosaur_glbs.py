#!/usr/bin/env python3
"""Validate the higher-detail animated dinosaur GLBs used by campaign stages."""
from __future__ import annotations
import json
import struct
from pathlib import Path

ROOT = Path("assets/dinosaurs/showcase")
MODELS = [
    "tyrannosaurus-rex", "triceratops", "stegosaurus",
    "brachiosaurus", "ankylosaurus", "parasaurolophus",
]
for name in MODELS:
    path = ROOT / f"{name}.glb"
    data = path.read_bytes()
    if len(data) < 20 or data[:4] != b"glTF":
        raise SystemExit(f"{name}: invalid GLB header")
    version, declared = struct.unpack_from("<II", data, 4)
    if version != 2 or declared != len(data):
        raise SystemExit(f"{name}: invalid GLB version or declared file size")
    offset = 12
    doc = None
    while offset + 8 <= len(data):
        length, kind = struct.unpack_from("<II", data, offset)
        offset += 8
        chunk = data[offset:offset + length]
        offset += length
        if kind == 0x4E4F534A:
            doc = json.loads(chunk.rstrip(b" \\x00").decode("utf-8"))
            break
    if doc is None:
        raise SystemExit(f"{name}: missing JSON chunk")
    accessors = doc.get("accessors", [])
    vertices = 0
    for mesh in doc.get("meshes", []):
        for primitive in mesh.get("primitives", []):
            accessor_index = primitive.get("attributes", {}).get("POSITION")
            if accessor_index is not None and accessor_index < len(accessors):
                vertices += int(accessors[accessor_index].get("count", 0))
    animations = [a.get("name", "") for a in doc.get("animations", [])]
    if vertices < 3000:
        raise SystemExit(f"{name}: suspiciously low geometry detail ({vertices} vertices)")
    if not animations:
        raise SystemExit(f"{name}: no embedded animation clips")
    print(f"SHOWCASE DINO: {name}; {vertices} vertices; {len(animations)} clips: {', '.join(animations)}; {len(data)} bytes")
print("SHOWCASE DINOSAUR ASSET VALIDATION PASSED")
