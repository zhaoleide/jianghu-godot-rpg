#!/usr/bin/env python3
"""Build per-face UV-mapped, embedded-texture .glb architecture and 5 classic weapons."""

from __future__ import annotations

import math
import os
import numpy as np
from PIL import Image
import pygltflib
import trimesh
from trimesh.visual.material import PBRMaterial
from trimesh.visual.texture import TextureVisuals

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(REPO_ROOT, "assets", "textures")
ARCH_OUT = os.path.join(REPO_ROOT, "assets", "models", "architecture")
WEAP_OUT = os.path.join(REPO_ROOT, "assets", "models", "weapons")


def load_tex(filename: str) -> Image.Image:
    return Image.open(os.path.join(TEX_DIR, filename)).convert("RGB")


def solid_tex(rgb: tuple[int, int, int], size: int = 32) -> Image.Image:
    arr = np.zeros((size, size, 3), dtype=np.uint8)
    arr[:, :] = rgb
    return Image.fromarray(arr, mode="RGB")


def make_mat(tex_img: Image.Image, metallic: float = 0.0, roughness: float = 0.72) -> PBRMaterial:
    return PBRMaterial(baseColorTexture=tex_img, metallicFactor=metallic, roughnessFactor=roughness)


def build_uv_box(size: tuple[float, float, float], center: tuple[float, float, float], mat: PBRMaterial, tile: tuple[float, float] = (1.0, 1.0)) -> trimesh.Trimesh:
    sx, sy, sz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    cx, cy, cz = center
    # 6 faces, each with 4 independent vertices so UVs never distort across edges
    faces_def = [
        # +Z front
        [(-sx, -sy, sz), (sx, -sy, sz), (sx, sy, sz), (-sx, sy, sz)],
        # -Z back
        [(sx, -sy, -sz), (-sx, -sy, -sz), (-sx, sy, -sz), (sx, sy, -sz)],
        # +X right
        [(sx, -sy, sz), (sx, -sy, -sz), (sx, sy, -sz), (sx, sy, sz)],
        # -X left
        [(-sx, -sy, -sz), (-sx, -sy, sz), (-sx, sy, sz), (-sx, sy, -sz)],
        # +Y top
        [(-sx, sy, sz), (sx, sy, sz), (sx, sy, -sz), (-sx, sy, -sz)],
        # -Y bottom
        [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, -sy, sz), (-sx, -sy, sz)],
    ]
    verts = []
    uvs = []
    tris = []
    tx, ty = tile
    for idx, quad in enumerate(faces_def):
        base = idx * 4
        for p in quad:
            verts.append((p[0] + cx, p[1] + cy, p[2] + cz))
        uvs.extend([(0.0, 0.0), (tx, 0.0), (tx, ty), (0.0, ty)])
        tris.append((base, base + 1, base + 2))
        tris.append((base, base + 2, base + 3))
    mesh = trimesh.Trimesh(vertices=np.array(verts, dtype=np.float64), faces=np.array(tris, dtype=np.int64), process=False)
    mesh.visual = TextureVisuals(uv=np.array(uvs, dtype=np.float64), material=mat)
    return mesh


