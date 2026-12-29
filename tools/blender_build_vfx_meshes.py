#!/usr/bin/env python3
"""Build 7 UV-unwrapped sculpted 3D VFX meshes in Blender 4.0.2 (zero raw cylinder pipes!)."""

from __future__ import annotations

import math
import os
import bmesh
import bpy
from mathutils import Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "vfx")


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_emissive_mat(name: str, color=(0.4, 0.9, 1.0, 1.0)) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        if "Base Color" in bsdf.inputs:
            bsdf.inputs["Base Color"].default_value = color
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = color
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = 2.0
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
    print(f"[VFX GLB OK] {os.path.relpath(path, REPO_ROOT)} ({os.path.getsize(path)} B)")


def make_obj(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def build_slash_crescent() -> None:
    """Sweeping 200-degree curved crescent sword wave with beveled blade-wave cross section."""
    reset_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    segs = 36
    arc_rad = math.radians(205.0)
    radius = 2.2
    grid = []
    # Cross section: inner thin -> mid crest (lifted slightly) -> outer razor edge
    profile = [(0.0, -0.58, 0.0), (0.35, -0.18, 0.14), (0.68, 0.24, 0.08), (1.0, 0.56, 0.0)]
    for i in range(segs + 1):
        u = i / segs
        ang = -arc_rad * 0.5 + u * arc_rad
        taper = math.sin(u * math.pi) ** 0.65
        row = []
        for v_norm, dr, dy in profile:
            r = radius + dr * (0.28 + 0.92 * taper)
            x = math.sin(ang) * r
            y = math.cos(ang) * r
            z = dy * taper + math.sin(u * math.pi) * 0.08
            # Build in XY plane -> exported Y-up? Note Blender Z is Godot Y!
            vert = bm.verts.new((x, y, z))
            row.append((vert, u, v_norm))
        grid.append(row)

    for i in range(segs):
        for j in range(len(profile) - 1):
            v00, u00, w00 = grid[i][j]
            v10, u10, w10 = grid[i + 1][j]
            v11, u11, w11 = grid[i + 1][j + 1]
            v01, u01, w01 = grid[i][j + 1]
            f = bm.faces.new((v00, v10, v11, v01))
            for loop, uv in zip(f.loops, ((u00, w00), (u10, w10), (u11, w11), (u01, w01))):
                loop[uv_layer].uv = uv
    make_obj("SlashCrescent", bm, make_emissive_mat("VfxSlashMat"))
    export_glb("vfx_slash_crescent.glb")


def build_vortex_helix() -> None:
    """Three intertwined ascending tapered dragon-vortex helical ribbons (flaring outward toward top)."""
    reset_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    strands = 3
    steps = 44
    turns = 2.35
    total_h = 5.4
    for s_idx in range(strands):
        phase = s_idx * (math.tau / strands)
        rows = []
        for i in range(steps + 1):
            t = i / steps
            ang = phase + t * turns * math.tau
            rad = 0.62 + (t ** 1.35) * 1.95
            z = t * total_h
            ribbon_w = (0.38 + 0.72 * math.sin(t * math.pi)) * (1.0 - 0.15 * t)
            # Tilted vertical-outward ribbon
            cx = math.cos(ang) * rad
            cy = math.sin(ang) * rad
            out_r = 0.14 * math.sin(t * math.pi)
            v_bot = bm.verts.new((cx, cy, z - ribbon_w * 0.5))
            v_mid = bm.verts.new((math.cos(ang) * (rad + out_r), math.sin(ang) * (rad + out_r), z))
            v_top = bm.verts.new((cx, cy, z + ribbon_w * 0.5))
            rows.append(((v_bot, t, 0.0), (v_mid, t, 0.5), (v_top, t, 1.0)))
        for i in range(steps):
            for j in range(2):
                v00, u00, w00 = rows[i][j]
                v10, u10, w10 = rows[i + 1][j]
                v11, u11, w11 = rows[i + 1][j + 1]
                v01, u01, w01 = rows[i][j + 1]
                f = bm.faces.new((v00, v10, v11, v01))
                for loop, uv in zip(f.loops, ((u00, w00), (u10, w10), (u11, w11), (u01, w01))):
                    loop[uv_layer].uv = uv
    make_obj("VortexHelix", bm, make_emissive_mat("VfxHelixMat", (1.0, 0.52, 0.12, 1.0)))
    export_glb("vfx_vortex_helix.glb")


def build_spirit_sword() -> None:
    """Sleek plunging ethereal flying spirit sword pointing along -Z in Blender (-Y in Godot)."""
    reset_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    def add_quad(p0, p1, p2, p3, u0=0.0, u1=1.0, v0=0.0, v1=1.0):
        verts = [bm.verts.new(p) for p in (p0, p1, p2, p3)]
        f = bm.faces.new(verts)
        for loop, uv in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
            loop[uv_layer].uv = uv

    # Diamond-section blade along Blender Z axis (tip at Z = 0, hilt at Z = 3.0)
    rings = [
        (0.0, 0.005, 0.005),
        (0.65, 0.14, 0.045),
        (1.95, 0.18, 0.055),
        (2.15, 0.13, 0.048),
    ]
    ring_verts = []
    for idx, (z, wx, wy) in enumerate(rings):
        ring_verts.append([
            bm.verts.new((wx, 0.0, z)),
            bm.verts.new((0.0, wy, z)),
            bm.verts.new((-wx, 0.0, z)),
            bm.verts.new((0.0, -wy, z)),
        ])
    for i in range(len(rings) - 1):
        r0 = ring_verts[i]
        r1 = ring_verts[i + 1]
        v0 = i / (len(rings) - 1)
        v1 = (i + 1) / (len(rings) - 1)
        for k in range(4):
            kn = (k + 1) % 4
            f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
            for loop, uv in zip(f.loops, ((0.0, v0), (1.0, v0), (1.0, v1), (0.0, v1))):
                loop[uv_layer].uv = uv

    # Swept wing crossguard
    for sx in (-1.0, 1.0):
        add_quad(
            (0.0, -0.04, 2.08),
            (sx * 0.62, -0.02, 2.38),
            (sx * 0.72, 0.0, 2.52),
            (0.0, 0.04, 2.28),
        )
        add_quad(
            (0.0, 0.04, 2.08),
            (sx * 0.62, 0.02, 2.38),
            (sx * 0.72, 0.0, 2.52),
            (0.0, -0.04, 2.28),
        )
    # Trailing energy wake fins extending upward behind hilt
    for ang in (0.0, math.pi * 0.5):
        cx, sy = math.cos(ang), math.sin(ang)
        add_quad(
            (-cx * 0.16, -sy * 0.16, 2.20),
            (cx * 0.16, sy * 0.16, 2.20),
            (cx * 0.04, sy * 0.04, 4.45),
            (-cx * 0.04, -sy * 0.04, 4.45),
        )

    make_obj("SpiritSword", bm, make_emissive_mat("VfxSpiritSwordMat", (0.28, 0.92, 1.0, 1.0)))
    export_glb("vfx_spirit_sword.glb")


def _add_branch(
    bm: bmesh.types.BMesh,
    uv_layer,
    pts: list[Vector],
    radii: list[float],
    sides: int = 5,
) -> None:
    rings = []
    for i, p in enumerate(pts):
        if i < len(pts) - 1:
            tangent = (pts[i + 1] - p).normalized()
        else:
            tangent = (p - pts[i - 1]).normalized()
        up = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.8 else Vector((0.0, 1.0, 0.0))
        b1 = tangent.cross(up).normalized()
        b2 = tangent.cross(b1).normalized()
        r = radii[i]
        ring = []
        for s in range(sides):
            ang = s * math.tau / sides
            scale = 1.0 if s % 2 == 0 else 0.62  # crisp star-jagged silhouette!
            v = bm.verts.new(p + (b1 * math.cos(ang) + b2 * math.sin(ang)) * r * scale)
            ring.append(v)
        rings.append(ring)
    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        v0 = i / max(1, len(rings) - 1)
        v1 = (i + 1) / max(1, len(rings) - 1)
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            for loop, uv in zip(f.loops, ((0.0, v0), (1.0, v0), (1.0, v1), (0.0, v1))):
                loop[uv_layer].uv = uv


def build_lightning_bolt() -> None:
    """Dramatic 3D jagged branching forked thunderbolt extending vertically from z=0 to z=11."""
    reset_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    main_pts = [
        Vector((0.0, 0.0, 11.2)),
        Vector((0.45, -0.25, 9.6)),
        Vector((-0.55, 0.35, 8.1)),
        Vector((0.68, -0.18, 6.4)),
        Vector((-0.38, -0.45, 4.9)),
        Vector((0.42, 0.32, 3.3)),
        Vector((-0.24, -0.12, 1.8)),
        Vector((0.0, 0.0, 0.0)),
    ]
    main_r = [0.18, 0.22, 0.20, 0.19, 0.17, 0.15, 0.12, 0.07]
    _add_branch(bm, uv_layer, main_pts, main_r, sides=6)

    # 3 dramatic side forks branching downward
    forks = [
        ([Vector((-0.55, 0.35, 8.1)), Vector((-1.45, 0.72, 6.8)), Vector((-1.10, 1.15, 5.4)), Vector((-1.95, 1.35, 4.0))], [0.11, 0.08, 0.055, 0.025]),
        ([Vector((0.68, -0.18, 6.4)), Vector((1.62, -0.65, 5.0)), Vector((1.28, -0.92, 3.7)), Vector((2.05, -1.12, 2.5))], [0.10, 0.075, 0.05, 0.02]),
        ([Vector((-0.38, -0.45, 4.9)), Vector((-1.18, -1.05, 3.6)), Vector((-1.62, -0.78, 2.2))], [0.09, 0.055, 0.02]),
    ]
    for pts, rads in forks:
        _add_branch(bm, uv_layer, pts, rads, sides=5)

    make_obj("LightningBolt", bm, make_emissive_mat("VfxLightningMat", (0.58, 0.94, 1.0, 1.0)))
    export_glb("vfx_lightning_bolt.glb")


def build_shockwave_dome() -> None:
    """Hemisphere energy dome + outer flared shockwave crown ring."""
    reset_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    segs = 28
    rings = 10
    radius = 2.0
    grid = []
    for r_idx in range(rings + 1):
        v_norm = r_idx / rings
        phi = v_norm * (math.pi * 0.48)
        cr = math.cos(phi) * radius
        cz = math.sin(phi) * radius * 0.72
        row = []
        for s_idx in range(segs + 1):
            u_norm = s_idx / segs
            ang = u_norm * math.tau
            vert = bm.verts.new((math.cos(ang) * cr, math.sin(ang) * cr, cz))
            row.append((vert, u_norm, v_norm))
        grid.append(row)
    for r_idx in range(rings):
        for s_idx in range(segs):
            v00, u00, w00 = grid[r_idx][s_idx]
            v10, u10, w10 = grid[r_idx][s_idx + 1]
            v11, u11, w11 = grid[r_idx + 1][s_idx + 1]
            v01, u01, w01 = grid[r_idx + 1][s_idx]
            f = bm.faces.new((v00, v10, v11, v01))
            for loop, uv in zip(f.loops, ((u00, w00), (u10, w10), (u11, w11), (u01, w01))):
                loop[uv_layer].uv = uv

    # Outer slanted impact shard skirt
    skirt_in = []
    skirt_out = []
    for s_idx in range(segs + 1):
        u_norm = s_idx / segs
        ang = u_norm * math.tau
        flare = 1.0 + 0.14 * math.sin(ang * 8.0)
        skirt_in.append((bm.verts.new((math.cos(ang) * radius * 0.96, math.sin(ang) * radius * 0.96, 0.08)), u_norm, 0.0))
        skirt_out.append((bm.verts.new((math.cos(ang) * radius * 1.48 * flare, math.sin(ang) * radius * 1.48 * flare, 0.36 * flare)), u_norm, 1.0))
    for s_idx in range(segs):
        f = bm.faces.new((skirt_in[s_idx][0], skirt_in[s_idx + 1][0], skirt_out[s_idx + 1][0], skirt_out[s_idx][0]))
        for loop, uv in zip(f.loops, ((skirt_in[s_idx][1], 0.0), (skirt_in[s_idx + 1][1], 0.0), (skirt_out[s_idx + 1][1], 1.0), (skirt_out[s_idx][1], 1.0))):
            loop[uv_layer].uv = uv

    make_obj("ShockwaveDome", bm, make_emissive_mat("VfxShockwaveMat"))
    export_glb("vfx_shockwave_dome.glb")


def build_arrow_streak() -> None:
    """Glowing spirit arrow pointing along -Z (Godot -Y) with swept fins & wind cone."""
    reset_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    pts = [Vector((0.0, 0.0, 0.0)), Vector((0.0, 0.0, 0.55)), Vector((0.0, 0.0, 2.35)), Vector((0.0, 0.0, 2.9))]
    rads = [0.01, 0.11, 0.055, 0.02]
    _add_branch(bm, uv_layer, pts, rads, sides=6)

    # Translucent wind cone sheath near arrowhead
    segs = 12
    c0, c1 = [], []
    for i in range(segs + 1):
        u = i / segs
        a = u * math.tau
        c0.append((bm.verts.new((math.cos(a) * 0.06, math.sin(a) * 0.06, 0.12)), u, 0.0))
        c1.append((bm.verts.new((math.cos(a) * 0.34, math.sin(a) * 0.34, 1.38)), u, 1.0))
    for i in range(segs):
        f = bm.faces.new((c0[i][0], c0[i + 1][0], c1[i + 1][0], c1[i][0]))
        for loop, uv in zip(f.loops, ((c0[i][1], 0.0), (c0[i + 1][1], 0.0), (c1[i + 1][1], 1.0), (c1[i][1], 1.0))):
            loop[uv_layer].uv = uv

    # 3 swept feathered fins at tail
    for k in range(3):
        a = k * math.tau / 3.0
        dx, dy = math.cos(a), math.sin(a)
        verts = [
            bm.verts.new((dx * 0.05, dy * 0.05, 1.95)),
            bm.verts.new((dx * 0.34, dy * 0.34, 2.55)),
            bm.verts.new((dx * 0.28, dy * 0.28, 2.85)),
            bm.verts.new((dx * 0.04, dy * 0.04, 2.48)),
        ]
        f = bm.faces.new(verts)
        for loop, uv in zip(f.loops, ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))):
            loop[uv_layer].uv = uv

    make_obj("ArrowStreak", bm, make_emissive_mat("VfxArrowMat", (0.4, 1.0, 0.65, 1.0)))
    export_glb("vfx_arrow_streak.glb")


