#!/usr/bin/env python3
"""
Copy and optimize all approved 《三国志幻想大陆》 Xianxia art assets into public/assets/
and extract razor-clean transparent PNG cutouts (with chroma-key floodfill + color despill)
for all female realm-evolution fighters, demoness bosses, and flying spirit swords.
"""

import os
import glob
import numpy as np
from PIL import Image
from scipy import ndimage

ART_DIR = "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/7f265763-8d8e-4c15-b552-0fd870627524"
REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PUB_ASSETS = os.path.join(REPO_ROOT, "public", "assets")


def find_latest(prefix: str) -> str:
    matches = sorted(glob.glob(os.path.join(ART_DIR, f"{prefix}_*.jpg")))
    if not matches:
        raise FileNotFoundError(f"No artifact image found matching {prefix}_*.jpg in {ART_DIR}")
    return matches[-1]


def export_jpeg(src: str, dst: str, max_w: int, quality: int = 86) -> None:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    im = Image.open(src).convert("RGB")
    im.thumbnail((max_w, max_w), Image.Resampling.LANCZOS)
    im.save(dst, format="JPEG", quality=quality, optimize=True)
    print(f"  [JPG] {os.path.relpath(dst, REPO_ROOT)} ({im.size[0]}x{im.size[1]}, {os.path.getsize(dst)//1024} KB)")


def chroma_cutout(src: str, dst: str, mode: str = "magenta", max_dim: int = 580, aggressive_green: bool = False) -> None:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    im = Image.open(src).convert("RGB")
    im.thumbnail((max_dim, max_dim), Image.Resampling.LANCZOS)
    arr = np.asarray(im, dtype=np.float32) / 255.0
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]

    if mode == "magenta":
        key_score = np.minimum(r, b) - g
        hard_bg = key_score > 0.28
        alpha = 1.0 - np.clip((key_score - 0.10) / 0.28, 0.0, 1.0)
    else:
        key_score = g - np.maximum(r, b)
        hard_bg = key_score > 0.24
        alpha = 1.0 - np.clip((key_score - 0.08) / 0.25, 0.0, 1.0)

    labeled, _ = ndimage.label(hard_bg)
    border_labels = set(np.unique(np.concatenate([
        labeled[0, :], labeled[-1, :], labeled[:, 0], labeled[:, -1]
    ]))) - {0}
    bg_connected = np.isin(labeled, list(border_labels)) | (key_score > 0.42)
    bg_zone = ndimage.binary_dilation(bg_connected, iterations=3)
    alpha = np.where(bg_zone, alpha, 1.0)
    alpha[alpha < 0.06] = 0.0

    edge = (alpha > 0.0) & (alpha < 0.99)
    out_rgb = arr.copy()
    if mode == "magenta":
        excess = np.maximum(0.0, np.minimum(r, b) - g)
        out_rgb[..., 0] = np.where(edge, np.clip(r - excess * 0.88, 0.0, 1.0), r)
        out_rgb[..., 2] = np.where(edge, np.clip(b - excess * 0.88, 0.0, 1.0), b)
    else:
        max_rb = np.maximum(r, b)
        excess = np.maximum(0.0, g - max_rb)
        out_rgb[..., 1] = np.where(edge, np.clip(g - excess * 0.92, 0.0, 1.0), g)
        if aggressive_green:
            kill = (g - max_rb > 0.11) & (g > 0.24)
            alpha = np.where(kill, np.clip(alpha - (g - max_rb) * 3.2, 0.0, 1.0), alpha)
            out_rgb[..., 1] = np.minimum(out_rgb[..., 1], np.maximum(r * 0.78, b * 0.95))

    ys, xs = np.where(alpha > 0.05)
    y0, y1 = max(0, int(ys.min()) - 6), min(arr.shape[0], int(ys.max()) + 7)
    x0, x1 = max(0, int(xs.min()) - 6), min(arr.shape[1], int(xs.max()) + 7)

    rgba = np.dstack([out_rgb, alpha])[y0:y1, x0:x1]
    res = Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), mode="RGBA")
    res.save(dst, format="PNG", optimize=True)
    print(f"  [PNG] {os.path.relpath(dst, REPO_ROOT)} ({res.size[0]}x{res.size[1]}, {os.path.getsize(dst)//1024} KB)")