def build_uv_cylinder(radius_bottom: float, radius_top: float, height: float, center: tuple[float, float, float], mat: PBRMaterial, segs: int = 14, tile_u: float = 2.0, tile_v: float = 1.0) -> trimesh.Trimesh:
    cx, cy, cz = center
    hy = height * 0.5
    verts = []
    uvs = []
    tris = []
    for i in range(segs):
        a0 = i * (2.0 * math.pi / segs)
        a1 = (i + 1) * (2.0 * math.pi / segs)
        u0 = (i / segs) * tile_u
        u1 = ((i + 1) / segs) * tile_u
        p00 = (math.cos(a0) * radius_bottom + cx, -hy + cy, math.sin(a0) * radius_bottom + cz)
        p10 = (math.cos(a1) * radius_bottom + cx, -hy + cy, math.sin(a1) * radius_bottom + cz)
        p11 = (math.cos(a1) * radius_top + cx, hy + cy, math.sin(a1) * radius_top + cz)
        p01 = (math.cos(a0) * radius_top + cx, hy + cy, math.sin(a0) * radius_top + cz)
        b = len(verts)
        verts.extend([p00, p10, p11, p01])
        uvs.extend([(u0, 0.0), (u1, 0.0), (u1, tile_v), (u0, tile_v)])
        tris.append((b, b + 2, b + 1))
        tris.append((b, b + 3, b + 2))
    # Caps
    bot_c = len(verts)
    verts.append((cx, -hy + cy, cz))
    uvs.append((0.5, 0.5))
    top_c = len(verts)
    verts.append((cx, hy + cy, cz))
    uvs.append((0.5, 0.5))
    for i in range(segs):
        a0 = i * (2.0 * math.pi / segs)
        a1 = (i + 1) * (2.0 * math.pi / segs)
        p0b = (math.cos(a0) * radius_bottom + cx, -hy + cy, math.sin(a0) * radius_bottom + cz)
        p1b = (math.cos(a1) * radius_bottom + cx, -hy + cy, math.sin(a1) * radius_bottom + cz)
        b1 = len(verts)
        verts.extend([p0b, p1b])
        uvs.extend([(0.2, 0.2), (0.8, 0.2)])
        tris.append((bot_c, b1, b1 + 1))
        p0t = (math.cos(a0) * radius_top + cx, hy + cy, math.sin(a0) * radius_top + cz)
        p1t = (math.cos(a1) * radius_top + cx, hy + cy, math.sin(a1) * radius_top + cz)
        t1 = len(verts)
        verts.extend([p0t, p1t])
        uvs.extend([(0.2, 0.8), (0.8, 0.8)])
        tris.append((top_c, t1 + 1, t1))
    mesh = trimesh.Trimesh(vertices=np.array(verts, dtype=np.float64), faces=np.array(tris, dtype=np.int64), process=False)
    mesh.visual = TextureVisuals(uv=np.array(uvs, dtype=np.float64), material=mat)
    return mesh


