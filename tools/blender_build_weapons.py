#!/usr/bin/env python3
"""Build 5 crisp beveled Korean-wuxia weapons in Blender 4.0.2 (grip at origin, blade along +Y in Godot / +Z in Blender)."""

from __future__ import annotations

import math
import os
import bmesh
import bpy
from mathutils import Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(REPO_ROOT, "assets", "textures")
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "weapons")


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name: str, color=(0.8, 0.8, 0.85, 1.0), metallic=0.0, roughness=0.45, tex_file=None, emission=None, em_str=0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    if tex_file:
        path = os.path.join(TEX_DIR, tex_file)
        if os.path.exists(path):
            img_node = nt.nodes.new("ShaderNodeTexImage")
            img_node.image = bpy.data.images.load(path)
            nt.links.new(img_node.outputs["Color"], bsdf.inputs["Base Color"])
    elif "Base Color" in bsdf.inputs:
        bsdf.inputs["Base Color"].default_value = color
    if "Metallic" in bsdf.inputs:
        bsdf.inputs["Metallic"].default_value = metallic
    if "Roughness" in bsdf.inputs:
        bsdf.inputs["Roughness"].default_value = roughness
    if emission and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = emission
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def finalize_obj(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, smooth: bool = True) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for l in f.loops:
            co = l.vert.co
            l[uv_layer].uv = (co.x * 2.0 + 0.5, co.z * 0.85 + 0.25)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def add_loft(bm: bmesh.types.BMesh, rings: list[list[tuple[float, float, float]]], cap_ends=True) -> None:
    rv = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rv[0])
    for i in range(len(rv) - 1):
        for k in range(n):
            kn = (k + 1) % n
            bm.faces.new((rv[i][k], rv[i][kn], rv[i + 1][kn], rv[i + 1][k]))
    if cap_ends and len(rv) >= 2:
        bm.faces.new(list(reversed(rv[0])))
        bm.faces.new(rv[-1])


def add_cyl(bm: bmesh.types.BMesh, z0: float, z1: float, r0: float, r1: float, segs=12, cx=0.0, cy=0.0) -> None:
    ring0 = [(cx + math.cos(i * math.tau / segs) * r0, cy + math.sin(i * math.tau / segs) * r0, z0) for i in range(segs)]
    ring1 = [(cx + math.cos(i * math.tau / segs) * r1, cy + math.sin(i * math.tau / segs) * r1, z1) for i in range(segs)]
    add_loft(bm, [ring0, ring1], cap_ends=True)


def add_torus(bm: bmesh.types.BMesh, center: Vector, major_r: float, minor_r: float, major_seg=18, minor_seg=8, axis="Y") -> None:
    rings = []
    for i in range(major_seg):
        a = i * math.tau / major_seg
        ring = []
        for j in range(minor_seg):
            b = j * math.tau / minor_seg
            rr = major_r + math.cos(b) * minor_r
            zz = math.sin(b) * minor_r
            if axis == "Y":
                p = (center.x + math.cos(a) * rr, center.y + zz, center.z + math.sin(a) * rr)
            elif axis == "Z":
                p = (center.x + math.cos(a) * rr, center.y + math.sin(a) * rr, center.z + zz)
            else:
                p = (center.x + zz, center.y + math.cos(a) * rr, center.z + math.sin(a) * rr)
            ring.append(p)
        rings.append(ring)
    rv = [[bm.verts.new(p) for p in ring] for ring in rings]
    for i in range(major_seg):
        inext = (i + 1) % major_seg
        for j in range(minor_seg):
            jnext = (j + 1) % minor_seg
            bm.faces.new((rv[i][j], rv[inext][j], rv[inext][jnext], rv[i][jnext]))


def export_glb(filename: str) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_yup=True,
    )
    print(f"[WEAPON OK] {os.path.relpath(path, REPO_ROOT)} ({os.path.getsize(path)} B)")


def weapon_mats():
    return {
        "steel": make_pbr_mat("SteelMat", metallic=0.88, roughness=0.22, tex_file="tex_weapon_steel.png"),
        "gold": make_pbr_mat("GoldMat", (0.95, 0.72, 0.22, 1.0), metallic=0.88, roughness=0.26),
        "dark": make_pbr_mat("GripMat", (0.19, 0.11, 0.08, 1.0), metallic=0.05, roughness=0.72),
        "crimson": make_pbr_mat("CrimsonMat", (0.78, 0.12, 0.12, 1.0), metallic=0.1, roughness=0.58),
        "jade": make_pbr_mat("JadeMat", (0.24, 0.82, 0.68, 1.0), metallic=0.25, roughness=0.22, emission=(0.1, 0.55, 0.45, 1.0), em_str=0.35),
        "orb": make_pbr_mat("OrbMat", (0.62, 0.96, 1.0, 1.0), metallic=0.1, roughness=0.12, emission=(0.35, 0.90, 1.0, 1.0), em_str=2.2),
    }


