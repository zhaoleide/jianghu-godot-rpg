#!/usr/bin/env python3
"""Build rich Blender 4.0.2 East-Asian martial-arts architecture embedding Albedo + Normal maps.
Outputs 9 architectural/prop .glb assets replacing ALL Phase 1 trimesh boxes!"""

from __future__ import annotations

import math
import os
import bmesh
import bpy
from mathutils import Matrix, Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(REPO_ROOT, "assets", "textures")
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "architecture")


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _load_cached_tex(filename: str, max_dim: int = 384) -> str | None:
    src = os.path.join(TEX_DIR, filename)
    if not os.path.exists(src):
        return None
    cache_dir = "/tmp/arch_tex_jpg"
    os.makedirs(cache_dir, exist_ok=True)
    stem = os.path.splitext(filename)[0]
    dst = os.path.join(cache_dir, stem + ".jpg")
    if not os.path.exists(dst):
        from PIL import Image
        im = Image.open(src).convert("RGB")
        im.thumbnail((max_dim, max_dim), Image.Resampling.LANCZOS)
        im.save(dst, format="JPEG", quality=84, optimize=True)
    return dst


def make_mat(
    name: str,
    color=(0.8, 0.8, 0.8, 1.0),
    albedo_file: str | None = None,
    normal_file: str | None = None,
    roughness: float = 0.72,
    metallic: float = 0.0,
    emission: tuple | None = None,
    em_str: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    if albedo_file:
        p = _load_cached_tex(albedo_file, 512)
        if p:
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = bpy.data.images.load(p)
            nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    elif "Base Color" in bsdf.inputs:
        bsdf.inputs["Base Color"].default_value = color
    if normal_file:
        p = _load_cached_tex(normal_file, 512)
        if p:
            nn = nt.nodes.new("ShaderNodeTexImage")
            nn.image = bpy.data.images.load(p)
            nn.image.colorspace_settings.name = "Non-Color"
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.65
            nt.links.new(nn.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    if "Roughness" in bsdf.inputs:
        bsdf.inputs["Roughness"].default_value = roughness
    if "Metallic" in bsdf.inputs:
        bsdf.inputs["Metallic"].default_value = metallic
    if emission and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = emission
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def arch_mats() -> dict[str, bpy.types.Material]:
    return {
        "stone": make_mat("Stone", albedo_file="tex_flagstone_xuanbo.png", normal_file="tex_flagstone_xuanbo_normal.png", roughness=0.80),
        "roof_gold": make_mat("RoofGold", albedo_file="tex_roof_tile_gold.png", normal_file="tex_roof_tile_gold_normal.png", roughness=0.40, metallic=0.12),
        "roof_cyan": make_mat("RoofCyan", albedo_file="tex_roof_tile_cyan.png", normal_file="tex_roof_tile_cyan_normal.png", roughness=0.40, metallic=0.10),
        "wood": make_mat("VermilionWood", albedo_file="tex_wood_vermilion.png", normal_file="tex_wood_vermilion_normal.png", roughness=0.52),
        "plaster": make_mat("PlasterWall", albedo_file="tex_plaster_wall.png", normal_file="tex_plaster_wall_normal.png", roughness=0.82),
        "lantern": make_mat("LanternSilk", (0.86, 0.16, 0.10, 1.0), albedo_file="tex_lantern_red.png", roughness=0.52, emission=(0.95, 0.22, 0.08, 1.0), em_str=0.62),
        "banner": make_mat("XuanboBanner", albedo_file="tex_banner_xuanbo.png", roughness=0.72),
        "gold": make_mat("GildedTrim", (0.94, 0.72, 0.22, 1.0), roughness=0.28, metallic=0.76),
        "dark_wood": make_mat("DarkTimber", (0.24, 0.13, 0.08, 1.0), roughness=0.70),
        "crimson": make_mat("CrimsonLacquer", (0.68, 0.10, 0.10, 1.0), roughness=0.48),
        "marble": make_mat("CarvedMarble", (0.78, 0.75, 0.69, 1.0), roughness=0.62),
        "window": make_mat("WarmLatticeWindow", (0.84, 0.50, 0.18, 1.0), roughness=0.50, emission=(0.92, 0.48, 0.12, 1.0), em_str=0.42),
        "forge_fire": make_mat("ForgeEmbers", (1.0, 0.30, 0.04, 1.0), roughness=0.35, emission=(1.0, 0.34, 0.05, 1.0), em_str=2.2),
        "iron": make_mat("ForgedIron", (0.22, 0.24, 0.28, 1.0), roughness=0.38, metallic=0.82),
        "steel": make_mat("BladeSteel", albedo_file="tex_weapon_steel.png", roughness=0.22, metallic=0.88),
        "jade": make_mat("JadeTrim", (0.20, 0.65, 0.55, 1.0), roughness=0.35, metallic=0.18),
    }


def make_box_uv(bm: bmesh.types.BMesh, uv_layer, size: tuple[float, float, float], center: tuple[float, float, float], tile=(1.0, 1.0), bevel_w: float = 0.0) -> None:
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    bmesh.ops.scale(tmp, verts=tmp.verts, vec=size)
    if bevel_w > 0.0:
        bmesh.ops.bevel(tmp, geom=tmp.edges[:], offset=bevel_w, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.translate(tmp, verts=tmp.verts, vec=center)
    vmap = {v: bm.verts.new(v.co) for v in tmp.verts}
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        n = f.normal
        for l in nf.loops:
            co = l.vert.co
            if abs(n.z) > 0.7:
                l[uv_layer].uv = (co.x * 0.25 * tile[0], co.y * 0.25 * tile[1])
            elif abs(n.x) > 0.7:
                l[uv_layer].uv = (co.y * 0.25 * tile[0], co.z * 0.25 * tile[1])
            else:
                l[uv_layer].uv = (co.x * 0.25 * tile[0], co.z * 0.25 * tile[1])
    tmp.free()


def make_cyl_uv(bm: bmesh.types.BMesh, uv_layer, r0: float, r1: float, h: float, center: tuple[float, float, float], segs=12, rot_x=0.0, rot_y=0.0) -> None:
    tmp = bmesh.new()
    bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=h)
    if rot_x != 0.0:
        bmesh.ops.rotate(tmp, verts=tmp.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rot_x, 3, "X"))
    if rot_y != 0.0:
        bmesh.ops.rotate(tmp, verts=tmp.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rot_y, 3, "Y"))
    bmesh.ops.translate(tmp, verts=tmp.verts, vec=center)
    vmap = {v: bm.verts.new(v.co) for v in tmp.verts}
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        for l in nf.loops:
            dx = l.vert.co.x - center[0]
            dy = l.vert.co.y - center[1]
            u = (math.atan2(dy, dx) / math.tau) + 0.5
            v = (l.vert.co.z - center[2]) / max(h, 0.1) + 0.5
            l[uv_layer].uv = (u * 2.0, v)
    tmp.free()


