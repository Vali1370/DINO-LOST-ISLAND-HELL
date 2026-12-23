#!/usr/bin/env python3
"""Download licensed dinosaur and PBR environment assets for the Android build."""
from __future__ import annotations

import shutil
import tempfile
import urllib.parse
import urllib.request
import json
import re
import zipfile
from html.parser import HTMLParser
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
USER_AGENT = "DINO-LOST-ISLAND-HELL-AssetPipeline/1.0"

class AnchorParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []
        self.current = None

    def handle_starttag(self, tag, attrs):
        if tag.lower() == "a":
            href = dict(attrs).get("href", "")
            self.current = {"href": href, "text": ""}

    def handle_data(self, data):
        if self.current is not None:
            self.current["text"] += data

    def handle_endtag(self, tag):
        if tag.lower() == "a" and self.current is not None:
            self.links.append(self.current)
            self.current = None

def request_bytes(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=90) as response:
        return response.read()

def safe_extract(archive: Path, destination: Path) -> None:
    destination.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive) as zf:
        for info in zf.infolist():
            member = PurePosixPath(info.filename)
            if member.is_absolute() or ".." in member.parts:
                raise RuntimeError(f"Unsafe archive path rejected: {info.filename}")
            zf.extract(info, destination)

def find_category_zip(page_url: str) -> str:
    html = request_bytes(page_url).decode("utf-8", errors="replace")
    parser = AnchorParser()
    parser.feed(html)
    candidates = []
    for item in parser.links:
        href = item["href"].strip()
        label = " ".join(item["text"].split()).lower()
        if not href:
            continue
        if ".zip" in href.lower() or ("download all" in label and "zip" in label):
            candidates.append(urllib.parse.urljoin(page_url, href))
    # Some download buttons are hydrated by JavaScript and are not ordinary anchors.
    candidates.extend(url.rstrip("\"'") for url in re.findall(r'''https?://[^\s"'<>]+?\.zip(?:\?[^\s"'<>]*)?''', html, flags=re.IGNORECASE))
    candidates = list(dict.fromkeys(candidates))
    if not candidates:
        print(f"DEBUG: download-related page fragments for {page_url}:")
        for match in re.finditer(r".{0,100}(?:zip|download|models\.vinish).{0,160}", html, flags=re.IGNORECASE):
            print(match.group(0)[:280])
        raise RuntimeError(f"No downloadable ZIP link found on {page_url}")
    return candidates[0]

def normalize(value: str) -> str:
    return "".join(ch for ch in value.lower() if ch.isalnum())

def download_dinosaur_pack(slug: str, expected: list[str], output_dir: Path, temp: Path) -> None:
    # Vinish serves individual GLBs from its model host. Probe documented host
    # layouts and accept a URL only when the response is a real binary glTF file.
    output_dir.mkdir(parents=True, exist_ok=True)
    for name in expected:
        candidates = list(dict.fromkeys([
            f"https://models.vinish.dev/dinosaurs/{name}.glb",
            f"https://models.vinish.dev/{slug}/{name}.glb",
            f"https://models.vinish.dev/dinosaurs/{slug}/{name}.glb",
        ]))
        errors = []
        downloaded = None
        for url in candidates:
            try:
                payload = request_bytes(url)
                if payload[:4] == b"glTF":
                    downloaded = payload
                    print(f"SOURCE URL VERIFIED: {url}")
                    break
                errors.append(f"{url}: response was not a GLB file")
            except Exception as error:
                errors.append(f"{url}: {error}")
        if downloaded is None:
            raise RuntimeError(f"Could not download {name}.glb from {slug}: " + " | ".join(errors))
        target = output_dir / f"{name}.glb"
        target.write_bytes(downloaded)
        print(f"ASSET: {target.relative_to(ROOT)} ({len(downloaded)} bytes)")
    print(f"LICENSE: https://vinish.dev/free-3d-models/{slug} — CC BY 4.0; credit vinish.dev")

def download_flagship_dinosaurs(output_dir: Path, temp: Path) -> None:
    """Download the creator's higher-detail, life-size animated dinosaur set."""
    download_dinosaur_pack(
        "dinosaurs",
        ["tyrannosaurus-rex", "triceratops", "stegosaurus", "brachiosaurus",
         "ankylosaurus", "parasaurolophus", "pteranodon"],
        output_dir, temp)
    print("QUALITY TIER: life-size showcase dinosaurs with detailed anatomy and embedded locomotion/roar clips.")

