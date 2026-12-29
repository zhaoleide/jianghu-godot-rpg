#!/usr/bin/env python3
"""Convert raw black-background VFX concept images into clean 512x512 RGBA HDR-ready masks."""

from __future__ import annotations

import os
import sys
import numpy as np
from PIL import Image

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "textures", "vfx")

RADIAL_FADE_NAMES = {"vfx_bagua_array", "vfx_lotus_array", "vfx_ground_cracks"}
EDGE_FADE_NAMES = {"vfx_slash_brush", "vfx_spark_streak"}


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def process_one(name: str, src_path: str, size: int = 512) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    img = Image.open(src_path).convert("RGB")
    w, h = img.size
    if w != h:
        # Center-crop to square so circular magic runes never stretch
        side = min(w, h)
        left = (w - side) // 2
        top = (h - side) // 2
        img = img.crop((left, top, left + side, top + side))
    img = img.resize((size, size), Image.Resampling.LANCZOS)

    arr = np.asarray(img, dtype=np.float32) / 255.0
    lum = np.max(arr, axis=2)
    alpha = smoothstep(0.06, 0.28, lum)

    # Slight saturation & vibrancy boost for crisp HDR Bloom separation
    rgb = np.clip(arr, 0.0, 1.0)
    gray = np.mean(rgb, axis=2, keepdims=True)
    rgb = np.clip(gray + (rgb - gray) * 1.18, 0.0, 1.0)

    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    nx = (xx + 0.5) / size * 2.0 - 1.0
    ny = (yy + 0.5) / size * 2.0 - 1.0

    if name in RADIAL_FADE_NAMES:
        r = np.sqrt(nx * nx + ny * ny)
        radial_mask = 1.0 - smoothstep(0.84, 0.99, r)
        alpha *= radial_mask
        rgb *= radial_mask[..., None]
    elif name in EDGE_FADE_NAMES:
        ex = 1.0 - smoothstep(0.82, 0.99, np.abs(nx))
        ey = 1.0 - smoothstep(0.82, 0.99, np.abs(ny))
        border_mask = ex * ey
        alpha *= border_mask
        rgb *= border_mask[..., None]

    # Zero out RGB cleanly where alpha is negligible to prevent dark halos or borders
    rgb = np.where(alpha[..., None] > 0.005, rgb, 0.0)
    rgba = np.zeros((size, size, 4), dtype=np.uint8)
    rgba[..., :3] = np.clip(rgb * 255.0, 0, 255).astype(np.uint8)
    rgba[..., 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)

    out_path = os.path.join(OUT_DIR, f"{name}.png")
    Image.fromarray(rgba, mode="RGBA").save(out_path, optimize=True)
    print(f"[VFX TEX OK] {os.path.relpath(out_path, REPO_ROOT)} ({os.path.getsize(out_path)} B)")


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: process_vfx_textures.py name=path [name=path ...]")
        return 1
    for arg in sys.argv[1:]:
        name, src = arg.split("=", 1)
        process_one(name.strip(), src.strip())
    return 0


if __name__ == "__main__":
    sys.exit(main())
