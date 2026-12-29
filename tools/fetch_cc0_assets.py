#!/usr/bin/env python3
"""Fetch verified CC0 3D models (Quaternius) and sky HDRI (Poly Haven) into /tmp/cc0_staging."""

from __future__ import annotations

import json
import os
import sys
import urllib.parse
import urllib.request

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STAGING_ROOT = "/tmp/cc0_staging"
HDRI_DEST = os.path.join(REPO_ROOT, "assets", "textures", "sky_xuanbo_puresky_1k.hdr")

HEADERS = {"User-Agent": "JianghuRPGAssetFetcher/1.0"}

POLYHAVEN_HDRI_URL = (
    "https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/1k/"
    "kloofendal_48d_partly_cloudy_puresky_1k.hdr"
)

NATURE_BASE = (
    "https://raw.githubusercontent.com/tilakpatell/tilakverse-assets/main/"
    "quaternius/stylized-nature-megakit/glTF/"
)
NATURE_MODELS = [
    "CherryBlossom_1.gltf",
    "CherryBlossom_3.gltf",
    "CommonTree_1.gltf",
    "CommonTree_3.gltf",
    "GiantPine_1.gltf",
    "TwistedTree_1.gltf",
    "Rock_Big_1.gltf",
    "Rock_Medium_1.gltf",
    "Rock_Medium_3.gltf",
    "Bush_Common_Flowers.gltf",
    "Bush_Large_Flowers.gltf",
    "Fern_1.gltf",
    "Grass_Common_Short.gltf",
    "Grass_Common_Tall.gltf",
    "Flower_1_Group.gltf",
    "Flower_3_Group.gltf",
    "Petal_1.gltf",
]

QUATERNIUS_GLB_BASE = (
    "https://raw.githubusercontent.com/trebeljahr/quaternius-showcase/main/public/glb/"
)
GLB_DOWNLOADS: dict[str, list[str]] = {
    "chars": [
        "modular_men/Adventurer.glb",
        "modular_men/King.glb",
        "modular_men/Farmer.glb",
        "modular_women/Medieval.glb",
        "single_knight_pack/KnightCharacter.glb",
    ],
    "monsters": [
        "easy_enemies_pack/Frog.glb",
        "animals_pack/Wolf.glb",
        "animals_pack/Bull.glb",
    ],
    "weapons": [
        "single_knight_pack/Katana.glb",
        "medieval_weapons_pack/Sword_Golden.glb",
        "medieval_weapons_pack/Spear.glb",
        "medieval_weapons_pack/Bow_Golden.glb",
        "medieval_weapons_pack/Axe_Double.glb",
        "medieval_village_pack/Barrel.glb",
        "medieval_village_pack/Crate.glb",
        "medieval_village_pack/MarketStand_1.glb",
        "medieval_village_pack/Bonfire_Lit.glb",
    ],
}


def download_file(url: str, dest: str, min_bytes: int = 500) -> int:
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    if os.path.exists(dest) and os.path.getsize(dest) >= min_bytes:
        with open(dest, "rb") as fh:
            head = fh.read(128)
        if not head.startswith(b"<!DOCTYPE") and not head.startswith(b"version https://git-lfs"):
            return os.path.getsize(dest)
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=45) as resp:
        data = resp.read()
    if len(data) < min_bytes:
        raise RuntimeError(f"File too small ({len(data)} B): {url}")
    head = data[:128]
    if head.lstrip().startswith(b"<!DOCTYPE") or head.lstrip().startswith(b"<html"):
        raise RuntimeError(f"Got HTML instead of binary asset: {url}")
    if head.startswith(b"version https://git-lfs"):
        raise RuntimeError(f"Got Git LFS pointer instead of binary asset: {url}")
    with open(dest, "wb") as fh:
        fh.write(data)
    return len(data)


def fetch_nature() -> None:
    nature_dir = os.path.join(STAGING_ROOT, "nature")
    os.makedirs(nature_dir, exist_ok=True)
    referenced: set[str] = set()
    for gltf_name in NATURE_MODELS:
        url = NATURE_BASE + urllib.parse.quote(gltf_name)
        dest = os.path.join(nature_dir, gltf_name)
        sz = download_file(url, dest, min_bytes=500)
        print(f"[NATURE GLTF] {gltf_name} ({sz} B)")
        with open(dest, "r", encoding="utf-8") as fh:
            gltf = json.load(fh)
        for buf in gltf.get("buffers", []):
            uri = buf.get("uri", "")
            if uri and not uri.startswith("data:"):
                referenced.add(uri)
        for img in gltf.get("images", []):
            uri = img.get("uri", "")
            if uri and not uri.startswith("data:"):
                referenced.add(uri)

    for rel_uri in sorted(referenced):
        decoded = urllib.parse.unquote(rel_uri)
        # Preserve relative path inside nature_dir so Blender resolves uri properly
        url = NATURE_BASE + "/".join(urllib.parse.quote(p) for p in decoded.split("/"))
        dest = os.path.join(nature_dir, decoded)
        sz = download_file(url, dest, min_bytes=500)
        print(f"[NATURE DEP]  {decoded} ({sz} B)")


def fetch_glbs() -> None:
    for group, rel_paths in GLB_DOWNLOADS.items():
        group_dir = os.path.join(STAGING_ROOT, group)
        os.makedirs(group_dir, exist_ok=True)
        for rel in rel_paths:
            filename = os.path.basename(rel)
            url = QUATERNIUS_GLB_BASE + "/".join(urllib.parse.quote(p) for p in rel.split("/"))
            dest = os.path.join(group_dir, filename)
            sz = download_file(url, dest, min_bytes=1024)
            print(f"[{group.upper():8s}] {filename} ({sz} B)")


def main() -> int:
    os.makedirs(STAGING_ROOT, exist_ok=True)
    hdri_sz = download_file(POLYHAVEN_HDRI_URL, HDRI_DEST, min_bytes=50_000)
    print(f"[HDRI OK] {os.path.relpath(HDRI_DEST, REPO_ROOT)} ({hdri_sz} B)")
    fetch_nature()
    fetch_glbs()
    print("[DONE] All CC0 assets fetched and validated.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