def build_curved_pagoda_roof(
    width: float,
    depth: float,
    base_y: float,
    height: float,
    eave_flare: float,
    mat: PBRMaterial,
    ridge_mat: PBRMaterial,
    tile_u: float = 4.0,
    tile_v: float = 2.0,
    ridge_ratio: float = 0.52,
) -> list[tuple[str, trimesh.Trimesh]]:
    """Build a Chinese upturned flying-eave hip-gable roof with clean slope UVs."""
    hw = width * 0.5
    hd = depth * 0.5
    rw = hw * ridge_ratio
    cols = 8
    rows = 5
    verts = []
    uvs = []
    tris = []

    def add_quad(p0, p1, p2, p3, uv0, uv1, uv2, uv3):
        b = len(verts)
        verts.extend([p0, p1, p2, p3])
        uvs.extend([uv0, uv1, uv2, uv3])
        tris.append((b, b + 1, b + 2))
        tris.append((b, b + 2, b + 3))

    def roof_pt(u_norm: float, v_norm: float, side: str) -> tuple[float, float, float]:
        # v_norm = 0 at ridge, 1 at outer eave
        sag = (1.0 - v_norm) ** 1.45
        y = base_y + sag * height
        edge_curl = abs(u_norm * 2.0 - 1.0) ** 2.2
        y += edge_curl * (v_norm ** 1.6) * eave_flare
        if side in ("front", "back"):
            half_w = rw + (hw - rw) * v_norm + edge_curl * v_norm * eave_flare * 0.45
            x = (u_norm * 2.0 - 1.0) * half_w
            z = v_norm * hd * (1.0 if side == "front" else -1.0)
        else:
            half_d = hd * v_norm
            z = (u_norm * 2.0 - 1.0) * half_d
            x = (rw + (hw - rw) * v_norm) * (1.0 if side == "right" else -1.0)
            y += (edge_curl * 0.5) * (v_norm ** 1.8) * eave_flare * 0.5
        return (x, y, z)

    for side in ("front", "back"):
        for r in range(rows):
            v0, v1 = r / rows, (r + 1) / rows
            for c in range(cols):
                u0, u1 = c / cols, (c + 1) / cols
                p00 = roof_pt(u0, v0, side)
                p10 = roof_pt(u1, v0, side)
                p11 = roof_pt(u1, v1, side)
                p01 = roof_pt(u0, v1, side)
                if side == "front":
                    add_quad(p01, p11, p10, p00, (u0 * tile_u, v1 * tile_v), (u1 * tile_u, v1 * tile_v), (u1 * tile_u, v0 * tile_v), (u0 * tile_u, v0 * tile_v))
                else:
                    add_quad(p11, p01, p00, p10, (u1 * tile_u, v1 * tile_v), (u0 * tile_u, v1 * tile_v), (u0 * tile_u, v0 * tile_v), (u1 * tile_u, v0 * tile_v))

    for side in ("right", "left"):
        for r in range(rows):
            v0, v1 = r / rows, (r + 1) / rows
            for c in range(4):
                u0, u1 = c / 4.0, (c + 1) / 4.0
                p00 = roof_pt(u0, v0, side)
                p10 = roof_pt(u1, v0, side)
                p11 = roof_pt(u1, v1, side)
                p01 = roof_pt(u0, v1, side)
                if side == "right":
                    add_quad(p11, p01, p00, p10, (u1 * tile_u * 0.5, v1 * tile_v), (u0 * tile_u * 0.5, v1 * tile_v), (u0 * tile_u * 0.5, v0 * tile_v), (u1 * tile_u * 0.5, v0 * tile_v))
                else:
                    add_quad(p01, p11, p10, p00, (u0 * tile_u * 0.5, v1 * tile_v), (u1 * tile_u * 0.5, v1 * tile_v), (u1 * tile_u * 0.5, v0 * tile_v), (u0 * tile_u * 0.5, v0 * tile_v))

    roof_mesh = trimesh.Trimesh(vertices=np.array(verts, dtype=np.float64), faces=np.array(tris, dtype=np.int64), process=False)
    roof_mesh.visual = TextureVisuals(uv=np.array(uvs, dtype=np.float64), material=mat)

    parts = [("roof_tiles", roof_mesh)]
    # Dark underside deck so roof never looks paper-thin from below
    parts.append(("roof_soffit", build_uv_box((width * 0.90, 0.24, depth * 0.90), (0.0, base_y + 0.08, 0.0), ridge_mat, (2.0, 2.0))))
    # Main top ridge beam + upturned dragon finials
    parts.append(("roof_ridge", build_uv_box((rw * 2.08, 0.36, 0.36), (0.0, base_y + height + 0.14, 0.0), ridge_mat, (3.0, 0.5))))
    for sx in (-1.0, 1.0):
        parts.append((f"finial_{int(sx)}", build_uv_box((0.32, 0.72, 0.34), (sx * (rw * 1.04), base_y + height + 0.42, 0.0), ridge_mat, (0.5, 0.5))))
    return parts


def add_parts_to_scene(scene: trimesh.Scene, parts: list[tuple[str, trimesh.Trimesh]]) -> None:
    for idx, (name, mesh) in enumerate(parts):
        scene.add_geometry(mesh, node_name=f"{name}_{idx}")


def export_and_validate(scene: trimesh.Scene, out_path: str) -> None:
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    scene.export(out_path)
    gltf = pygltflib.GLTF2().load(out_path)
    assert len(gltf.meshes) >= 1, f"No meshes in {out_path}"
    has_uv = any(p.attributes.TEXCOORD_0 is not None for m in gltf.meshes for p in m.primitives)
    assert has_uv, f"Missing TEXCOORD_0 in {out_path}"
    assert len(gltf.images) >= 1, f"No embedded textures in {out_path}"
    print(f"[GLB OK] {os.path.relpath(out_path, REPO_ROOT)} | meshes={len(gltf.meshes)} imgs={len(gltf.images)} bytes={os.path.getsize(out_path)}")