def commit_bm(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, smooth=False) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def add_bracket_cluster(bm_w: bmesh.types.BMesh, uv_w, bm_g: bmesh.types.BMesh, uv_g, x: float, y: float, z: float) -> None:
    """Traditional Chinese Dougong (斗拱) stepped timber bracket cluster under eaves."""
    make_box_uv(bm_w, uv_w, (0.62, 0.62, 0.22), (x, y, z), bevel_w=0.02)
    make_box_uv(bm_g, uv_g, (0.94, 0.34, 0.20), (x, y, z + 0.20), bevel_w=0.02)
    make_box_uv(bm_g, uv_g, (0.34, 0.94, 0.20), (x, y, z + 0.20), bevel_w=0.02)
    make_box_uv(bm_w, uv_w, (1.28, 0.42, 0.22), (x, y, z + 0.38), bevel_w=0.02)
    make_box_uv(bm_w, uv_w, (0.42, 1.28, 0.22), (x, y, z + 0.38), bevel_w=0.02)


def add_flying_eave_roof(
    prefix: str,
    width: float,
    depth: float,
    base_z: float,
    height: float,
    eave_flare: float,
    roof_mat: bpy.types.Material,
    trim_mat: bpy.types.Material,
    dark_mat: bpy.types.Material,
    ridge_ratio: float = 0.50,
    rib_count: int = 9,
    offset: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    """Curved hip-gable Chinese flying-eave roof with 3D cylindrical tile ribs, ridges & upturned finials!"""
    ox, oy, oz = offset
    hw, hd = width * 0.5, depth * 0.5
    rw = hw * ridge_ratio
    cols, rows = 12, 7

    bm_r = bmesh.new()
    uv_r = bm_r.loops.layers.uv.new("UVMap")
    bm_t = bmesh.new()
    uv_t = bm_t.loops.layers.uv.new("UVMap")
    bm_d = bmesh.new()
    uv_d = bm_d.loops.layers.uv.new("UVMap")

    def roof_pt(u: float, v: float, side: str) -> Vector:
        # Concave classical sag curving steeply near ridge and sweeping flat/upward at eave corners
        sag = (1.0 - v) ** 1.65
        curl = abs(u * 2.0 - 1.0) ** 2.15
        z = base_z + oz + sag * height + curl * (v ** 1.45) * eave_flare
        if side in ("front", "back"):
            span_x = rw + (hw - rw) * v + curl * v * eave_flare * 0.52
            x = ox + (u * 2.0 - 1.0) * span_x
            y = oy + v * hd * (-1.0 if side == "front" else 1.0)
        else:
            span_y = hd * v
            y = oy + (u * 2.0 - 1.0) * span_y
            x = ox + (rw + (hw - rw) * v + curl * 0.15 * eave_flare) * (1.0 if side == "right" else -1.0)
            z += curl * 0.45 * (v ** 1.7) * eave_flare
        return Vector((x, y, z))

    for side in ("front", "back", "right", "left"):
        c_max = cols if side in ("front", "back") else 6
        grid = [[roof_pt(c / c_max, r / rows, side) for c in range(c_max + 1)] for r in range(rows + 1)]
        for r in range(rows):
            for c in range(c_max):
                p00, p10, p11, p01 = grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]
                vs = [bm_r.verts.new(p) for p in (p00, p10, p11, p01)]
                f = bm_r.faces.new(vs)
                u0, u1 = c / c_max * 4.0, (c + 1) / c_max * 4.0
                v0, v1 = r / rows * 2.0, (r + 1) / rows * 2.0
                for lp, uv in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                    lp[uv_r].uv = uv

        # 3D sculpted tile ribs running from ridge down to eave overhang!
        n_ribs = rib_count if side in ("front", "back") else max(4, rib_count // 2)
        for ri in range(n_ribs):
            u_val = (ri + 0.5) / n_ribs
            pts = [roof_pt(u_val, k / 6.0, side) for k in range(7)]
            for k in range(len(pts) - 1):
                pa, pb = pts[k], pts[k + 1]
                mid = (pa + pb) * 0.5 + Vector((0.0, 0.0, 0.05))
                dvec = pb - pa
                seg_len = dvec.length
                if seg_len < 0.05:
                    continue
                rot = dvec.normalized().to_track_quat("Z", "X").to_matrix().to_3x3()
                tmp = bmesh.new()
                bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=False, segments=6, radius1=0.065, radius2=0.075, depth=seg_len + 0.04)
                bmesh.ops.rotate(tmp, verts=tmp.verts, cent=(0, 0, 0), matrix=rot)
                bmesh.ops.translate(tmp, verts=tmp.verts, vec=mid)
                vm = {v: bm_r.verts.new(v.co) for v in tmp.verts}
                for f in tmp.faces:
                    nf = bm_r.faces.new([vm[v] for v in f.verts])
                    for lp in nf.loops:
                        lp[uv_r].uv = (0.5, 0.5)
                tmp.free()

    # Thick soffit underside deck + dark wooden fascia beams
    make_box_uv(bm_d, uv_d, (width * 0.88, depth * 0.88, 0.28), (ox, oy, base_z + oz + 0.14), (2.0, 2.0))
    # Main gilded top ridge beam
    make_box_uv(bm_t, uv_t, (rw * 2.12, 0.42, 0.40), (ox, oy, base_z + oz + height + 0.14), bevel_w=0.06)
    # Sculpted curved dragon-tail ridge finials (吻兽) on both ends
    for sx in (-1.0, 1.0):
        make_box_uv(bm_t, uv_t, (0.36, 0.42, 0.72), (ox + sx * (rw * 1.04), oy, base_z + oz + height + 0.48), bevel_w=0.06)
        make_box_uv(bm_t, uv_t, (0.52, 0.28, 0.34), (ox + sx * (rw * 1.15), oy, base_z + oz + height + 0.82), bevel_w=0.05)

    # 4 corner curved hip ridges tracing diagonal swept corners
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            pts = []
            for k in range(7):
                t = k / 6.0
                p = roof_pt(1.0 if (sx > 0 and sy < 0) or (sx < 0 and sy > 0) else 0.0, t, "front" if sy < 0 else "back")
                pts.append(Vector((ox + abs(p.x - ox) * sx, p.y, p.z + 0.08)))
            for k in range(len(pts) - 1):
                pa, pb = pts[k], pts[k + 1]
                mid = (pa + pb) * 0.5
                dvec = pb - pa
                rot = dvec.normalized().to_track_quat("Z", "X").to_matrix().to_3x3()
                tmp = bmesh.new()
                bmesh.ops.create_cube(tmp, size=1.0)
                bmesh.ops.scale(tmp, verts=tmp.verts, vec=(0.24, 0.24, dvec.length + 0.1))
                bmesh.ops.rotate(tmp, verts=tmp.verts, cent=(0, 0, 0), matrix=rot)
                bmesh.ops.translate(tmp, verts=tmp.verts, vec=mid)
                vm = {v: bm_t.verts.new(v.co) for v in tmp.verts}
                for f in tmp.faces:
                    nf = bm_t.faces.new([vm[v] for v in f.verts])
                    for lp in nf.loops:
                        lp[uv_t].uv = (0.5, 0.5)
                tmp.free()

    commit_bm(f"{prefix}_Tiles", bm_r, roof_mat, smooth=True)
    commit_bm(f"{prefix}_Ridges", bm_t, trim_mat, smooth=False)
    commit_bm(f"{prefix}_Soffit", bm_d, dark_mat, smooth=False)


