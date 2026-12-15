#!/usr/bin/env python3
"""Inspect a binary glTF character without third-party dependencies."""
from __future__ import annotations
import json
import struct
from pathlib import Path

path = Path("assets/characters/player.glb")
data = path.read_bytes()
if len(data) < 20 or data[:4] != b"glTF":
    raise SystemExit("Selected player model is not a valid GLB")
version, total_length = struct.unpack_from("<II", data, 4)
if version != 2 or total_length != len(data):
    raise SystemExit(f"Unexpected GLB header: version={version}, declared={total_length}, actual={len(data)}")
offset = 12
document = None
while offset + 8 <= len(data):
    chunk_length, chunk_type = struct.unpack_from("<II", data, offset)
    offset += 8
    chunk = data[offset:offset + chunk_length]
    offset += chunk_length
    if chunk_type == 0x4E4F534A:
        document = json.loads(chunk.decode("utf-8").rstrip(" \\t\\r\\n\\0"))
        break
if document is None:
    raise SystemExit("GLB JSON chunk is missing")
nodes = document.get("nodes", [])
skins = document.get("skins", [])
animations = document.get("animations", [])
print(f"GLB version: {version}; bytes: {len(data)}")
print("Animation clips: " + ", ".join(a.get("name", "<unnamed>") for a in animations))
print("Skin names: " + ", ".join(s.get("name", "<unnamed>") for s in skins))
for skin in skins:
    joint_names = [nodes[i].get("name", f"node_{i}") for i in skin.get("joints", []) if i < len(nodes)]
    print("Skeleton joints: " + ", ".join(joint_names))
for index, node in enumerate(nodes):
    name = node.get("name", "")
    if any(token in name.lower() for token in ("hand", "wrist", "arm", "shoulder", "spine", "hips")):
        print(f"Rig node [{index}]: {name}")
if not skins or not animations:
    raise SystemExit("Player GLB must contain a skinned rig and embedded animation clips")
required = {"idle", "walk", "run"}
available = {a.get("name", "").strip().lower() for a in animations}
missing = required - available
if missing:
    raise SystemExit("Player GLB is missing required clips: " + ", ".join(sorted(missing)))
