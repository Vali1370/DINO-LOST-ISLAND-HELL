#!/usr/bin/env python3
"""Downscale oversized mobile PBR JPEG maps; retain originals if a map cannot be safely re-encoded."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MATERIALS = ROOT / "assets/materials"
MAX_EDGE = 2048
QUALITY = 90
total_before = 0
total_after = 0
changed = 0
scanned = 0
skipped = 0

if not MATERIALS.exists():
    print("MOBILE TEXTURE OPTIMIZATION: no materials directory; nothing to resize.")
    raise SystemExit(0)

for path in sorted(MATERIALS.rglob("*")):
    if not path.is_file() or path.suffix.lower() not in {".jpg", ".jpeg"}:
        continue
    scanned += 1
    before = path.stat().st_size
    temporary = path.with_name(path.stem + ".optimized" + path.suffix)
    try:
        with Image.open(path) as source:
            source.load()
            width, height = source.size
            if max(width, height) <= MAX_EDGE:
                print(f"KEEP MOBILE MAP: {path.relative_to(ROOT)} ({width}x{height}, {before} bytes)")
                total_before += before
                total_after += before
                continue
            scale = MAX_EDGE / max(width, height)
            size = (max(1, round(width * scale)), max(1, round(height * scale)))
            resized = source.convert("RGB").resize(size, Image.Resampling.LANCZOS)
            resized.save(temporary, format="JPEG", quality=QUALITY, optimize=True, progressive=True, subsampling=0)
        if not temporary.is_file() or temporary.stat().st_size == 0:
            raise OSError("optimizer produced an empty output file")
        with Image.open(temporary) as check:
            check.verify()
        temporary.replace(path)
        after = path.stat().st_size
        total_before += before
        total_after += after
        changed += 1
        print(f"OPTIMIZED MOBILE MAP: {path.relative_to(ROOT)} {width}x{height} -> {size[0]}x{size[1]}; {before} -> {after} bytes")
    except Exception as exc:
        skipped += 1
        if temporary.exists():
            temporary.unlink()
        total_before += before
        total_after += before
        print(f"KEEP ORIGINAL (optimization failed safely): {path.relative_to(ROOT)}: {type(exc).__name__}: {exc}")

print(f"MOBILE TEXTURE OPTIMIZATION: scanned {scanned} JPEG maps; resized {changed}; retained originals for {skipped}; {total_before} -> {total_after} bytes")
if changed == 0:
    print("No JPEG maps were safely resized; continuing with original textures.")