def add_lantern(bm_l, uv_l, bm_g, uv_g, bm_c, uv_c, pos: Vector, scale=1.0) -> None:
    x, y, z = pos.x, pos.y, pos.z
    make_cyl_uv(bm_l, uv_l, 0.28 * scale, 0.28 * scale, 0.56 * scale, (x, y, z), 12)
    make_cyl_uv(bm_g, uv_g, 0.18 * scale, 0.34 * scale, 0.14 * scale, (x, y, z + 0.32 * scale), 12)
    make_cyl_uv(bm_g, uv_g, 0.22 * scale, 0.12 * scale, 0.12 * scale, (x, y, z - 0.32 * scale), 12)
    make_cyl_uv(bm_c, uv_c, 0.06 * scale, 0.03 * scale, 0.36 * scale, (x, y, z - 0.54 * scale), 8)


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
    print(f"[ARCH OK] {os.path.relpath(path, REPO_ROOT)} ({os.path.getsize(path)} B)")


def build_main_hall() -> None:
    reset_scene()
    m = arch_mats()
    bm_s, bm_w, bm_p, bm_g, bm_d, bm_c, bm_l, bm_win, bm_mb = [bmesh.new() for _ in range(9)]
    uv_s, uv_w, uv_p, uv_g, uv_d, uv_c, uv_l, uv_win, uv_mb = [b.loops.layers.uv.new("UVMap") for b in (bm_s, bm_w, bm_p, bm_g, bm_d, bm_c, bm_l, bm_win, bm_mb)]

    # Multi-tier plinth + grand marble stairs (Blender -Y is front facing +Z in Godot!)
    make_box_uv(bm_s, uv_s, (17.2, 12.2, 0.90), (0, 0, 0.45), (5, 1), bevel_w=0.06)
    make_box_uv(bm_s, uv_s, (15.6, 10.6, 0.65), (0, 0, 1.22), (4.5, 1), bevel_w=0.05)
    for si in range(4):
        make_box_uv(bm_mb, uv_mb, (4.8, 0.58, 0.36), (0, -6.5 + si * 0.46, 0.18 + si * 0.34), (2, 1), bevel_w=0.03)
    # Marble balustrades flanking stairs & terrace edge
    for sx in (-1.0, 1.0):
        make_box_uv(bm_mb, uv_mb, (0.34, 2.2, 0.95), (sx * 2.55, -5.85, 0.95), bevel_w=0.04)
        make_box_uv(bm_mb, uv_mb, (0.48, 0.48, 1.32), (sx * 2.55, -6.85, 0.66), bevel_w=0.05)
        make_box_uv(bm_mb, uv_mb, (5.2, 0.26, 0.85), (sx * 5.2, -5.05, 1.96), bevel_w=0.03)
        for px in (2.8, 5.1, 7.4):
            make_box_uv(bm_mb, uv_mb, (0.38, 0.38, 1.15), (sx * px, -5.05, 2.12), bevel_w=0.04)

    # First & second story plastered halls
    make_box_uv(bm_p, uv_p, (12.8, 8.0, 4.45), (0, 0.35, 3.76), (3.5, 1.2))
    make_box_uv(bm_p, uv_p, (9.4, 5.8, 2.45), (0, 0.30, 7.45), (2.6, 0.9))

    # Recessed grand doors + gilded bronze studs + carved lattice windows with mullions
    make_box_uv(bm_w, uv_w, (3.6, 0.42, 3.4), (0, -3.72, 3.25), bevel_w=0.03)
    make_box_uv(bm_d, uv_d, (2.8, 0.32, 3.0), (0, -3.82, 3.05))
    make_box_uv(bm_win, uv_win, (2.2, 0.22, 1.35), (0, -3.86, 3.55))
    make_box_uv(bm_d, uv_d, (2.3, 0.26, 0.10), (0, -3.90, 3.55))
    for mx in (-0.55, 0.0, 0.55):
        make_box_uv(bm_d, uv_d, (0.09, 0.26, 1.4), (mx, -3.90, 3.55))
    for wx in (-4.4, 4.4):
        make_box_uv(bm_w, uv_w, (2.1, 0.28, 2.1), (wx, -3.70, 3.55), bevel_w=0.03)
        make_box_uv(bm_win, uv_win, (1.65, 0.22, 1.65), (wx, -3.78, 3.55))
        make_box_uv(bm_d, uv_d, (1.72, 0.26, 0.10), (wx, -3.82, 3.55))
        make_box_uv(bm_d, uv_d, (1.72, 0.26, 0.08), (wx, -3.82, 4.02))
        make_box_uv(bm_d, uv_d, (0.10, 0.26, 1.70), (wx, -3.82, 3.55))
    # Upper story glowing windows with crossbars
    for ux in (-2.6, 0.0, 2.6):
        make_box_uv(bm_win, uv_win, (1.5, 0.22, 1.35), (ux, -2.65, 7.35))
        make_box_uv(bm_d, uv_d, (1.72, 0.26, 0.12), (ux, -2.68, 7.35))
        make_box_uv(bm_d, uv_d, (0.10, 0.26, 1.40), (ux, -2.68, 7.35))

    # Gilded dragon plaque over main door
    make_box_uv(bm_g, uv_g, (3.4, 0.32, 1.15), (0, -4.38, 5.25), bevel_w=0.05)
    make_box_uv(bm_c, uv_c, (2.95, 0.36, 0.85), (0, -4.42, 5.25), bevel_w=0.03)

    # 8 tapered vermilion columns with carved stone drum pedestals & Dougong bracket clusters
    for px in (-6.4, -3.2, 3.2, 6.4):
        for py in (-4.2, 4.2):
            make_cyl_uv(bm_mb, uv_mb, 0.44, 0.38, 0.38, (px, py, 1.74), 12)
            make_cyl_uv(bm_w, uv_w, 0.33, 0.29, 4.15, (px, py, 3.82), 14)
            add_bracket_cluster(bm_w, uv_w, bm_g, uv_g, px, py, 5.75)

    # Upper corner columns
    for px in (-4.5, 4.5):
        for py in (-2.7, 2.7):
            make_cyl_uv(bm_w, uv_w, 0.22, 0.20, 2.25, (px, py, 7.45), 10)
            add_bracket_cluster(bm_w, uv_w, bm_g, uv_g, px, py, 8.35)

    # Hanging glowing palace lanterns
    for lx in (-4.8, -1.9, 1.9, 4.8):
        add_lantern(bm_l, uv_l, bm_g, uv_g, bm_c, uv_c, Vector((lx, -4.75, 4.55)), scale=1.08)

    commit_bm("HallStone", bm_s, m["stone"])
    commit_bm("HallMarble", bm_mb, m["marble"])
    commit_bm("HallPlaster", bm_p, m["plaster"])
    commit_bm("HallWood", bm_w, m["wood"])
    commit_bm("HallGold", bm_g, m["gold"])
    commit_bm("HallDarkWood", bm_d, m["dark_wood"])
    commit_bm("HallCrimson", bm_c, m["crimson"])
    commit_bm("HallLanterns", bm_l, m["lantern"])
    commit_bm("HallWindows", bm_win, m["window"])

    add_flying_eave_roof("HallRoofLower", 19.0, 13.6, 5.85, 2.05, 1.25, m["roof_gold"], m["gold"], m["dark_wood"], 0.62, 13)
    add_flying_eave_roof("HallRoofUpper", 13.8, 9.6, 8.55, 2.95, 1.45, m["roof_gold"], m["gold"], m["dark_wood"], 0.48, 11)
    export_glb("xuanbo_main_hall.glb")