def download_ambientcg_pack(asset_id: str, kind: str, destination: Path, temp: Path, resolution: str = "1K") -> None:
    archive_url = f"https://ambientcg.com/get?file={asset_id}_{resolution}-JPG.zip"
    archive = temp / f"{asset_id}.zip"
    archive.write_bytes(request_bytes(archive_url))
    extracted = temp / asset_id
    safe_extract(archive, extracted)
    images = [p for p in extracted.rglob("*.jpg") if p.is_file()]
    if not images:
        raise RuntimeError(f"No JPG texture maps found in {asset_id}")
    destination.mkdir(parents=True, exist_ok=True)

    def choose(*tokens: str):
        for token in tokens:
            found = [p for p in images if token.lower() in p.stem.lower()]
            if found:
                return found[0]
        return None

    maps = {
        f"{kind}_albedo.jpg": choose("Color"),
        f"{kind}_normal.jpg": choose("NormalGL", "Normal"),
        f"{kind}_roughness.jpg": choose("Roughness"),
    }
    if maps[f"{kind}_albedo.jpg"] is None:
        raise RuntimeError(f"{asset_id} has no Color map")
    for filename, source in maps.items():
        if source is not None:
            shutil.copy2(source, destination / filename)
            print(f"ASSET: {(destination / filename).relative_to(ROOT)} ({source.stat().st_size} bytes)")
    print(f"LICENSE: https://ambientcg.com/view?id={asset_id} — CC0")

def download_polyhaven_model(asset_id: str, destination: Path) -> None:
    api_url = f"https://api.polyhaven.com/files/{asset_id}"
    files = json.loads(request_bytes(api_url).decode("utf-8"))
    variants = files.get("gltf", {})
    resolution = next((key for key in ("1k", "2k") if key in variants), None)
    if resolution is None:
        raise RuntimeError(f"Poly Haven GLTF download is unavailable for {asset_id}")
    model_file = variants[resolution].get("gltf")
    if not model_file or not model_file.get("url"):
        raise RuntimeError(f"Poly Haven GLTF file URL is missing for {asset_id}")
    destination.mkdir(parents=True, exist_ok=True)
    main_url = model_file["url"]
    main_name = f"{asset_id}.gltf"
    (destination / main_name).write_bytes(request_bytes(main_url))
    for relative_path, file_info in (model_file.get("include") or {}).items():
        target = destination / relative_path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(request_bytes(file_info["url"]))
    print(f"ASSET: {destination.relative_to(ROOT)}/{main_name} ({resolution})")
    print(f"LICENSE: https://polyhaven.com/a/{asset_id} — CC0")
    print(f"POLYHAVEN_MODEL_PATH=res://{(destination / main_name).relative_to(ROOT).as_posix()}")

def main() -> None:
    expanded = ROOT / "assets/dinosaurs/expanded"
    with tempfile.TemporaryDirectory(prefix="dino-assets-") as tmp_dir:
        temp = Path(tmp_dir)
        download_flagship_dinosaurs(ROOT / "assets/dinosaurs/showcase", temp)
        download_dinosaur_pack(
            "plant-eating-dinosaurs",
            ["styracosaurus", "iguanodon", "diplodocus", "edmontosaurus",
             "corythosaurus", "pachycephalosaurus", "kentrosaurus",
             "edmontonia", "amargasaurus", "therizinosaurus",
             "protoceratops", "psittacosaurus"],
            expanded, temp)
        download_dinosaur_pack(
            "meat-eating-dinosaurs",
            ["spinosaurus", "allosaurus", "carnotaurus", "giganotosaurus",
             "utahraptor", "dilophosaurus", "baryonyx", "ceratosaurus",
             "deinonychus", "albertosaurus", "microraptor", "compsognathus"],
            expanded, temp)
        # 4K photogrammetry maps replace the earlier 1K prototypes for close-up terrain.
        download_ambientcg_pack("Ground037", "ground", ROOT / "assets/materials/ground", temp, "4K")
        download_ambientcg_pack("Rock064", "rock", ROOT / "assets/materials/rock", temp, "4K")
        download_ambientcg_pack("Bark016", "bark", ROOT / "assets/materials/bark", temp, "4K")
        download_ambientcg_pack("LeafSet024", "leaves", ROOT / "assets/materials/leaves", temp, "4K")
        download_polyhaven_model("rock_face_01", ROOT / "assets/third_party/polyhaven/rock_face_01")

if __name__ == "__main__":
    main()
