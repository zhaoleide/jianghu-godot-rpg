#!/usr/bin/env python3
"""Process AI-generated hand-painted textures into seamless PNGs + normal maps,
paint crisp lantern/banner/weapon textures, and export T-Pose concept sheets."""

from __future__ import annotations

import glob
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARTIFACT_DIR = "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/7f265763-8d8e-4c15-b552-0fd870627524"
TEX_OUT = os.path.join(REPO_ROOT, "assets", "textures")
TPOSE_OUT = os.path.join(REPO_ROOT, "docs", "art", "tpose")


def find_latest_artifact(prefix: str) -> str | None:
    matches = sorted(glob.glob(os.path.join(ARTIFACT_DIR, f"{prefix}_*.jpg")))
    if not matches:
        matches = sorted(glob.glob(os.path.join(ARTIFACT_DIR, f"{prefix}_*.png")))
    return matches[-1] if matches else None


def make_seamless_crossfade(arr: np.ndarray, border_frac: float = 0.14) -> np.ndarray:
    """Gentle toroidal edge cross-blend to remove minor tile seams while preserving art."""
    h, w, c = arr.shape
    out = arr.astype(np.float32)
    shifted = np.roll(np.roll(out, h // 2, axis=0), w // 2, axis=1)

    bx = max(4, int(w * border_frac))
    by = max(4, int(h * border_frac))

    wx = np.ones(w, dtype=np.float32)
    ramp_x = np.linspace(0.0, 1.0, bx, dtype=np.float32)
    wx[:bx] = ramp_x
    wx[-bx:] = ramp_x[::-1]

    wy = np.ones(h, dtype=np.float32)
    ramp_y = np.linspace(0.0, 1.0, by, dtype=np.float32)
    wy[:by] = ramp_y
    wy[-by:] = ramp_y[::-1]

    mask = np.minimum(wy[:, None], wx[None, :])
    mask = mask * mask * (3.0 - 2.0 * mask)
    blended = out * mask[:, :, None] + shifted * (1.0 - mask[:, :, None])
    return np.clip(blended, 0, 255).astype(np.uint8)


def generate_normal_map(rgb: np.ndarray, strength: float = 2.0) -> np.ndarray:
    gray = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]) / 255.0
    # Tile-wrapped finite differences
    gx = (np.roll(gray, -1, axis=1) - np.roll(gray, 1, axis=1)) * strength
    gy = (np.roll(gray, -1, axis=0) - np.roll(gray, 1, axis=0)) * strength
    nx = -gx
    ny = -gy
    nz = np.ones_like(gray)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    out = np.stack([
        (nx / norm * 0.5 + 0.5) * 255.0,
        (ny / norm * 0.5 + 0.5) * 255.0,
        (nz / norm * 0.5 + 0.5) * 255.0,
    ], axis=-1)
    return np.clip(out, 0, 255).astype(np.uint8)