def build_paifang() -> None:
    reset_scene()
    m = arch_mats()
    bm_s, bm_mb, bm_w, bm_g, bm_c, bm_l, bm_b = [bmesh.new() for _ in range(7)]
    uv_s, uv_mb, uv_w, uv_g, uv_c, uv_l, uv_b = [b.loops.layers.uv.new("UVMap") for b in (bm_s, bm_mb, bm_w, bm_g, bm_c, bm_l, bm_b)]

    for px in (-5.4, -3.5, 3.5, 5.4):
        is_main = abs(px) < 4.0
        col_h = 6.25 if is_main else 4.95
        # Carved drum stone base
        make_box_uv(bm_s, uv_s, (1.05, 1.25, 0.72), (px, 0, 0.36), bevel_w=0.06)
        make_cyl_uv(bm_mb, uv_mb, 0.42, 0.42, 0.92, (px, -0.58, 0.52), 10, rot_y=math.pi * 0.5)
        make_cyl_uv(bm_mb, uv_mb, 0.42, 0.42, 0.92, (px, 0.58, 0.52), 10, rot_y=math.pi * 0.5)
        make_cyl_uv(bm_w, uv_w, 0.30, 0.26, col_h, (px, 0, 0.52 + col_h * 0.5), 14)
        add_bracket_cluster(bm_w, uv_w, bm_g, uv_g, px, 0, 4.95 if not is_main else 6.18)

    make_box_uv(bm_w, uv_w, (12.2, 0.72, 0.78), (0, 0, 4.82), bevel_w=0.04)
    make_box_uv(bm_w, uv_w, (8.6, 0.76, 0.80), (0, 0, 6.08), bevel_w=0.04)
    make_box_uv(bm_g, uv_g, (3.2, 0.38, 1.24), (0, -0.45, 5.48), bevel_w=0.05)
    make_box_uv(bm_c, uv_c, (2.75, 0.42, 0.92), (0, -0.48, 5.48), bevel_w=0.03)
    for lx in (-2.2, 2.2):
        add_lantern(bm_l, uv_l, bm_g, uv_g, bm_c, uv_c, Vector((lx, -0.58, 4.05)), scale=0.95)
    for bx in (-4.45, 4.45):
        make_box_uv(bm_b, uv_b, (0.95, 0.08, 1.85), (bx, -0.44, 3.45))

    commit_bm("PaifangStone", bm_s, m["stone"])
    commit_bm("PaifangMarble", bm_mb, m["marble"])
    commit_bm("PaifangWood", bm_w, m["wood"])
    commit_bm("PaifangGold", bm_g, m["gold"])
    commit_bm("PaifangCrimson", bm_c, m["crimson"])
    commit_bm("PaifangLanterns", bm_l, m["lantern"])
    commit_bm("PaifangBanners", bm_b, m["banner"])

    add_flying_eave_roof("PaifangRoofMain", 8.4, 3.8, 6.55, 1.55, 0.95, m["roof_gold"], m["gold"], m["dark_wood"], 0.54, 9)
    add_flying_eave_roof("PaifangRoofLeft", 4.6, 3.2, 5.05, 1.15, 0.65, m["roof_cyan"], m["gold"], m["dark_wood"], 0.50, 6, (-4.9, 0.0, 0.0))
    add_flying_eave_roof("PaifangRoofRight", 4.6, 3.2, 5.05, 1.15, 0.65, m["roof_cyan"], m["gold"], m["dark_wood"], 0.50, 6, (4.9, 0.0, 0.0))
    export_glb("xuanbo_paifang.glb")


