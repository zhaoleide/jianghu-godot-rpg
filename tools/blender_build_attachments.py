#!/usr/bin/env python3
"""Build sculpted curved attachment meshes for Godot BoneAttachment3D:
- prop_wuxia_cloak.glb (pleated draped shoulder cloak + gold hem trim, named WuxiaCloak / WuxiaCloakTrim)
- prop_topknot.glb (martial artist high ponytail topknot + crimson ribbon)
- prop_boss_axe.glb (intimidating red-gold double battle axe from CC0 base)
- prop_barrel.glb / prop_crate.glb (optimized courtyard props for Smithy & Inn)."""

from __future__ import annotations

import math
import os
import bmesh
import bpy
from mathutils import Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEAP_SRC = "/tmp/cc0_staging/weapons"
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "props")


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba=(0.15, 0.45, 0.78, 1.0), metallic=0.0, roughness=0.52) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        if "Base Color" in bsdf.inputs:
            bsdf.inputs["Base Color"].default_value = rgba
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = metallic
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = roughness
    return mat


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
    print(f"[PROP OK] {os.path.relpath(path, REPO_ROOT)} ({os.path.getsize(path)} B)")


def build_wuxia_cloak() -> None:
    """Pleated draped wuxia cloak hanging downward from shoulder origin (0,0,0), curving gently toward -Z."""
    reset_scene()
    cloak_mat = make_mat("WuxiaCloakMat", (0.11, 0.44, 0.68, 1.0), 0.12, 0.56)
    trim_mat = make_mat("WuxiaCloakTrimMat", (0.95, 0.76, 0.28, 1.0), 0.72, 0.28)
    cloak_mat.use_backface_culling = False
    trim_mat.use_backface_culling = False

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rows_n, cols_n = 10, 12
    grid = []
    for r in range(rows_n + 1):
        v = r / rows_n
        half_w = 0.24 + v * 0.28
        z = -v * 0.96
        row = []
        for c in range(cols_n + 1):
            u = c / cols_n
            xn = u * 2.0 - 1.0
            x = xn * half_w
            # Gentle curved wrap at shoulders + pleated cloth ripples down toward hem
            wrap = -abs(xn) * 0.08 * (1.0 - v * 0.6)
            pleat = math.cos(xn * math.pi * 3.0) * 0.032 * (0.25 + 0.75 * v)
            drape_back = -0.04 - v * 0.24 - v * v * 0.08
            y = drape_back + wrap + pleat
            row.append((bm.verts.new((x, y, z)), u, v))
        grid.append(row)
    for r in range(rows_n - 1):
        for c in range(cols_n):
            f = bm.faces.new((grid[r][c][0], grid[r][c + 1][0], grid[r + 1][c + 1][0], grid[r + 1][c][0]))
            for lp, coords in zip(f.loops, (grid[r][c][1:], grid[r][c + 1][1:], grid[r + 1][c + 1][1:], grid[r + 1][c][1:])):
                lp[uv].uv = coords
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    coords_grid = [[cell[0].co.copy() for cell in row] for row in grid]
    mesh = bpy.data.meshes.new("WuxiaCloak")
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new("WuxiaCloak", mesh)
    obj.data.materials.append(cloak_mat)
    bpy.context.collection.objects.link(obj)

    # Pleated golden hem trim band along bottom edge
    bm_t = bmesh.new()
    uv_t = bm_t.loops.layers.uv.new("UVMap")
    for r in (rows_n - 1,):
        for c in range(cols_n):
            vs = [bm_t.verts.new(coords_grid[ri][ci]) for ri, ci in ((r, c), (r, c + 1), (r + 1, c + 1), (r + 1, c))]
            f = bm_t.faces.new(vs)
            for lp in f.loops:
                lp[uv_t].uv = (c / cols_n, 0.5)
    # Also small golden shoulder clasp collar bar
    bmesh.ops.create_cube(bm_t, size=1.0)
    for v in bm_t.verts[-8:]:
        v.co.x *= 0.48
        v.co.y = v.co.y * 0.08 - 0.04
        v.co.z = v.co.z * 0.055 - 0.01
    bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces)
    t_mesh = bpy.data.meshes.new("WuxiaCloakTrim")
    bm_t.to_mesh(t_mesh)
    bm_t.free()
    for p in t_mesh.polygons:
        p.use_smooth = True
    t_obj = bpy.data.objects.new("WuxiaCloakTrim", t_mesh)
    t_obj.data.materials.append(trim_mat)
    bpy.context.collection.objects.link(t_obj)

    export_glb("prop_wuxia_cloak.glb")