def build_talisman_scroll() -> None:
    """Gently S-curved fluttering Daoist talisman paper scroll."""
    reset_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rows_n = 8
    grid = []
    for r in range(rows_n + 1):
        v = r / rows_n
        z = (v - 0.5) * 0.96
        y = math.sin(v * math.tau) * 0.09
        vl = bm.verts.new((-0.24, y, z))
        vr = bm.verts.new((0.24, y, z))
        grid.append(((vl, 0.0, v), (vr, 1.0, v)))
    for r in range(rows_n):
        f = bm.faces.new((grid[r][0][0], grid[r][1][0], grid[r + 1][1][0], grid[r + 1][0][0]))
        for loop, uv in zip(f.loops, ((0.0, grid[r][0][2]), (1.0, grid[r][1][2]), (1.0, grid[r + 1][1][2]), (0.0, grid[r + 1][0][2]))):
            loop[uv_layer].uv = uv
    make_obj("TalismanScroll", bm, make_emissive_mat("VfxTalismanMat", (1.0, 0.85, 0.25, 1.0)))
    export_glb("vfx_talisman_scroll.glb")


def main() -> None:
    build_slash_crescent()
    build_vortex_helix()
    build_spirit_sword()
    build_lightning_bolt()
    build_shockwave_dome()
    build_arrow_streak()
    build_talisman_scroll()
    print("[DONE] All 7 sculpted 3D VFX meshes exported.")


if __name__ == "__main__":
    main()