def build_smith() -> None:
    reset_scene()
    m = arch_mats()
    bm_s, bm_p, bm_w, bm_g, bm_d, bm_l, bm_f, bm_i, bm_st, bm_c = [bmesh.new() for _ in range(10)]
    uv_s, uv_p, uv_w, uv_g, uv_d, uv_l, uv_f, uv_i, uv_st, uv_c = [b.loops.layers.uv.new("UVMap") for b in (bm_s, bm_p, bm_w, bm_g, bm_d, bm_l, bm_f, bm_i, bm_st, bm_c)]

    make_box_uv(bm_s, uv_s, (9.8, 7.6, 0.62), (0, 0, 0.31), (3.5, 2.5), bevel_w=0.05)
    make_box_uv(bm_p, uv_p, (8.4, 0.45, 3.25), (0, 2.85, 2.22), (2.4, 1.0))
    make_box_uv(bm_p, uv_p, (0.45, 5.6, 3.25), (-4.0, 0.30, 2.22), (1.6, 1.0))
    # Stone hearth forge + blazing embers + chimney
    make_box_uv(bm_s, uv_s, (2.6, 2.0, 1.55), (-2.0, 1.45, 1.38), bevel_w=0.06)
    make_box_uv(bm_s, uv_s, (1.25, 1.25, 4.15), (-2.0, 1.65, 4.25), bevel_w=0.05)
    make_box_uv(bm_f, uv_f, (1.35, 0.65, 0.72), (-2.0, 0.65, 1.82), bevel_w=0.06)
    # Anvil on iron-banded oak stump
    make_cyl_uv(bm_d, uv_d, 0.46, 0.48, 0.90, (1.35, -0.55, 1.06), 12)
    make_box_uv(bm_i, uv_i, (1.05, 0.42, 0.38), (1.35, -0.55, 1.68), bevel_w=0.05)
    make_box_uv(bm_i, uv_i, (0.42, 0.24, 0.18), (2.02, -0.55, 1.72), bevel_w=0.04)
    # Weapon display rack with glowing forged blades
    make_box_uv(bm_w, uv_w, (2.5, 0.26, 2.0), (2.4, 1.85, 1.60), bevel_w=0.03)
    for rx in (1.75, 2.40, 3.05):
        make_box_uv(bm_st, uv_st, (0.14, 0.05, 1.65), (rx, 1.68, 1.85), bevel_w=0.01)
        make_box_uv(bm_g, uv_g, (0.30, 0.08, 0.08), (rx, 1.68, 1.15))

    for px in (-3.8, 3.8):
        make_cyl_uv(bm_w, uv_w, 0.25, 0.23, 3.35, (px, -2.55, 2.28), 12)
        add_bracket_cluster(bm_w, uv_w, bm_g, uv_g, px, -2.55, 3.72)
    for lx in (-2.4, 2.4):
        add_lantern(bm_l, uv_l, bm_g, uv_g, bm_c, uv_c, Vector((lx, -3.1, 3.15)), scale=0.92)

    commit_bm("SmithStone", bm_s, m["stone"])
    commit_bm("SmithPlaster", bm_p, m["plaster"])
    commit_bm("SmithWood", bm_w, m["wood"])
    commit_bm("SmithGold", bm_g, m["gold"])
    commit_bm("SmithDarkWood", bm_d, m["dark_wood"])
    commit_bm("SmithLanterns", bm_l, m["lantern"])
    commit_bm("SmithFire", bm_f, m["forge_fire"])
    commit_bm("SmithIron", bm_i, m["iron"])
    commit_bm("SmithSteel", bm_st, m["steel"])
    commit_bm("SmithCrimson", bm_c, m["crimson"])

    add_flying_eave_roof("SmithRoof", 11.4, 8.8, 3.92, 2.15, 1.05, m["roof_cyan"], m["gold"], m["dark_wood"], 0.52, 10)
    export_glb("xuanbo_smith.glb")