def build_all_assets() -> None:
    stone_mat = make_mat(load_tex("tex_flagstone_xuanbo.png"), roughness=0.82)
    roof_gold_mat = make_mat(load_tex("tex_roof_tile_gold.png"), roughness=0.45)
    roof_cyan_mat = make_mat(load_tex("tex_roof_tile_cyan.png"), roughness=0.45)
    wood_mat = make_mat(load_tex("tex_wood_vermilion.png"), roughness=0.58)
    plaster_mat = make_mat(load_tex("tex_plaster_wall.png"), roughness=0.84)
    lantern_mat = make_mat(load_tex("tex_lantern_red.png"), roughness=0.55)
    banner_mat = make_mat(load_tex("tex_banner_xuanbo.png"), roughness=0.75)
    steel_mat = make_mat(load_tex("tex_weapon_steel.png"), metallic=0.68, roughness=0.28)
    gold_mat = make_mat(solid_tex((238, 188, 62)), metallic=0.72, roughness=0.32)
    dark_wood_mat = make_mat(solid_tex((92, 52, 34)), roughness=0.78)
    jade_mat = make_mat(solid_tex((78, 210, 178)), metallic=0.25, roughness=0.32)
    crimson_mat = make_mat(solid_tex((196, 40, 38)), roughness=0.62)
    forge_glow_mat = make_mat(solid_tex((255, 138, 42)), roughness=0.4)
    window_mat = make_mat(solid_tex((255, 224, 146)), roughness=0.5)
    iron_mat = make_mat(solid_tex((74, 80, 92)), metallic=0.75, roughness=0.42)

    # 1. Xuanbo Main Hall (~11.5m tall, ~16m wide)
    s = trimesh.Scene()
    parts = [
        ("plinth_low", build_uv_box((16.4, 0.9, 11.4), (0.0, 0.45, 0.0), stone_mat, (5.0, 1.0))),
        ("plinth_top", build_uv_box((15.0, 0.65, 10.0), (0.0, 1.22, 0.0), stone_mat, (4.5, 1.0))),
        ("stairs_1", build_uv_box((4.8, 0.45, 1.8), (0.0, 0.22, 5.8), stone_mat, (2.0, 0.5))),
        ("stairs_2", build_uv_box((4.4, 0.45, 1.1), (0.0, 0.68, 5.2), stone_mat, (2.0, 0.5))),
        ("main_body", build_uv_box((12.4, 4.4, 7.6), (0.0, 3.75, -0.3), plaster_mat, (3.0, 1.2))),
        ("door_frame", build_uv_box((3.2, 3.2, 0.35), (0.0, 3.15, 3.56), wood_mat, (1.0, 1.0))),
        ("door_inner", build_uv_box((2.4, 2.8, 0.25), (0.0, 2.95, 3.66), dark_wood_mat, (1.0, 1.0))),
        ("plaque", build_uv_box((2.9, 0.95, 0.22), (0.0, 5.25, 4.15), gold_mat, (1.0, 1.0))),
        ("plaque_core", build_uv_box((2.5, 0.72, 0.25), (0.0, 5.25, 4.18), crimson_mat, (1.0, 1.0))),
        ("upper_body", build_uv_box((9.2, 2.35, 5.6), (0.0, 7.35, -0.3), plaster_mat, (2.4, 0.9))),
    ]
    for px in (-6.2, -3.1, 3.1, 6.2):
        parts.append((f"col_f_{px}", build_uv_cylinder(0.32, 0.29, 4.6, (px, 3.8, 4.0), wood_mat, 12, 1.0, 1.2)))
        parts.append((f"col_b_{px}", build_uv_cylinder(0.32, 0.29, 4.6, (px, 3.8, -4.0), wood_mat, 12, 1.0, 1.2)))
    for lx in (-4.4, 4.4):
        parts.append((f"lantern_{lx}", build_uv_cylinder(0.34, 0.34, 0.72, (lx, 4.4, 4.6), lantern_mat, 12, 1.0, 1.0)))
    parts.extend(build_curved_pagoda_roof(17.8, 12.6, 5.75, 1.9, 1.15, roof_gold_mat, gold_mat, 6.0, 2.2, 0.60))
    parts.extend(build_curved_pagoda_roof(13.2, 8.8, 8.35, 2.6, 1.25, roof_gold_mat, gold_mat, 5.0, 2.2, 0.48))
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(ARCH_OUT, "xuanbo_main_hall.glb"))

    # 2. Xuanbo South Gate Paifang (~8.0m tall, ~12.2m wide, wide central arch >= 6.4m)
    s = trimesh.Scene()
    parts = [
        ("beam_mid", build_uv_box((11.6, 0.85, 0.85), (0.0, 4.85, 0.0), wood_mat, (3.0, 1.0))),
        ("beam_top", build_uv_box((8.6, 0.78, 0.78), (0.0, 6.15, 0.0), wood_mat, (2.2, 1.0))),
        ("plaque_bg", build_uv_box((2.8, 1.15, 0.32), (0.0, 5.5, 0.38), gold_mat, (1.0, 1.0))),
        ("plaque_in", build_uv_box((2.35, 0.82, 0.36), (0.0, 5.5, 0.41), crimson_mat, (1.0, 1.0))),
    ]
    for px in (-5.2, -3.5, 3.5, 5.2):
        h_col = 6.2 if abs(px) < 4.0 else 4.9
        parts.append((f"base_{px}", build_uv_box((0.92, 0.75, 1.1), (px, 0.375, 0.0), stone_mat, (1.0, 1.0))))
        parts.append((f"col_{px}", build_uv_cylinder(0.28, 0.25, h_col, (px, h_col * 0.5 + 0.5, 0.0), wood_mat, 12, 1.0, 1.4)))
    for lx in (-2.2, 2.2):
        parts.append((f"lant_{lx}", build_uv_cylinder(0.26, 0.26, 0.58, (lx, 4.15, 0.48), lantern_mat, 12, 1.0, 1.0)))
    for bx in (-4.35, 4.35):
        parts.append((f"ban_{bx}", build_uv_box((0.88, 1.75, 0.08), (bx, 3.6, 0.38), banner_mat, (1.0, 1.0))))
    parts.extend(build_curved_pagoda_roof(7.8, 3.2, 6.45, 1.45, 0.85, roof_gold_mat, gold_mat, 3.6, 1.6, 0.55))
    # Side wing roofs
    for sx in (-4.8, 4.8):
        wing_parts = build_curved_pagoda_roof(4.0, 2.8, 5.05, 1.05, 0.58, roof_cyan_mat, gold_mat, 2.4, 1.4, 0.50)
        for wn, wm in wing_parts:
            wm.apply_translation((sx, 0.0, 0.0))
            parts.append((f"wing_{sx}_{wn}", wm))
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(ARCH_OUT, "xuanbo_paifang.glb"))

    # 3. Daojianxiao Blacksmith Pavilion (~6.2m tall, ~9.2m wide)
    s = trimesh.Scene()
    parts = [
        ("plinth", build_uv_box((9.2, 0.6, 7.2), (0.0, 0.3, 0.0), stone_mat, (3.2, 2.4))),
        ("back_wall", build_uv_box((8.0, 3.1, 0.45), (0.0, 2.15, -2.75), plaster_mat, (2.2, 1.0))),
        ("side_l", build_uv_box((0.45, 3.1, 5.2), (-3.85, 2.15, -0.3), plaster_mat, (1.4, 1.0))),
        ("forge_base", build_uv_box((2.4, 1.45, 1.8), (-1.9, 1.32, -1.5), stone_mat, (1.2, 1.0))),
        ("forge_fire", build_uv_box((1.15, 0.65, 0.55), (-1.9, 1.72, -0.58), forge_glow_mat, (1.0, 1.0))),
        ("chimney", build_uv_box((1.1, 3.8, 1.1), (-1.9, 4.1, -1.7), stone_mat, (1.0, 2.0))),
        ("anvil_stump", build_uv_cylinder(0.45, 0.48, 0.85, (1.3, 1.02, 0.6), dark_wood_mat, 10, 1.0, 1.0)),
        ("anvil_top", build_uv_box((0.95, 0.36, 0.45), (1.3, 1.62, 0.6), iron_mat, (1.0, 1.0))),
        ("rack_frame", build_uv_box((2.2, 1.8, 0.25), (2.4, 1.5, -1.7), wood_mat, (1.0, 1.0))),
        ("rack_blade1", build_uv_box((0.18, 1.45, 0.08), (1.9, 1.75, -1.52), steel_mat, (1.0, 1.0))),
        ("rack_blade2", build_uv_box((0.14, 1.35, 0.08), (2.5, 1.70, -1.52), steel_mat, (1.0, 1.0))),
    ]
    for px in (-3.6, 3.6):
        parts.append((f"col_{px}", build_uv_cylinder(0.24, 0.22, 3.3, (px, 2.25, 2.4), wood_mat, 12, 1.0, 1.0)))
    for lx in (-2.2, 2.2):
        parts.append((f"lant_{lx}", build_uv_cylinder(0.24, 0.24, 0.55, (lx, 3.15, 2.95), lantern_mat, 12, 1.0, 1.0)))
    parts.extend(build_curved_pagoda_roof(10.8, 8.4, 3.8, 2.05, 0.92, roof_cyan_mat, gold_mat, 4.4, 2.0, 0.52))
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(ARCH_OUT, "xuanbo_smith.glb"))

    # 4. Jinxiangyu Two-Story Inn (~8.8m tall, ~11m wide)
    s = trimesh.Scene()
    parts = [
        ("plinth", build_uv_box((10.8, 0.75, 8.4), (0.0, 0.375, 0.0), stone_mat, (3.6, 2.4))),
        ("floor1", build_uv_box((9.4, 3.2, 7.0), (0.0, 2.35, 0.0), plaster_mat, (2.6, 1.0))),
        ("door", build_uv_box((2.2, 2.4, 0.28), (0.0, 1.95, 3.56), wood_mat, (1.0, 1.0))),
        ("door_in", build_uv_box((1.65, 2.05, 0.32), (0.0, 1.85, 3.59), window_mat, (1.0, 1.0))),
        ("win_l", build_uv_box((1.5, 1.25, 0.22), (-2.8, 2.45, 3.56), window_mat, (1.0, 1.0))),
        ("win_r", build_uv_box((1.5, 1.25, 0.22), (2.8, 2.45, 3.56), window_mat, (1.0, 1.0))),
        ("floor2", build_uv_box((8.6, 2.8, 6.2), (0.0, 5.75, 0.0), plaster_mat, (2.4, 1.0))),
        ("balcony_rail_f", build_uv_box((9.2, 0.65, 0.16), (0.0, 4.95, 3.55), wood_mat, (2.8, 0.5))),
        ("inn_sign", build_uv_box((1.2, 2.0, 0.14), (4.7, 3.4, 3.4), crimson_mat, (1.0, 1.0))),
    ]
    for px in (-4.4, -2.0, 2.0, 4.4):
        parts.append((f"col_{px}", build_uv_cylinder(0.22, 0.2, 3.3, (px, 2.35, 3.62), wood_mat, 10, 1.0, 1.0)))
    for lx in (-3.2, 3.2):
        parts.append((f"lant_{lx}", build_uv_cylinder(0.26, 0.26, 0.60, (lx, 3.25, 4.2), lantern_mat, 12, 1.0, 1.0)))
    parts.extend(build_curved_pagoda_roof(11.8, 9.2, 4.0, 1.25, 0.72, roof_cyan_mat, gold_mat, 4.8, 1.6, 0.62))
    parts.extend(build_curved_pagoda_roof(10.6, 8.2, 6.85, 2.0, 0.95, roof_cyan_mat, gold_mat, 4.4, 2.0, 0.48))
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(ARCH_OUT, "xuanbo_inn.glb"))

    # 5. Lantern Post (~3.8m tall)
    s = trimesh.Scene()
    parts = [
        ("base", build_uv_box((0.68, 0.36, 0.68), (0.0, 0.18, 0.0), stone_mat, (1.0, 1.0))),
        ("pole", build_uv_cylinder(0.11, 0.09, 3.25, (0.0, 1.85, 0.0), wood_mat, 10, 1.0, 2.0)),
        ("arm", build_uv_box((0.95, 0.12, 0.12), (0.42, 3.25, 0.0), wood_mat, (1.0, 0.5))),
        ("lantern", build_uv_cylinder(0.25, 0.25, 0.54, (0.76, 2.82, 0.0), lantern_mat, 12, 1.0, 1.0)),
        ("cap", build_uv_cylinder(0.06, 0.34, 0.18, (0.76, 3.16, 0.0), gold_mat, 12, 1.0, 1.0)),
        ("tassel", build_uv_cylinder(0.04, 0.07, 0.28, (0.76, 2.40, 0.0), gold_mat, 8, 1.0, 1.0)),
    ]
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(ARCH_OUT, "xuanbo_lantern_post.glb"))

    # 6. Guild Banner (~4.6m tall)
    s = trimesh.Scene()
    parts = [
        ("base", build_uv_box((0.75, 0.42, 0.75), (0.0, 0.21, 0.0), stone_mat, (1.0, 1.0))),
        ("pole", build_uv_cylinder(0.09, 0.07, 4.35, (0.0, 2.38, 0.0), wood_mat, 10, 1.0, 2.0)),
        ("finial", build_uv_cylinder(0.02, 0.14, 0.32, (0.0, 4.66, 0.0), gold_mat, 10, 1.0, 1.0)),
        ("crossbar", build_uv_box((1.25, 0.10, 0.10), (0.62, 4.18, 0.0), gold_mat, (1.0, 1.0))),
        ("flag", build_uv_box((1.12, 2.05, 0.05), (0.62, 3.12, 0.0), banner_mat, (1.0, 1.0))),
    ]
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(ARCH_OUT, "xuanbo_banner.glb"))

    # --- 5 CLASSIC WEAPONS (grip at origin, blade/shaft extending along +Y) ---

    # W1. Blade (霸王大刀 ~1.45m)
    s = trimesh.Scene()
    parts = [
        ("hilt", build_uv_cylinder(0.036, 0.036, 0.34, (0.0, 0.0, 0.0), dark_wood_mat, 10, 1.0, 1.0)),
        ("pommel", build_uv_cylinder(0.068, 0.068, 0.05, (0.0, -0.19, 0.0), gold_mat, 12, 1.0, 1.0)),
        ("guard", build_uv_box((0.26, 0.06, 0.10), (0.0, 0.20, 0.0), gold_mat, (1.0, 1.0))),
        ("blade_base", build_uv_box((0.14, 0.56, 0.032), (0.01, 0.51, 0.0), steel_mat, (1.0, 1.0))),
        ("blade_wide", build_uv_box((0.24, 0.58, 0.030), (0.05, 1.06, 0.0), steel_mat, (1.0, 1.0))),
        ("blade_tip", build_uv_box((0.16, 0.22, 0.024), (0.03, 1.44, 0.0), steel_mat, (1.0, 1.0))),
        ("tassel", build_uv_cylinder(0.03, 0.05, 0.20, (0.0, -0.28, 0.0), crimson_mat, 8, 1.0, 1.0)),
    ]
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(WEAP_OUT, "weapon_blade.glb"))

    # W2. Sword (青锋长剑 ~1.35m)
    s = trimesh.Scene()
    parts = [
        ("hilt", build_uv_cylinder(0.030, 0.032, 0.28, (0.0, 0.0, 0.0), dark_wood_mat, 10, 1.0, 1.0)),
        ("pommel", build_uv_cylinder(0.055, 0.045, 0.07, (0.0, -0.17, 0.0), jade_mat, 10, 1.0, 1.0)),
        ("guard", build_uv_box((0.28, 0.07, 0.09), (0.0, 0.16, 0.0), gold_mat, (1.0, 1.0))),
        ("guard_gem", build_uv_box((0.09, 0.10, 0.12), (0.0, 0.16, 0.0), jade_mat, (1.0, 1.0))),
        ("blade_lower", build_uv_box((0.105, 0.68, 0.024), (0.0, 0.54, 0.0), steel_mat, (1.0, 1.4))),
        ("blade_upper", build_uv_box((0.082, 0.44, 0.020), (0.0, 1.08, 0.0), steel_mat, (1.0, 1.0))),
        ("blade_tip", build_uv_cylinder(0.046, 0.004, 0.20, (0.0, 1.38, 0.0), steel_mat, 6, 1.0, 1.0)),
        ("tassel", build_uv_cylinder(0.025, 0.042, 0.24, (0.0, -0.28, 0.0), crimson_mat, 8, 1.0, 1.0)),
    ]
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(WEAP_OUT, "weapon_sword.glb"))

    # W3. Spear (盘龙长枪 ~2.25m)
    s = trimesh.Scene()
    parts = [
        ("shaft", build_uv_cylinder(0.032, 0.030, 1.85, (0.0, 0.62, 0.0), crimson_mat, 10, 1.0, 2.0)),
        ("butt_cap", build_uv_cylinder(0.042, 0.015, 0.14, (0.0, -0.34, 0.0), gold_mat, 10, 1.0, 1.0)),
        ("collar", build_uv_cylinder(0.068, 0.056, 0.12, (0.0, 1.54, 0.0), gold_mat, 12, 1.0, 1.0)),
        ("tassel", build_uv_cylinder(0.095, 0.042, 0.24, (0.0, 1.38, 0.0), crimson_mat, 12, 1.0, 1.0)),
        ("spearhead_base", build_uv_box((0.15, 0.24, 0.036), (0.0, 1.72, 0.0), steel_mat, (1.0, 1.0))),
        ("spearhead_tip", build_uv_cylinder(0.072, 0.004, 0.42, (0.0, 2.02, 0.0), steel_mat, 6, 1.0, 1.0)),
    ]
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(WEAP_OUT, "weapon_spear.glb"))

    # W4. Bow (追风雕弓 ~1.50m)
    s = trimesh.Scene()
    parts = [
        ("grip", build_uv_cylinder(0.036, 0.036, 0.28, (0.0, 0.0, 0.0), dark_wood_mat, 10, 1.0, 1.0)),
        ("limb_up1", build_uv_box((0.055, 0.42, 0.065), (0.0, 0.34, -0.05), gold_mat, (1.0, 1.0))),
        ("limb_up2", build_uv_box((0.045, 0.38, 0.052), (0.0, 0.68, -0.14), jade_mat, (1.0, 1.0))),
        ("tip_up", build_uv_box((0.04, 0.16, 0.045), (0.0, 0.88, -0.09), gold_mat, (1.0, 1.0))),
        ("limb_dn1", build_uv_box((0.055, 0.42, 0.065), (0.0, -0.34, -0.05), gold_mat, (1.0, 1.0))),
        ("limb_dn2", build_uv_box((0.045, 0.38, 0.052), (0.0, -0.68, -0.14), jade_mat, (1.0, 1.0))),
        ("tip_dn", build_uv_box((0.04, 0.16, 0.045), (0.0, -0.88, -0.09), gold_mat, (1.0, 1.0))),
        ("bowstring", build_uv_cylinder(0.008, 0.008, 1.72, (0.0, 0.0, -0.18), steel_mat, 6, 1.0, 1.0)),
    ]
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(WEAP_OUT, "weapon_bow.glb"))

    # W5. Staff (太极玄杖 ~1.95m)
    s = trimesh.Scene()
    parts = [
        ("shaft", build_uv_cylinder(0.032, 0.034, 1.56, (0.0, 0.56, 0.0), jade_mat, 10, 1.0, 2.0)),
        ("butt_cap", build_uv_cylinder(0.045, 0.018, 0.14, (0.0, -0.26, 0.0), gold_mat, 10, 1.0, 1.0)),
        ("crown_ring", build_uv_cylinder(0.24, 0.24, 0.06, (0.0, 1.56, 0.0), gold_mat, 12, 1.0, 1.0)),
        ("crown_pillar_l", build_uv_box((0.06, 0.42, 0.06), (-0.22, 1.56, 0.0), gold_mat, (1.0, 1.0))),
        ("crown_pillar_r", build_uv_box((0.06, 0.42, 0.06), (0.22, 1.56, 0.0), gold_mat, (1.0, 1.0))),
        ("crown_top", build_uv_box((0.46, 0.07, 0.07), (0.0, 1.78, 0.0), gold_mat, (1.0, 1.0))),
        ("spirit_orb", build_uv_cylinder(0.11, 0.11, 0.22, (0.0, 1.56, 0.0), window_mat, 12, 1.0, 1.0)),
    ]
    add_parts_to_scene(s, parts)
    export_and_validate(s, os.path.join(WEAP_OUT, "weapon_staff.glb"))


if __name__ == "__main__":
    build_all_assets()
