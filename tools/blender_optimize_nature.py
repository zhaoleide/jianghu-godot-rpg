#!/usr/bin/env python3
"""Optimize Quaternius Stylized Nature MegaKit assets into compact self-contained .glb files."""

from __future__ import annotations

import os
from PIL import Image
import bpy

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STAGING_NATURE = "/tmp/cc0_staging/nature"
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "nature")

ASSET_MAP = [
    ("CherryBlossom_1.gltf", "tree_peach_1.glb", True),
    ("CherryBlossom_3.gltf", "tree_peach_2.glb", True),
    ("CommonTree_1.gltf", "tree_green_1.glb", True),
    ("CommonTree_3.gltf", "tree_green_2.glb", True),
    ("GiantPine_1.gltf", "tree_pine_1.glb", True),
    ("TwistedTree_1.gltf", "tree_twisted_1.glb", True),
    ("Rock_Big_1.gltf", "rock_big_1.glb", False),
    ("Rock_Medium_1.gltf", "rock_med_1.glb", False),
    ("Rock_Medium_3.gltf", "rock_med_2.glb", False),
    ("Bush_Common_Flowers.gltf", "bush_flower_1.glb", True),
    ("Bush_Large_Flowers.gltf", "bush_flower_2.glb", True),
    ("Fern_1.gltf", "fern_1.glb", True),
    ("Grass_Common_Short.gltf", "grass_short.glb", True),
    ("Grass_Common_Tall.gltf", "grass_tall.glb", True),
    ("Flower_1_Group.gltf", "flower_1.glb", True),
    ("Flower_3_Group.gltf", "flower_2.glb", True),
    ("Petal_1.gltf", "petal_1.glb", True),
]


def downscale_staging_textures() -> None:
    import numpy as np
    for fn in os.listdir(STAGING_NATURE):
        if not fn.lower().endswith(".png"):
            continue
        p = os.path.join(STAGING_NATURE, fn)
        max_dim = 512
        if "normal" in fn.lower():
            max_dim = 512
        img = Image.open(p)
        changed = False
        if max(img.size) > max_dim:
            img.thumbnail((max_dim, max_dim), Image.Resampling.LANCZOS)
            changed = True
        if "cherryblossom" in fn.lower():
            rgba = np.asarray(img.convert("RGBA"), dtype=np.float32)
            alpha_mask = rgba[..., 3] > 32
            if alpha_mask.any():
                mean_r = float(rgba[..., 0][alpha_mask].mean())
                mean_g = float(rgba[..., 1][alpha_mask].mean())
                if mean_r <= mean_g * 1.18:
                    # Warm rosy sakura-pink remap (preserve alpha silhouette cleanly)
                    r, g, b, a = rgba[..., 0], rgba[..., 1], rgba[..., 2], rgba[..., 3]
                    lum = (0.35 * r + 0.30 * g + 0.35 * b) / 255.0
                    rgba[..., 0] = np.clip((0.88 + 0.14 * lum) * 255.0, 0, 255)
                    rgba[..., 1] = np.clip((0.46 + 0.42 * lum) * 255.0, 0, 255)
                    rgba[..., 2] = np.clip((0.60 + 0.30 * lum) * 255.0, 0, 255)
                    rgba[..., 3] = a
                    img = Image.fromarray(rgba.astype(np.uint8), mode="RGBA")
                    changed = True
                    print(f"[SAKURA TINT] {fn}")
        if changed:
            img.save(p, optimize=True)
            print(f"[RESIZED] {fn} -> {img.size}")


def boost_foliage_materials(is_foliage: bool) -> None:
    for mat in bpy.data.materials:
        mat.use_backface_culling = False
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        mname = mat.name.lower()
        is_cutout = is_foliage and any(k in mname for k in ("leaf", "leaves", "flower", "grass", "petal", "fern", "bush"))
        if is_cutout:
            mat.blend_method = "CLIP"
            mat.alpha_threshold = 0.42
            if bsdf and "Base Color" in bsdf.inputs:
                inp = bsdf.inputs["Base Color"]
                if inp.is_linked:
                    src_socket = inp.links[0].from_socket
                    hsv = nt.nodes.new("ShaderNodeHueSaturation")
                    hsv.inputs["Saturation"].default_value = 1.12
                    hsv.inputs["Value"].default_value = 1.08
                    nt.links.new(src_socket, hsv.inputs["Color"])
                    nt.links.new(hsv.outputs["Color"], inp)
                else:
                    # Fallback brighten
                    c = list(inp.default_value)
                    inp.default_value = (min(1.0, c[0] * 1.08), min(1.0, c[1] * 1.08), min(1.0, c[2] * 1.08), c[3])
            if bsdf and "Roughness" in bsdf.inputs:
                bsdf.inputs["Roughness"].default_value = 0.78
        elif bsdf:
            if "Roughness" in bsdf.inputs:
                bsdf.inputs["Roughness"].default_value = 0.86 if "rock" in mname else 0.80


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    downscale_staging_textures()
    for src_name, dst_name, is_foliage in ASSET_MAP:
        src_path = os.path.join(STAGING_NATURE, src_name)
        dst_path = os.path.join(OUT_DIR, dst_name)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=src_path)
        boost_foliage_materials(is_foliage)
        # Ensure textures are packed cleanly inside exported GLB
        bpy.ops.export_scene.gltf(
            filepath=dst_path,
            export_format="GLB",
            export_texcoords=True,
            export_normals=True,
            export_materials="EXPORT",
            export_yup=True,
        )
        print(f"[NATURE OK] {dst_name} ({os.path.getsize(dst_path)} B)")
    print("[DONE] All 17 nature assets optimized and exported.")


if __name__ == "__main__":
    main()