def make_lantern_texture(out_path: str) -> None:
    size = 512
    img = Image.new("RGB", (size, size), (224, 48, 36))
    draw = ImageDraw.Draw(img)
    # Warm inner glow gradient across vertical bands
    arr = np.asarray(img, dtype=np.float32)
    yy = np.linspace(0.0, 1.0, size)[:, None]
    glow = np.sin(yy * np.pi)
    arr[:, :, 0] = np.clip(188 + glow * 67, 0, 255)
    arr[:, :, 1] = np.clip(26 + glow * 105, 0, 255)
    arr[:, :, 2] = np.clip(22 + glow * 32, 0, 255)
    # Vertical silk bamboo ribs
    for rx in range(0, size, 32):
        arr[:, max(0, rx - 2):min(size, rx + 2), :] *= 0.72
    img = Image.fromarray(arr.astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(img)
    # Gold decorative rims top and bottom
    draw.rectangle([0, 0, size, 52], fill=(238, 186, 56))
    draw.rectangle([0, size - 52, size, size], fill=(238, 186, 56))
    draw.rectangle([0, 52, size, 66], fill=(140, 28, 18))
    draw.rectangle([0, size - 66, size, size - 52], fill=(140, 28, 18))
    # Decorative gold diamond medallions
    for cx in [128, 384]:
        draw.polygon([(cx, 180), (cx + 68, 256), (cx, 332), (cx - 68, 256)], fill=(252, 212, 86), outline=(140, 28, 18))
        draw.polygon([(cx, 204), (cx + 46, 256), (cx, 308), (cx - 46, 256)], fill=(224, 52, 34))
        draw.ellipse([cx - 18, 238, cx + 18, 274], fill=(255, 230, 128))
    img.save(out_path)


def make_banner_texture(out_path: str) -> None:
    w, h = 512, 512
    img = Image.new("RGB", (w, h), (26, 78, 128))
    draw = ImageDraw.Draw(img)
    # Diagonal crimson & azure guild bands
    draw.rectangle([0, 0, w, h], fill=(182, 36, 36))
    draw.rectangle([28, 28, w - 28, h - 28], fill=(26, 86, 138), outline=(244, 198, 72), width=14)
    draw.rectangle([52, 52, w - 52, h - 52], outline=(252, 224, 120), width=5)
    # Central stylized golden lotus emblem
    cx, cy = w // 2, h // 2
    draw.ellipse([cx - 108, cy - 108, cx + 108, cy + 108], outline=(248, 202, 74), width=10)
    for k in range(8):
        ang = k * np.pi / 4.0
        px = cx + int(np.cos(ang) * 76)
        py = cy + int(np.sin(ang) * 76)
        draw.ellipse([px - 22, py - 22, px + 22, py + 22], fill=(246, 194, 64))
    draw.ellipse([cx - 44, cy - 44, cx + 44, cy + 44], fill=(220, 48, 38), outline=(255, 228, 126), width=6)
    draw.ellipse([cx - 16, cy - 16, cx + 16, cy + 16], fill=(255, 240, 168))
    # Bottom tassel trim
    for x in range(18, w - 18, 24):
        draw.rectangle([x, h - 24, x + 12, h], fill=(248, 202, 74))
    img.save(out_path)


def make_weapon_steel_texture(out_path: str) -> None:
    size = 512
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / float(size)
    wave = np.sin(xx * 28.0 + np.sin(yy * 14.0) * 1.8) * 0.5 + 0.5
    sheen = np.sin(yy * 9.0) * 0.5 + 0.5
    r = np.clip(175 + wave * 36 + sheen * 28, 0, 255)
    g = np.clip(198 + wave * 32 + sheen * 24, 0, 255)
    b = np.clip(218 + wave * 28 + sheen * 18, 0, 255)
    arr = np.stack([r, g, b], axis=-1).astype(np.uint8)
    img = Image.fromarray(arr, mode="RGB").filter(ImageFilter.SMOOTH)
    draw = ImageDraw.Draw(img)
    # Bright polished central fuller highlight
    draw.rectangle([size // 2 - 18, 0, size // 2 + 18, size], fill=(238, 248, 255))
    img.save(out_path)


def main() -> None:
    os.makedirs(TEX_OUT, exist_ok=True)
    os.makedirs(TPOSE_OUT, exist_ok=True)

    tex_names = [
        "tex_grass_handpainted",
        "tex_flagstone_xuanbo",
        "tex_roof_tile_cyan",
        "tex_roof_tile_gold",
        "tex_wood_vermilion",
        "tex_plaster_wall",
    ]
    for name in tex_names:
        src = find_latest_artifact(name)
        if not src:
            print(f"[WARN] Missing artifact for {name}")
            continue
        im = Image.open(src).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
        arr = np.asarray(im, dtype=np.uint8)
        # Keep structural roof tiles/plaster grids gentle on blending
        border = 0.08 if name in ("tex_roof_tile_cyan", "tex_roof_tile_gold", "tex_plaster_wall", "tex_flagstone_xuanbo") else 0.16
        seamless = make_seamless_crossfade(arr, border_frac=border)
        out_png = os.path.join(TEX_OUT, f"{name}.png")
        Image.fromarray(seamless, mode="RGB").save(out_png)
        norm_arr = generate_normal_map(seamless, strength=2.2 if "roof" in name or "flagstone" in name else 1.5)
        Image.fromarray(norm_arr, mode="RGB").save(os.path.join(TEX_OUT, f"{name}_normal.png"))
        print(f"[OK] {name}.png + normal")

    make_lantern_texture(os.path.join(TEX_OUT, "tex_lantern_red.png"))
    make_banner_texture(os.path.join(TEX_OUT, "tex_banner_xuanbo.png"))
    make_weapon_steel_texture(os.path.join(TEX_OUT, "tex_weapon_steel.png"))
    print("[OK] accent textures generated")

    tpose_names = [
        "tpose_hero_wuxia",
        "tpose_monster_frog",
        "tpose_monster_boar",
        "tpose_monster_wolf",
        "tpose_boss_bandit",
    ]
    for name in tpose_names:
        src = find_latest_artifact(name)
        if not src:
            print(f"[SKIP] Missing T-Pose artifact for {name}")
            continue
        im = Image.open(src).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
        im.save(os.path.join(TPOSE_OUT, f"{name}.png"))
        print(f"[OK] docs/art/tpose/{name}.png")


if __name__ == "__main__":
    main()