def main() -> None:
    print("=== Exporting 5 Xianxia 16:9 Scenes ===")
    scenes = {
        "sect_gate.jpg": "sample_scene_sect_gate",
        "sword_terrace.jpg": "sample_scene_sword_terrace",
        "jade_town.jpg": "scene_jade_town",
        "demon_forest.jpg": "scene_demon_forest",
        "ascension_peak.jpg": "scene_ascension_peak",
    }
    for fname, pref in scenes.items():
        export_jpeg(find_latest(pref), os.path.join(PUB_ASSETS, "scenes", fname), 1440, 86)

    print("=== Exporting All-Female Luminous Portraits & Ultimate Cut-in ===")
    portraits = {
        "hero_tier1.jpg": ("v2_hero_tier1_qi", 900),
        "hero_tier2.jpg": ("v2_hero_tier2_jindan", 900),
        "hero_tier3.jpg": ("v2_hero_tier3_divine", 900),
        "hero_cutin.jpg": ("v2_hero_cutin_female", 1280),
        "su_qingli.jpg": ("v2_su_qingli_moon", 900),
        "tushan_linger.jpg": ("sgzh_tushan_linger", 900),
        "nishang.jpg": ("v2_npc_nishang", 900),
        "boss_moli.jpg": ("v2_boss_moli_empress", 900),
    }
    for fname, (pref, max_w) in portraits.items():
        export_jpeg(find_latest(pref), os.path.join(PUB_ASSETS, "portraits", fname), max_w, 88)

    print("=== Extracting Chroma-Key Transparent Fighters & Flying Sword ===")
    fighters = [
        ("hero_t1_idle.png", "fighter_yunzhao_t1_idle", "magenta", 560, False),
        ("hero_t1_slash.png", "fighter_yunzhao_t1_slash", "magenta", 560, False),
        ("hero_t2_idle.png", "fighter_yunzhao_t2_idle", "magenta", 560, False),
        ("hero_t2_slash.png", "fighter_yunzhao_t2_slash", "magenta", 560, False),
        ("hero_t3_idle.png", "fighter_yunzhao_t3_idle", "magenta", 580, False),
        ("hero_t3_slash.png", "fighter_yunzhao_t3_slash", "magenta", 580, False),
        ("boss_moli.png", "fighter_boss_moli", "green", 600, True),
        ("enemy_fox.png", "fighter_enemy_fox", "green", 560, True),
        ("enemy_spider.png", "fighter_enemy_spider", "green", 560, True),
        ("enemy_witch.png", "fighter_enemy_witch", "green", 560, True),
        ("flying_sword.png", "spike_flying_sword", "magenta", 300, False),
    ]
    for fname, pref, mode, dim, agg in fighters:
        chroma_cutout(find_latest(pref), os.path.join(PUB_ASSETS, "fighters", fname), mode, dim, agg)

    print("=== Exporting 9 Spell Card Illustrations ===")
    cards = {
        "card_myriad_swords.jpg": "sample_card_myriad_swords",
        "card_sword_slash.jpg": "card_sword_slash_v2",
        "card_sword_lotus.jpg": "card_sword_lotus",
        "card_thunder_palm.jpg": "card_thunder_palm",
        "card_thunder_nine.jpg": "card_thunder_nine",
        "card_flame_talisman.jpg": "card_flame_talisman",
        "card_flame_samadhi.jpg": "card_flame_samadhi",
        "card_shield_bagua.jpg": "card_shield_bagua",
        "card_heal_elixir.jpg": "card_heal_elixir",
    }
    for fname, pref in cards.items():
        export_jpeg(find_latest(pref), os.path.join(PUB_ASSETS, "cards", fname), 640, 85)

    print("ALL 33 ART ASSETS EXPORTED SUCCESSFULLY!")


if __name__ == "__main__":
    main()
