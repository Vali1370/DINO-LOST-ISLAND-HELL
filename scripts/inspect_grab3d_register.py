#!/usr/bin/env python3
"""Audit the Grab3D download register before Godot imports the assets."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REGISTER = ROOT / "assets/third_party/grab3d/asset-register.json"


def main() -> None:
    if not REGISTER.is_file():
        raise SystemExit("Grab3D asset register is missing")
    records = json.loads(REGISTER.read_text(encoding="utf-8"))
    if not isinstance(records, list) or not records:
        raise SystemExit("Grab3D asset register is empty or invalid")

    static_count = 0
    rigged_count = 0
    for item in records:
        if item.get("license") != "CC0-1.0":
            raise SystemExit(f"{item.get('slug')}: asset is not explicitly CC0-1.0")
        relative = Path(item.get("path", ""))
        if relative.is_absolute() or ".." in relative.parts:
            raise SystemExit(f"{item.get('slug')}: unsafe asset path in register")
        asset = ROOT / relative
        if not asset.is_file() or asset.stat().st_size != int(item.get("bytes", -1)):
            raise SystemExit(f"{item.get('slug')}: downloaded GLB is missing or size-mismatched")

        if item.get("role") == "rigged_dinosaur_candidate":
            if int(item.get("skins", 0)) < 1 or not item.get("animations"):
                raise SystemExit(
                    f"{item.get('slug')}: rigged candidate lacks a skin or animation clips; "
                    "do not promote it into gameplay."
                )
            rigged_count += 1
            print(
                f"RIGGED CANDIDATE VERIFIED: {item['slug']} | "
                f"skins={item['skins']} | clips={', '.join(item['animations'])}"
            )
        elif item.get("role") == "static_dinosaur_reference":
            static_count += 1
            print(
                f"STATIC SHOWCASE VERIFIED: {item['slug']} | "
                f"{item.get('triangles')} triangles | {item.get('bytes')} bytes"
            )
        else:
            raise SystemExit(f"{item.get('slug')}: unknown Grab3D asset role {item.get('role')!r}")

    print(
        f"GRAB3D REGISTER AUDIT PASSED: {static_count} static models; "
        f"{rigged_count} rigged dinosaur candidates."
    )


if __name__ == "__main__":
    main()