def build_blade() -> None:
    """霸王大刀: curved heavy Dadao / Guandao blade with dragon ring pommel & tassel."""
    reset_scene()
    m = weapon_mats()
    # Wrapped hilt
    bm = bmesh.new()
    add_cyl(bm, -0.22, 0.18, 0.032, 0.036, 12)
    finalize_obj("BladeHilt", bm, m["dark"])

    # Dragon ring pommel + winged guard + grip rings
    bm_g = bmesh.new()
    add_torus(bm_g, Vector((0.0, 0.0, -0.27)), 0.068, 0.018, 16, 8, axis="Y")
    for z in (-0.12, 0.0, 0.12):
        add_torus(bm_g, Vector((0.0, 0.0, z)), 0.037, 0.008, 12, 6, axis="Z")
    # Swept guard
    g_rings = [
        [(-0.15, -0.025, 0.18), (0.0, -0.055, 0.18), (0.16, -0.025, 0.18), (0.16, 0.025, 0.18), (0.0, 0.055, 0.18), (-0.15, 0.025, 0.18)],
        [(-0.19, -0.020, 0.25), (0.0, -0.042, 0.24), (0.21, -0.020, 0.26), (0.21, 0.020, 0.26), (0.0, 0.042, 0.24), (-0.19, 0.020, 0.25)],
    ]
    add_loft(bm_g, g_rings)
    finalize_obj("BladeGold", bm_g, m["gold"])

    # Curved beveled heavy Dao blade
    bm_b = bmesh.new()
    stations = [
        # (z, spine_x, edge_x, thick)
        (0.24, -0.055, 0.065, 0.022),
        (0.55, -0.048, 0.115, 0.024),
        (0.92, -0.022, 0.175, 0.022),
        (1.24, 0.025, 0.215, 0.018),
        (1.42, 0.085, 0.190, 0.012),
        (1.52, 0.135, 0.140, 0.004),
    ]
    rings = []
    for z, sx, ex, th in stations:
        mx = sx * 0.4 + ex * 0.6
        rings.append([
            (sx, -th, z),
            (mx, -th * 0.72, z),
            (ex, 0.0, z),
            (mx, th * 0.72, z),
            (sx, th, z),
        ])
    add_loft(bm_b, rings)
    finalize_obj("BladeSteel", bm_b, m["steel"], smooth=False)

    # Flowing crimson tassel
    bm_t = bmesh.new()
    add_cyl(bm_t, -0.49, -0.32, 0.048, 0.022, 10)
    finalize_obj("BladeTassel", bm_t, m["crimson"])
    export_glb("weapon_blade.glb")


def build_sword() -> None:
    """青锋长剑: sleek diamond-section double-edged Jian with jade-winged guard."""
    reset_scene()
    m = weapon_mats()
    bm_h = bmesh.new()
    add_cyl(bm_h, -0.20, 0.16, 0.026, 0.028, 12)
    finalize_obj("SwordHilt", bm_h, m["dark"])

    bm_g = bmesh.new()
    add_cyl(bm_g, -0.26, -0.19, 0.048, 0.036, 10)
    for sx in (-1.0, 1.0):
        wing = [
            [(0.0, -0.032, 0.15), (sx * 0.09, -0.026, 0.16), (sx * 0.09, 0.026, 0.16), (0.0, 0.032, 0.15)],
            [(0.0, -0.025, 0.21), (sx * 0.18, -0.015, 0.25), (sx * 0.18, 0.015, 0.25), (0.0, 0.025, 0.21)],
        ]
        add_loft(bm_g, wing)
    finalize_obj("SwordGold", bm_g, m["gold"])

    bm_j = bmesh.new()
    bmesh.ops.create_icosphere(bm_j, subdivisions=1, radius=0.046)
    bmesh.ops.translate(bm_j, verts=bm_j.verts, vec=(0.0, 0.0, 0.19))
    finalize_obj("SwordJade", bm_j, m["jade"])

    bm_b = bmesh.new()
    stations = [(0.20, 0.068, 0.019), (0.68, 0.056, 0.016), (1.16, 0.042, 0.012), (1.38, 0.004, 0.003)]
    rings = [[(-w, 0.0, z), (0.0, -t, z), (w, 0.0, z), (0.0, t, z)] for z, w, t in stations]
    add_loft(bm_b, rings)
    finalize_obj("SwordSteel", bm_b, m["steel"], smooth=False)

    bm_t = bmesh.new()
    add_cyl(bm_t, -0.45, -0.25, 0.038, 0.018, 10)
    finalize_obj("SwordTassel", bm_t, m["crimson"])
    export_glb("weapon_sword.glb")