def build_inn() -> None:
    reset_scene()
    m = arch_mats()
    bm_s, bm_p, bm_w, bm_g, bm_d, bm_l, bm_win, bm_c = [bmesh.new() for _ in range(8)]
    uv_s, uv_p, uv_w, uv_g, uv_d, uv_l, uv_win, uv_c = [b.loops.layers.uv.new("UVMap") for b in (bm_s, bm_p, bm_w, bm_g, bm_d, bm_l, bm_win, bm_c)]

    make_box_uv(bm_s, uv_s, (11.2, 8.8, 0.72), (0, 0, 0.36), (3.6, 2.4), bevel_w=0.05)
    make_box_uv(bm_p, uv_p, (9.6, 7.2, 3.35), (0, 0, 2.38), (2.8, 1.0))
    make_box_uv(bm_p, uv_p, (8.8, 6.4, 2.95), (0, 0, 5.82), (2.6, 1.0))
    # Carved warm glowing entrance & lattice windows with mullions
    make_box_uv(bm_w, uv_w, (2.4, 0.32, 2.55), (0, -3.62, 1.98), bevel_w=0.03)
    make_box_uv(bm_win, uv_win, (1.85, 0.25, 2.10), (0, -3.68, 1.88))
    make_box_uv(bm_d, uv_d, (1.92, 0.28, 0.10), (0, -3.72, 1.88))
    make_box_uv(bm_d, uv_d, (0.10, 0.28, 2.12), (0, -3.72, 1.88))
    for wx in (-3.0, 3.0):
        make_box_uv(bm_w, uv_w, (1.75, 0.28, 1.48), (wx, -3.62, 2.52), bevel_w=0.02)
        make_box_uv(bm_win, uv_win, (1.35, 0.22, 1.12), (wx, -3.68, 2.52))
        make_box_uv(bm_d, uv_d, (1.42, 0.26, 0.09), (wx, -3.72, 2.52))
        make_box_uv(bm_d, uv_d, (0.09, 0.26, 1.15), (wx, -3.72, 2.52))
        make_box_uv(bm_win, uv_win, (1.35, 0.22, 1.12), (wx, -3.26, 5.82))
        make_box_uv(bm_d, uv_d, (1.42, 0.26, 0.09), (wx, -3.30, 5.82))
        make_box_uv(bm_d, uv_d, (0.09, 0.26, 1.15), (wx, -3.30, 5.82))
    # Wrap-around 2nd story carved wooden balcony railings
    make_box_uv(bm_w, uv_w, (9.8, 0.20, 0.72), (0, -3.85, 5.05), bevel_w=0.02)
    for rx in (-4.4, -2.2, 0.0, 2.2, 4.4):
        make_box_uv(bm_w, uv_w, (0.20, 0.24, 0.92), (rx, -3.85, 5.10), bevel_w=0.02)
    # Hanging wine pennant signboard
    make_box_uv(bm_d, uv_d, (0.14, 1.45, 0.14), (4.85, -3.4, 3.65))
    make_box_uv(bm_c, uv_c, (0.10, 1.18, 1.95), (5.38, -3.4, 2.75), bevel_w=0.02)
    make_box_uv(bm_g, uv_g, (0.14, 0.96, 1.62), (5.38, -3.4, 2.75))

    for px in (-4.5, -2.0, 2.0, 4.5):
        make_cyl_uv(bm_w, uv_w, 0.23, 0.21, 3.4, (px, -3.72, 2.40), 12)
        add_bracket_cluster(bm_w, uv_w, bm_g, uv_g, px, -3.72, 3.92)
    for lx in (-3.2, 3.2):
        add_lantern(bm_l, uv_l, bm_g, uv_g, bm_c, uv_c, Vector((lx, -4.25, 3.35)), scale=0.95)

    commit_bm("InnStone", bm_s, m["stone"])
    commit_bm("InnPlaster", bm_p, m["plaster"])
    commit_bm("InnWood", bm_w, m["wood"])
    commit_bm("InnGold", bm_g, m["gold"])
    commit_bm("InnDarkWood", bm_d, m["dark_wood"])
    commit_bm("InnLanterns", bm_l, m["lantern"])
    commit_bm("InnWindows", bm_win, m["window"])
    commit_bm("InnCrimson", bm_c, m["crimson"])

    add_flying_eave_roof("InnRoofLower", 12.2, 9.6, 4.10, 1.35, 0.85, m["roof_cyan"], m["gold"], m["dark_wood"], 0.62, 10)
    add_flying_eave_roof("InnRoofUpper", 11.2, 8.8, 7.05, 2.15, 1.05, m["roof_cyan"], m["gold"], m["dark_wood"], 0.48, 10)
    export_glb("xuanbo_inn.glb")


