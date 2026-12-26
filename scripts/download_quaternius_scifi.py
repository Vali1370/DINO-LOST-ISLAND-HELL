#!/usr/bin/env python3
"""Download only the selected official Quaternius Modular Sci-Fi MegaKit assets (CC0)."""
from __future__ import annotations

import json
import tempfile
import urllib.request
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/third_party/quaternius/modular_scifi"
URL = "https://store.godotengine.org/asset/quaternius/modular-sci-fi-megakit/download/143/"
USER_AGENT = "DINO-LOST-ISLAND-HELL/1.0 (Godot 4.3 asset importer)"
SELECTED_MODELS = {
    "Door_Frame_SquareTall.fbx",
    "Prop_Computer.fbx",
    "Prop_Light_Wide.fbx",
    "Prop_AccessPoint.fbx",
    "Column_Pipes.fbx",
    "Prop_Fan_Small.fbx",
}
IMAGE_SUFFIXES = {".png", ".jpg", ".jpeg", ".tga", ".webp", ".bmp", ".dds", ".exr", ".hdr"}


def safe_extract_member(zf: zipfile.ZipFile, info: zipfile.ZipInfo, destination: Path) -> None:
    member = PurePosixPath(info.filename)
    if member.is_absolute() or ".." in member.parts:
        raise RuntimeError(f"Unsafe Quaternius archive path rejected: {info.filename}")
    target = destination.joinpath(*member.parts)
    target.parent.mkdir(parents=True, exist_ok=True)
    with zf.open(info) as source, target.open("wb") as output:
        output.write(source.read())


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    archive = Path(tempfile.gettempdir()) / "quaternius_modular_scifi_megakit.zip"
    request = urllib.request.Request(URL, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=180) as response:
        payload = response.read()
        final_url = response.geturl()
    if len(payload) < 10_000_000:
        raise RuntimeError(f"Quaternius archive is unexpectedly small: {len(payload)} bytes ({final_url})")
    archive.write_bytes(payload)
    if not zipfile.is_zipfile(archive):
        raise RuntimeError(f"Quaternius download is not a ZIP archive: {final_url}")

    all_model_paths: list[str] = []
    selected_infos: list[zipfile.ZipInfo] = []
    texture_infos: list[zipfile.ZipInfo] = []
    with zipfile.ZipFile(archive) as zf:
        for info in zf.infolist():
            member = PurePosixPath(info.filename)
            if member.is_absolute() or ".." in member.parts:
                raise RuntimeError(f"Unsafe Quaternius archive path rejected: {info.filename}")
            if info.is_dir():
                continue
            suffix = member.suffix.lower()
            if suffix in {".glb", ".gltf", ".fbx", ".obj"}:
                all_model_paths.append(member.as_posix())
            if member.name in SELECTED_MODELS and "FBX (Unity)" in member.parts:
                selected_infos.append(info)
            if suffix in IMAGE_SUFFIXES and "Modular SciFi MegaKit[Standard]" in member.parts:
                texture_infos.append(info)

        selected_names = {PurePosixPath(info.filename).name for info in selected_infos}
        missing = sorted(SELECTED_MODELS - selected_names)
        if missing:
            raise RuntimeError("Required Quaternius CC0 models were not found: " + ", ".join(missing))

        for info in selected_infos:
            safe_extract_member(zf, info, OUT)
        for info in texture_infos:
            safe_extract_member(zf, info, OUT)

    register = {
        "name": "Quaternius Modular Sci-Fi MegaKit",
        "source": "https://quaternius.com/packs/modularscifimegakit",
        "download": final_url,
        "license": "CC0-1.0",
        "catalog_model_file_count": len(all_model_paths),
        "selected_models": sorted(info.filename for info in selected_infos),
        "included_texture_file_count": len(texture_infos),
    }
    (OUT / "asset-register.json").write_text(json.dumps(register, indent=2) + "\\n", encoding="utf-8")
    (OUT / "LICENSE.txt").write_text(
        "Quaternius Modular Sci-Fi MegaKit; CC0 1.0 Universal.\\n"
        "Source: https://quaternius.com/packs/modularscifimegakit\\n"
        "Free standard edition downloaded from the Godot Asset Store.\\n",
        encoding="utf-8",
    )
    archive.unlink(missing_ok=True)
    print(
        f"QUATERNIUS MODULAR SCI-FI CC0: catalog={len(all_model_paths)} model files; "
        f"included={len(selected_infos)} selected FBX models + {len(texture_infos)} texture files; "
        f"archive={len(payload)} bytes"
    )
    for info in selected_infos:
        print(f"QUATERNIUS INCLUDED MODEL: {info.filename}")
    for info in texture_infos:
        print(f"QUATERNIUS INCLUDED TEXTURE: {info.filename}")


if __name__ == "__main__":
    main()