def build_topknot() -> None:
    reset_scene()
    hair_mat = make_mat("HairKnotMat", (0.08, 0.07, 0.10, 1.0), 0.05, 0.44)
    rib_mat = make_mat("CrimsonRibbonMat", (0.88, 0.14, 0.16, 1.0), 0.12, 0.48)
    rib_mat.use_backface_culling = False

    bm_h = bmesh.new()
    # Sculpted curved ponytail sweeping backward
    segs = 8
    rings = []
    for i in range(segs + 1):
        t = i / segs
        r = 0.055 * (1.0 - t * 0.72) + 0.018 * math.sin(t * math.pi)
        cy = -0.02 - t * 0.24
        cz = 0.04 + math.sin(t * math.pi * 0.85) * 0.08 - t * 0.18
        ring = [bm_h.verts.new((math.cos(a * math.tau / 10) * r, cy + math.sin(a * math.tau / 10) * r * 0.8, cz)) for a in range(10)]
        rings.append(ring)
    for i in range(segs):
        for k in range(10):
            kn = (k + 1) % 10
            bm_h.faces.new((rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k]))
    bm_h.faces.new(list(reversed(rings[0])))
    bm_h.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm_h, faces=bm_h.faces)
    mesh = bpy.data.meshes.new("TopknotHair")
    bm_h.to_mesh(mesh)
    bm_h.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new("TopknotHair", mesh)
    obj.data.materials.append(hair_mat)
    bpy.context.collection.objects.link(obj)

    # Flowing crimson ribbons
    bm_r = bmesh.new()
    for sx in (-1.0, 1.0):
        prev_l = prev_r = None
        for i in range(7):
            t = i / 6.0
            rx = sx * (0.04 + t * 0.09)
            ry = -0.05 - t * 0.34
            rz = 0.02 - t * 0.26 + math.sin(t * math.pi * 2.0) * 0.03
            vl = bm_r.verts.new((rx - 0.018, ry, rz))
            vr = bm_r.verts.new((rx + 0.018, ry, rz))
            if prev_l is not None:
                bm_r.faces.new((prev_l, prev_r, vr, vl))
            prev_l, prev_r = vl, vr
    r_mesh = bpy.data.meshes.new("TopknotRibbon")
    bm_r.to_mesh(r_mesh)
    bm_r.free()
    r_obj = bpy.data.objects.new("TopknotRibbon", r_mesh)
    r_obj.data.materials.append(rib_mat)
    bpy.context.collection.objects.link(r_obj)
    export_glb("prop_topknot.glb")


def copy_cc0_prop(src_name: str, dst_name: str, tint_mat=None) -> None:
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(WEAP_SRC, src_name))
    if tint_mat is not None:
        for mat in bpy.data.materials:
            if tint_mat[0].lower() in mat.name.lower():
                mat.use_nodes = True
                bsdf = mat.node_tree.nodes.get("Principled BSDF")
                if bsdf and "Base Color" in bsdf.inputs and not bsdf.inputs["Base Color"].is_linked:
                    bsdf.inputs["Base Color"].default_value = tint_mat[1]
    export_glb(dst_name)


def main() -> None:
    build_wuxia_cloak()
    build_topknot()
    copy_cc0_prop("Axe_Double.glb", "prop_boss_axe.glb", ("Metal", (0.78, 0.14, 0.14, 1.0)))
    copy_cc0_prop("Barrel.glb", "prop_barrel.glb")
    copy_cc0_prop("Crate.glb", "prop_crate.glb")
    copy_cc0_prop("Bonfire_Lit.glb", "prop_bonfire.glb")
    print("[DONE] All sculpted attachments & courtyard props exported.")


if __name__ == "__main__":
    main()