def build_lantern_post() -> None:
    reset_scene()
    m = arch_mats()
    bm_s, bm_w, bm_g, bm_l, bm_c = [bmesh.new() for _ in range(5)]
    uv_s, uv_w, uv_g, uv_l, uv_c = [b.loops.layers.uv.new("UVMap") for b in (bm_s, bm_w, bm_g, bm_l, bm_c)]
    make_cyl_uv(bm_s, uv_s, 0.42, 0.34, 0.42, (0, 0, 0.21), 8)
    make_cyl_uv(bm_w, uv_w, 0.11, 0.085, 3.30, (0, 0, 1.98), 10)
    make_box_uv(bm_w, uv_w, (1.02, 0.12, 0.14), (0.44, 0, 3.34), bevel_w=0.02)
    make_box_uv(bm_g, uv_g, (0.28, 0.18, 0.18), (0.0, 0, 3.55), bevel_w=0.03)
    add_lantern(bm_l, uv_l, bm_g, uv_g, bm_c, uv_c, Vector((0.78, 0, 2.86)), scale=1.02)
    commit_bm("PostStone", bm_s, m["stone"])
    commit_bm("PostWood", bm_w, m["wood"])
    commit_bm("PostGold", bm_g, m["gold"])
    commit_bm("PostLantern", bm_l, m["lantern"])
    commit_bm("PostTassel", bm_c, m["crimson"])
    export_glb("xuanbo_lantern_post.glb")


def build_banner() -> None:
    reset_scene()
    m = arch_mats()
    bm_s, bm_w, bm_g, bm_b = [bmesh.new() for _ in range(4)]
    uv_s, uv_w, uv_g, uv_b = [b.loops.layers.uv.new("UVMap") for b in (bm_s, bm_w, bm_g, bm_b)]
    make_cyl_uv(bm_s, uv_s, 0.46, 0.36, 0.46, (0, 0, 0.23), 8)
    make_cyl_uv(bm_w, uv_w, 0.085, 0.068, 4.40, (0, 0, 2.42), 10)
    make_cyl_uv(bm_g, uv_g, 0.09, 0.015, 0.45, (0, 0, 4.78), 8)
    make_box_uv(bm_g, uv_g, (1.35, 0.10, 0.10), (0.66, 0, 4.22), bevel_w=0.02)
    # Rippled curved 3D silk cloth banner!
    rows_n, cols_n = 10, 5
    grid = []
    for r in range(rows_n + 1):
        v = r / rows_n
        z = 4.16 - v * 2.15
        row = []
        for c in range(cols_n + 1):
            u = c / cols_n
            x = 0.08 + u * 1.15
            y = math.sin(v * math.tau * 0.85 + u * 1.1) * (0.04 + 0.16 * v)
            row.append((bm_b.verts.new((x, y, z)), u, 1.0 - v))
        grid.append(row)
    for r in range(rows_n):
        for c in range(cols_n):
            f = bm_b.faces.new((grid[r][c][0], grid[r][c + 1][0], grid[r + 1][c + 1][0], grid[r + 1][c][0]))
            for lp, uv in zip(f.loops, (grid[r][c][1:], grid[r][c + 1][1:], grid[r + 1][c + 1][1:], grid[r + 1][c][1:])):
                lp[uv_b].uv = uv
    commit_bm("BannerStone", bm_s, m["stone"])
    commit_bm("BannerWood", bm_w, m["wood"])
    commit_bm("BannerGold", bm_g, m["gold"])
    commit_bm("BannerCloth", bm_b, m["banner"], smooth=True)
    export_glb("xuanbo_banner.glb")


def build_wall_segment() -> None:
    """Detailed 8m courtyard wall module with stone plinth, pilasters, recessed plaster & curved tiled coping roof."""
    reset_scene()
    m = arch_mats()
    bm_s, bm_p, bm_w, bm_g = [bmesh.new() for _ in range(4)]
    uv_s, uv_p, uv_w, uv_g = [b.loops.layers.uv.new("UVMap") for b in (bm_s, bm_p, bm_w, bm_g)]
    make_box_uv(bm_s, uv_s, (8.1, 1.45, 0.92), (0, 0, 0.46), (2.8, 1.0), bevel_w=0.04)
    make_box_uv(bm_p, uv_p, (7.6, 1.12, 2.25), (0, 0, 2.02), (2.2, 1.0))
    for px in (-3.85, 0.0, 3.85):
        make_box_uv(bm_w, uv_w, (0.48, 1.38, 2.55), (px, 0, 2.06), bevel_w=0.03)
    make_box_uv(bm_w, uv_w, (8.1, 1.34, 0.24), (0, 0, 3.16), bevel_w=0.02)
    commit_bm("WallStone", bm_s, m["stone"])
    commit_bm("WallPlaster", bm_p, m["plaster"])
    commit_bm("WallWood", bm_w, m["wood"])
    bm_g.free()
    add_flying_eave_roof("WallRoof", 8.5, 2.25, 3.22, 0.72, 0.16, m["roof_cyan"], m["gold"], m["dark_wood"], 0.96, 8)
    export_glb("xuanbo_wall_segment.glb")