def build_spear() -> None:
    """盘龙长枪: lacquered crimson shaft, gold dragon collar, layered tassel & ribbed barbed head."""
    reset_scene()
    m = weapon_mats()
    bm_s = bmesh.new()
    add_cyl(bm_s, -0.35, 1.56, 0.028, 0.025, 12)
    finalize_obj("SpearShaft", bm_s, m["crimson"])

    bm_g = bmesh.new()
    add_cyl(bm_g, -0.48, -0.34, 0.012, 0.038, 10)
    add_cyl(bm_g, 1.48, 1.66, 0.052, 0.038, 12)
    for z in (0.15, 0.58, 1.05, 1.46):
        add_torus(bm_g, Vector((0.0, 0.0, z)), 0.032, 0.009, 12, 6, axis="Z")
    finalize_obj("SpearGold", bm_g, m["gold"])

    bm_t = bmesh.new()
    for off, rad in ((0.0, 0.095), (-0.06, 0.115)):
        add_cyl(bm_t, 1.24 + off, 1.50 + off, rad, 0.035, 14)
    finalize_obj("SpearTassel", bm_t, m["crimson"])

    bm_b = bmesh.new()
    stations = [(1.62, 0.035, 0.018), (1.74, 0.105, 0.026), (1.92, 0.068, 0.018), (2.22, 0.004, 0.004)]
    rings = [[(-w, 0.0, z), (0.0, -t, z), (w, 0.0, z), (0.0, t, z)] for z, w, t in stations]
    add_loft(bm_b, rings)
    finalize_obj("SpearHead", bm_b, m["steel"], smooth=False)
    export_glb("weapon_spear.glb")


def build_bow() -> None:
    """追风雕弓: sculpted curved recurve composite bow with golden horn tips & jade limbs."""
    reset_scene()
    m = weapon_mats()
    bm_w = bmesh.new()
    add_cyl(bm_w, -0.16, 0.16, 0.032, 0.032, 12)
    finalize_obj("BowGrip", bm_w, m["dark"])

    bm_j = bmesh.new()
    bm_g = bmesh.new()
    for side in (-1.0, 1.0):
        pts = [
            (0.0, -0.02, side * 0.15),
            (0.0, -0.14, side * 0.36),
            (0.0, -0.26, side * 0.58),
            (0.0, -0.18, side * 0.78),
            (0.0, -0.04, side * 0.88),
        ]
        rings = []
        for idx, (x, y, z) in enumerate(pts):
            w = 0.032 - idx * 0.004
            th = 0.026 - idx * 0.003
            rings.append([(x - w, y - th, z), (x + w, y - th, z), (x + w, y + th, z), (x - w, y + th, z)])
        add_loft(bm_j, rings[:4])
        add_loft(bm_g, rings[3:])
    add_torus(bm_g, Vector((0.0, -0.02, 0.16)), 0.036, 0.011, 12, 6, axis="Z")
    add_torus(bm_g, Vector((0.0, -0.02, -0.16)), 0.036, 0.011, 12, 6, axis="Z")
    finalize_obj("BowLimbs", bm_j, m["jade"])
    finalize_obj("BowTips", bm_g, m["gold"])

    bm_s = bmesh.new()
    add_cyl(bm_s, -0.87, 0.87, 0.007, 0.007, 6, cx=0.0, cy=-0.06)
    finalize_obj("BowString", bm_s, m["steel"])
    export_glb("weapon_bow.glb")


def build_staff() -> None:
    """太极玄杖: jade-inlaid staff with 4 golden lotus prongs cradling a levitating glowing spirit orb."""
    reset_scene()
    m = weapon_mats()
    bm_s = bmesh.new()
    add_cyl(bm_s, -0.32, 1.38, 0.026, 0.032, 12)
    finalize_obj("StaffShaft", bm_s, m["jade"])

    bm_g = bmesh.new()
    add_cyl(bm_g, -0.44, -0.31, 0.012, 0.042, 10)
    add_cyl(bm_g, 1.34, 1.46, 0.042, 0.088, 12)
    add_torus(bm_g, Vector((0.0, 0.0, 1.66)), 0.23, 0.022, 22, 8, axis="Y")
    add_torus(bm_g, Vector((0.0, 0.0, 1.66)), 0.29, 0.014, 22, 8, axis="X")
    # 4 curved lotus prongs cradling the orb
    for k in range(4):
        a = k * math.tau / 4.0
        dx, dy = math.cos(a), math.sin(a)
        rings = []
        for t in (0.0, 0.35, 0.72, 1.0):
            rr = 0.06 + math.sin(t * math.pi * 0.85) * 0.16
            zz = 1.42 + t * 0.44
            w = 0.026 * (1.0 - t * 0.55)
            rings.append([
                (dx * rr - dy * w, dy * rr + dx * w, zz),
                (dx * rr + dy * w, dy * rr - dx * w, zz),
                (dx * (rr + w) + dy * w, dy * (rr + w) - dx * w, zz),
                (dx * (rr + w) - dy * w, dy * (rr + w) + dx * w, zz),
            ])
        add_loft(bm_g, rings)
    finalize_obj("StaffGold", bm_g, m["gold"])

    bm_o = bmesh.new()
    bmesh.ops.create_uvsphere(bm_o, u_segments=16, v_segments=10, radius=0.115)
    bmesh.ops.translate(bm_o, verts=bm_o.verts, vec=(0.0, 0.0, 1.66))
    finalize_obj("StaffOrb", bm_o, m["orb"])
    export_glb("weapon_staff.glb")


def main() -> None:
    build_blade()
    build_sword()
    build_spear()
    build_bow()
    build_staff()
    print("[DONE] All 5 Blender-sculpted Korean-wuxia weapons exported.")


if __name__ == "__main__":
    main()