def build_corner_tower() -> None:
    """2-story East-Asian corner watchtower anchoring the 4 corners of Xuanbo Town."""
    reset_scene()
    m = arch_mats()
    bm_s, bm_p, bm_w, bm_g, bm_win, bm_l, bm_c, bm_d = [bmesh.new() for _ in range(8)]
    uv_s, uv_p, uv_w, uv_g, uv_win, uv_l, uv_c, uv_d = [b.loops.layers.uv.new("UVMap") for b in (bm_s, bm_p, bm_w, bm_g, bm_win, bm_l, bm_c, bm_d)]
    make_box_uv(bm_s, uv_s, (5.8, 5.8, 3.4), (0, 0, 1.7), (2.2, 1.4), bevel_w=0.08)
    make_box_uv(bm_p, uv_p, (4.8, 4.8, 2.7), (0, 0, 4.75), (1.8, 1.0))
    for sx in (-2.2, 2.2):
        for sy in (-2.2, 2.2):
            make_cyl_uv(bm_w, uv_w, 0.22, 0.20, 2.8, (sx, sy, 4.8), 10)
            add_bracket_cluster(bm_w, uv_w, bm_g, uv_g, sx, sy, 6.0)
    make_box_uv(bm_win, uv_win, (1.4, 5.05, 1.2), (0, 0, 4.8))
    make_box_uv(bm_win, uv_win, (5.05, 1.4, 1.2), (0, 0, 4.8))
    make_box_uv(bm_d, uv_d, (1.52, 5.14, 0.10), (0, 0, 4.8))
    make_box_uv(bm_d, uv_d, (0.10, 5.14, 1.28), (0, 0, 4.8))
    make_box_uv(bm_d, uv_d, (5.14, 1.52, 0.10), (0, 0, 4.8))
    make_box_uv(bm_d, uv_d, (5.14, 0.10, 1.28), (0, 0, 4.8))
    for sx in (-2.6, 2.6):
        add_lantern(bm_l, uv_l, bm_g, uv_g, bm_c, uv_c, Vector((sx, -2.6, 5.2)), scale=0.82)
    commit_bm("TowerStone", bm_s, m["stone"])
    commit_bm("TowerPlaster", bm_p, m["plaster"])
    commit_bm("TowerWood", bm_w, m["wood"])
    commit_bm("TowerGold", bm_g, m["gold"])
    commit_bm("TowerWindows", bm_win, m["window"])
    commit_bm("TowerLanterns", bm_l, m["lantern"])
    commit_bm("TowerCrimson", bm_c, m["crimson"])
    commit_bm("TowerMullions", bm_d, m["dark_wood"])
    add_flying_eave_roof("TowerRoofLower", 7.2, 7.2, 3.45, 0.95, 0.55, m["roof_cyan"], m["gold"], m["dark_wood"], 0.65, 6)
    add_flying_eave_roof("TowerRoofUpper", 6.8, 6.8, 6.18, 2.35, 1.05, m["roof_gold"], m["gold"], m["dark_wood"], 0.22, 6)
    export_glb("xuanbo_corner_tower.glb")


def build_signpost() -> None:
    """Traditional wooden road signpost with carved post, signboard & curved tiled rain-cap roof."""
    reset_scene()
    m = arch_mats()
    bm_s, bm_w, bm_g, bm_d = [bmesh.new() for _ in range(4)]
    uv_s, uv_w, uv_g, uv_d = [b.loops.layers.uv.new("UVMap") for b in (bm_s, bm_w, bm_g, bm_d)]
    make_cyl_uv(bm_s, uv_s, 0.28, 0.22, 0.34, (0, 0, 0.17), 8)
    make_box_uv(bm_d, uv_d, (0.20, 0.20, 2.55), (0, 0, 1.45), bevel_w=0.02)
    make_box_uv(bm_w, uv_w, (2.35, 0.16, 0.72), (0, -0.14, 1.92), bevel_w=0.03)
    make_box_uv(bm_g, uv_g, (2.15, 0.18, 0.52), (0, -0.15, 1.92), bevel_w=0.02)
    commit_bm("SignStone", bm_s, m["stone"])
    commit_bm("SignWood", bm_w, m["wood"])
    commit_bm("SignGold", bm_g, m["gold"])
    commit_bm("SignDark", bm_d, m["dark_wood"])
    add_flying_eave_roof("SignCapRoof", 2.95, 1.15, 2.48, 0.48, 0.22, m["roof_cyan"], m["gold"], m["dark_wood"], 0.72, 5)
    export_glb("xuanbo_signpost.glb")


def main() -> None:
    build_main_hall()
    build_paifang()
    build_smith()
    build_inn()
    build_lantern_post()
    build_banner()
    build_wall_segment()
    build_corner_tower()
    build_signpost()
    print("[DONE] All 9 Blender architectural assets exported.")


if __name__ == "__main__":
    main()
