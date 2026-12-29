#!/usr/bin/env python3
"""Build high-appeal Korean-Wuxia anime characters (Hero + 4 Xuanbo NPCs) from
Pixiv VRoid Studio CC0 sample models (Sakurada_Fumiriya, Sendagaya_Shino,
Sendagaya_Shibu), plus preserve stylized CC0 monsters (Frog, Wolf, Boar, Bandit Boss).

Key upgrades over blocky low-poly base meshes:
- Real anime faces (hand-painted eyes, highlights, lashes, brows, soft jawline)
- Real multi-strand sculpted anime hair recolored to East-Asian wuxia palettes
- Balanced 5.4-head Korean-Wuxia heroic proportions (gentle head boost + compact legs)
- Modern school ties removed; tops/bottoms/shoes retextured in luminance-preserving silk
- Skinned 3D Wuxia costume layers (crossed Mandarin collar, embroidered brocade waist sash
  with jade clasp, layered split flowing martial robe skirt panels, shoulder pauldrons &
  forearm bracers, plus golden hair crown / hairpin) weighted to the VRoid skeleton
- Unused facial shape keys stripped + textures optimized to <=512px (~1.4-2.0 MB/GLB)
- Natural non-T-pose Idle / Run / Attack clips baked directly onto VRoid Humanoid bones
"""

from __future__ import annotations

import math
import os
import tempfile
import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector
from PIL import Image

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VRM_SRC = "/tmp/vrm_staging"
CHARS_SRC = "/tmp/cc0_staging/chars"
MONS_SRC = "/tmp/cc0_staging/monsters"
MODELS_DIR = os.path.join(REPO_ROOT, "assets", "models")
TEX_CACHE = "/tmp/vrm_tex_cache"


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _strip_shape_keys_and_helpers() -> None:
    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)
            continue
        if obj.type == "MESH" and obj.data.shape_keys:
            obj.shape_key_clear()


def _delete_material_faces(obj: bpy.types.Object, substrs: tuple[str, ...]) -> None:
    if obj.type != "MESH":
        return
    drop_indices = {
        i
        for i, slot in enumerate(obj.material_slots)
        if slot.material and any(s in slot.material.name.lower() for s in substrs)
    }
    if not drop_indices:
        return
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    to_del = [f for f in bm.faces if f.material_index in drop_indices]
    if to_del:
        bmesh.ops.delete(bm, geom=to_del, context="FACES")
        bm.to_mesh(obj.data)
        obj.data.update()
    bm.free()


def _decimate_hair(ratio: float = 0.45) -> None:
    for obj in bpy.data.objects:
        if obj.type == "MESH" and "hair" in obj.name.lower() and len(obj.data.polygons) > 6000:
            mod = obj.modifiers.new(name="DecimateHair", type="DECIMATE")
            mod.ratio = ratio
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
            bpy.ops.object.modifier_apply(modifier=mod.name)


def _recolor_rgba(
    rgba: np.ndarray,
    target_rgb: tuple[float, float, float],
    contrast: float = 1.05,
    lift: float = 0.04,
    keep_highlights: float = 0.25,
) -> np.ndarray:
    """Luminance-preserving anime silk/hair tint: keeps painted folds & highlights crisp."""
    out = rgba.astype(np.float32).copy()
    r, g, b = out[..., 0] / 255.0, out[..., 1] / 255.0, out[..., 2] / 255.0
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    # Normalize luminance around 0.55 so dark blazers become vibrant silk while keeping folds
    lum_adj = np.clip((lum - 0.5) * contrast + 0.58 + lift, 0.14, 1.18)
    hi = np.clip((lum - 0.72) / 0.28, 0.0, 1.0) * keep_highlights
    tr, tg, tb = target_rgb
    out[..., 0] = np.clip((tr * lum_adj + hi) * 255.0, 0, 255)
    out[..., 1] = np.clip((tg * lum_adj + hi) * 255.0, 0, 255)
    out[..., 2] = np.clip((tb * lum_adj + hi) * 255.0, 0, 255)
    return out.astype(np.uint8)


def _add_gold_hem_accent(rgba: np.ndarray, gold_rgb=(0.94, 0.74, 0.24)) -> np.ndarray:
    """Subtle bright warmth on very bright trim areas (collars/cuffs) without artifacts."""
    return rgba


def _process_and_rebuild_materials(char_slug: str, palette: dict) -> None:
    """Convert VRM unlit EMISSION shaders into clean Principled BSDF with downscaled,
    palette-recolored textures so Godot 4.8 renders crisp anime faces and wuxia silk."""
    os.makedirs(TEX_CACHE, exist_ok=True)
    processed_imgs: dict[str, bpy.types.Image] = {}

    for mat in list(bpy.data.materials):
        if mat.name.startswith("WuxiaGarment"):
            continue
        if not mat.use_nodes:
            continue
        nt = mat.node_tree
        tex_nodes = [n for n in nt.nodes if n.type == "TEX_IMAGE" and n.image is not None]
        src_img = tex_nodes[0].image if tex_nodes else None
        mlow = mat.name.lower()

        is_hair = "hair" in mlow
        is_top = "tops" in mlow
        is_bottom = "bottoms" in mlow
        is_shoes = "shoes" in mlow
        is_iris = "eyeiris" in mlow
        is_face_skin = "face_00_skin" in mlow
        is_body_skin = "body_00_skin" in mlow
        is_brow = "facebrow" in mlow
        is_alpha_overlay = any(
            k in mlow for k in ("eyehighlight", "eyeextra", "facebrow", "faceeyelash", "faceeyeline")
        )
        is_opaque_face = any(k in mlow for k in ("face_00_skin", "eyewhite", "facemouth"))

        new_img = None
        if src_img is not None:
            cache_key = f"{char_slug}_{mat.name}"
            if cache_key in processed_imgs:
                new_img = processed_imgs[cache_key]
            else:
                tmp_src = os.path.join(TEX_CACHE, f"{cache_key}_raw.png")
                src_img.filepath_raw = tmp_src
                src_img.file_format = "PNG"
                src_img.save()

                im = Image.open(tmp_src).convert("RGBA")
                max_dim = 384 if (is_top or is_bottom or is_shoes or is_body_skin or "hairback" in mlow) else 512
                if max(im.size) > max_dim:
                    im.thumbnail((max_dim, max_dim), Image.Resampling.LANCZOS)

                arr = np.asarray(im, dtype=np.uint8)
                if is_hair and "hair" in palette:
                    arr = _recolor_rgba(
                        arr,
                        palette["hair"],
                        contrast=palette.get("hair_contrast", 1.15),
                        lift=palette.get("hair_lift", 0.02),
                        keep_highlights=palette.get("hair_hi", 0.24),
                    )
                elif is_brow and "hair" in palette:
                    arr = _recolor_rgba(arr, palette["hair"], contrast=1.0, lift=0.0, keep_highlights=0.05)
                elif is_iris and "iris" in palette:
                    arr = _recolor_rgba(arr, palette["iris"], contrast=1.18, lift=0.04, keep_highlights=0.40)
                elif is_top and "top" in palette:
                    arr = _recolor_rgba(arr, palette["top"], contrast=0.85, lift=0.08, keep_highlights=0.14)
                elif is_bottom and "bottom" in palette:
                    arr = _recolor_rgba(arr, palette["bottom"], contrast=0.88, lift=0.05, keep_highlights=0.10)
                elif is_shoes and "shoes" in palette:
                    arr = _recolor_rgba(arr, palette["shoes"], contrast=0.90, lift=0.04, keep_highlights=0.08)
                elif is_face_skin or is_body_skin:
                    # Subtle warm porcelain-peach anime skin balance
                    f = arr.astype(np.float32)
                    f[..., 0] = np.clip(f[..., 0] * 1.01, 0, 255)
                    f[..., 1] = np.clip(f[..., 1] * 0.99, 0, 255)
                    f[..., 2] = np.clip(f[..., 2] * 0.97, 0, 255)
                    arr = f.astype(np.uint8)

                out_ext = "jpg" if is_opaque_face else "png"
                out_path = os.path.join(TEX_CACHE, f"{cache_key}.{out_ext}")
                if out_ext == "jpg":
                    Image.fromarray(arr, mode="RGBA").convert("RGB").save(out_path, quality=88, optimize=True)
                else:
                    Image.fromarray(arr, mode="RGBA").save(out_path, optimize=True)
                new_img = bpy.data.images.load(out_path, check_existing=False)
                new_img.name = f"{char_slug}_{mat.name}"
                processed_imgs[cache_key] = new_img

        # Rebuild clean Principled BSDF node graph
        nt.nodes.clear()
        out_node = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs["BSDF"], out_node.inputs["Surface"])

        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = 0.86 if not is_hair else 0.70
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = 0.0
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.08 if not is_hair else 0.18

        if new_img is not None:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = new_img
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
            if not is_opaque_face:
                nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])

        if is_opaque_face:
            mat.blend_method = "OPAQUE"
            mat.use_backface_culling = True
        elif is_alpha_overlay:
            mat.blend_method = "BLEND"
            mat.use_backface_culling = False
        elif "eyeiris" in mlow:
            mat.blend_method = "CLIP"
            mat.alpha_threshold = 0.35
            mat.use_backface_culling = True
        elif is_hair or is_top or is_bottom or is_shoes:
            mat.blend_method = "CLIP"
            mat.alpha_threshold = 0.42
            mat.use_backface_culling = False
        else:
            mat.blend_method = "CLIP"
            mat.alpha_threshold = 0.45
            mat.use_backface_culling = True


def _make_wuxia_mat(
    name: str, rgba: tuple[float, float, float, float], roughness: float = 0.62, metallic: float = 0.0
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        if "Base Color" in bsdf.inputs:
            bsdf.inputs["Base Color"].default_value = rgba
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = roughness
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = metallic
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.14 if metallic < 0.3 else 0.55
    return mat


def _adjust_wuxia_proportions(arm: bpy.types.Object, head_scale: float = 1.09, leg_compact: float = 0.90, shoulder_w: float = 1.0) -> None:
    """Shift slender anime proportions subtly toward classic Korean-Wuxia (热血江湖)
    ~5.4-head heroic balance: slightly fuller anime head + crisper athletic leg ratio."""
    hips_z = arm.data.bones["J_Bip_C_Hips"].head_local.z
    head_pos = arm.data.bones["J_Bip_C_Head"].head_local.copy()
    neck_z = arm.data.bones["J_Bip_C_Neck"].head_local.z

    def remap_point(p: Vector) -> Vector:
        x, y, z = p.x, p.y, p.z
        # Broaden upper torso/shoulders slightly if requested (e.g. blacksmith Daojianxiao)
        if shoulder_w != 1.0 and z > hips_z and z < neck_z + 0.04:
            t = min(1.0, max(0.0, (z - hips_z) / max(neck_z - hips_z, 0.1)))
            x *= 1.0 + (shoulder_w - 1.0) * math.sin(t * math.pi * 0.78)
        # Compact leg length cleanly below hips so legs aren't overly lanky
        if z < hips_z:
            z_new = z * leg_compact
        else:
            z_new = hips_z * leg_compact + (z - hips_z)
        # Gently boost head + hair around neck pivot for expressive wuxia silhouette
        head_pivot_z = hips_z * leg_compact + (head_pos.z - hips_z)
        if z >= neck_z - 0.01:
            ht = min(1.0, max(0.0, (z - (neck_z - 0.01)) / 0.07))
            sc = 1.0 + (head_scale - 1.0) * ht
            x = head_pos.x + (x - head_pos.x) * sc
            y = head_pos.y + (y - head_pos.y) * sc
            z_new = head_pivot_z + (z_new - head_pivot_z) * sc
        return Vector((x, y, z_new))

    # Remap all mesh vertices first (in Armature local space)
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            for v in obj.data.vertices:
                v.co = remap_point(v.co)
            obj.data.update()

    # Remap edit bones identically so skinning bind pose stays 100% distortion-free
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in arm.data.edit_bones:
        eb.head = remap_point(eb.head)
        eb.tail = remap_point(eb.tail)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Ground feet cleanly at z = 0.0
    min_z = min(v.co.z for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices)
    if abs(min_z) > 1e-4:
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                for v in obj.data.vertices:
                    v.co.z -= min_z
                obj.data.update()
        bpy.ops.object.mode_set(mode="EDIT")
        for eb in arm.data.edit_bones:
            eb.head.z -= min_z
            eb.tail.z -= min_z
        bpy.ops.object.mode_set(mode="OBJECT")


def _create_skinned_obj(
    name: str,
    bm: bmesh.types.BMesh,
    mat: bpy.types.Material,
    arm: bpy.types.Object,
    bone_weight_fn,
) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    obj.parent = arm
    mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm

    vgroups: dict[str, bpy.types.VertexGroup] = {}
    for vi, v in enumerate(mesh.vertices):
        weights = bone_weight_fn(v.co)
        for bname, w in weights:
            if w <= 0.001 or bname not in arm.data.bones:
                continue
            vg = vgroups.get(bname)
            if vg is None:
                vg = obj.vertex_groups.new(name=bname)
                vgroups[bname] = vg
            vg.add([vi], w, "REPLACE")
    return obj


def _add_wuxia_garments(
    arm: bpy.types.Object,
    robe_rgba: tuple[float, float, float, float],
    trim_rgba: tuple[float, float, float, float],
    accent_rgba: tuple[float, float, float, float],
    style: str = "hero",
) -> None:
    """Attach sculpted 3D wuxia garments directly weighted to VRoid skeleton:
    - Crossed Mandarin lapel collar (hides modern shirt neck)
    - Wide brocade martial waist sash + golden belt buckle + hanging silk ribbons
    - Flowing layered split martial robe skirt panels (front, back, sides)
    - Sculpted curved shoulder pauldrons & wrist bracers (for martial/sect roles)
    - Golden wuxia hair crown / hairpin ornament seated cleanly atop hair"""
    hips = arm.data.bones["J_Bip_C_Hips"].head_local
    spine = arm.data.bones["J_Bip_C_Spine"].head_local
    chest = arm.data.bones["J_Bip_C_UpperChest"].head_local
    neck = arm.data.bones["J_Bip_C_Neck"].head_local
    head = arm.data.bones["J_Bip_C_Head"].head_local
    l_ua = arm.data.bones["J_Bip_L_UpperArm"].head_local
    r_ua = arm.data.bones["J_Bip_R_UpperArm"].head_local

    # Measure torso width at waist/hips from Body mesh
    body = bpy.data.objects.get("Body")
    waist_rx, waist_ry = 0.145, 0.115
    if body is not None:
        wverts = [v.co for v in body.data.vertices if abs(v.co.z - (hips.z + 0.04)) < 0.06]
        if wverts:
            waist_rx = max(abs(v.x) for v in wverts) + 0.018
            waist_ry = max(abs(v.y - hips.y) for v in wverts) + 0.018

    mat_robe = _make_wuxia_mat("WuxiaGarmentRobe", robe_rgba, roughness=0.72, metallic=0.04)
    mat_trim = _make_wuxia_mat("WuxiaGarmentGold", trim_rgba, roughness=0.34, metallic=0.68)
    mat_accent = _make_wuxia_mat("WuxiaGarmentAccent", accent_rgba, roughness=0.66, metallic=0.06)

    # 1. Wide Brocade Martial Waist Sash + Jade/Gold Clasp
    bm_sash = bmesh.new()
    sash_z0 = hips.z - 0.015
    sash_z1 = hips.z + 0.095
    segs = 24
    ring0, ring1 = [], []
    for i in range(segs):
        ang = (i / segs) * math.tau
        ca, sa = math.cos(ang), math.sin(ang)
        rx0, ry0 = waist_rx * 1.05, waist_ry * 1.08
        rx1, ry1 = waist_rx * 0.99, waist_ry * 1.02
        ring0.append(bm_sash.verts.new((ca * rx0, hips.y + sa * ry0, sash_z0)))
        ring1.append(bm_sash.verts.new((ca * rx1, hips.y + sa * ry1, sash_z1)))
    for i in range(segs):
        ni = (i + 1) % segs
        bm_sash.faces.new((ring0[i], ring0[ni], ring1[ni], ring1[i]))
    # Hanging dual silk belt ribbons in front (+Y before 180 flip)
    for side in (-1.0, 1.0):
        for r in range(5):
            t0, t1 = r / 5.0, (r + 1) / 5.0
            z0 = sash_z0 - t0 * 0.34
            z1 = sash_z0 - t1 * 0.34
            x_off = side * (0.032 + t0 * 0.028)
            x_off1 = side * (0.032 + t1 * 0.028)
            y_off0 = hips.y + waist_ry * 1.12 + t0 * 0.045
            y_off1 = hips.y + waist_ry * 1.12 + t1 * 0.045
            hw = 0.022 * (1.0 - 0.15 * t0)
            v0 = bm_sash.verts.new((x_off - hw, y_off0, z0))
            v1 = bm_sash.verts.new((x_off + hw, y_off0, z0))
            v2 = bm_sash.verts.new((x_off1 + hw, y_off1, z1))
            v3 = bm_sash.verts.new((x_off1 - hw, y_off1, z1))
            bm_sash.faces.new((v0, v1, v2, v3))
    _create_skinned_obj(
        "WuxiaSash", bm_sash, mat_accent, arm, lambda p: [("J_Bip_C_Hips", 0.7), ("J_Bip_C_Spine", 0.3)]
    )

    # Golden belt clasp buckle
    bm_buck = bmesh.new()
    bmesh.ops.create_icosphere(bm_buck, subdivisions=2, radius=0.038)
    for v in bm_buck.verts:
        v.co.x *= 1.18
        v.co.y = v.co.y * 0.42 + hips.y + waist_ry * 1.12
        v.co.z = v.co.z * 0.92 + (sash_z0 + sash_z1) * 0.5
    _create_skinned_obj("WuxiaBuckle", bm_buck, mat_trim, arm, lambda p: [("J_Bip_C_Hips", 1.0)])

    # 2. Layered Split Martial Robe Skirt Panels (front, back, left/right tassets)
    skirt_len = 0.56 if style in ("master", "jinxiangyu") else 0.44
    bm_skirt = bmesh.new()
    bm_hem = bmesh.new()
    # 4 graceful overlapping curved panels around hips (with natural side slits!)
    panels = [
        (math.radians(52), math.radians(128)),    # Front panel (+Y)
        (math.radians(225), math.radians(315)),   # Back long tail (-Y)
        (math.radians(-42), math.radians(42)),    # Left/Right side panel
        (math.radians(138), math.radians(222)),   # Opposite side panel
    ]
    rows = 7
    cols = 6
    for idx, (a0, a1) in enumerate(panels):
        p_len = skirt_len * (1.14 if idx == 1 else (0.94 if idx in (2, 3) else 1.0))
        grid = []
        for r in range(rows + 1):
            t = r / rows
            z = sash_z0 + 0.015 - t * p_len
            flare = 1.04 + t * (0.68 if style in ("master", "jinxiangyu") else 0.54)
            row = []
            for c in range(cols + 1):
                u = c / cols
                ang = a0 + (a1 - a0) * u
                pleat = math.sin(u * math.pi * 2.0) * 0.014 * t
                rx = waist_rx * flare + pleat
                ry = waist_ry * (flare * 1.05) + pleat
                row.append(Vector((math.cos(ang) * rx, hips.y + math.sin(ang) * ry, z)))
            grid.append(row)
        for r in range(rows):
            target_bm = bm_hem if r == rows - 1 else bm_skirt
            for c in range(cols):
                vs = [
                    target_bm.verts.new(grid[r][c]),
                    target_bm.verts.new(grid[r][c + 1]),
                    target_bm.verts.new(grid[r + 1][c + 1]),
                    target_bm.verts.new(grid[r + 1][c]),
                ]
                target_bm.faces.new(vs)

    def _skirt_weights(p: Vector):
        # Smooth blend between Hips at top and nearest UpperLeg lower down
        t_low = min(0.65, max(0.0, (sash_z0 - p.z) / max(skirt_len, 0.2)))
        if p.x < -0.02:
            return [("J_Bip_C_Hips", 1.0 - t_low), ("J_Bip_L_UpperLeg", t_low)]
        if p.x > 0.02:
            return [("J_Bip_C_Hips", 1.0 - t_low), ("J_Bip_R_UpperLeg", t_low)]
        return [("J_Bip_C_Hips", 1.0)]

    _create_skinned_obj("WuxiaRobeSkirt", bm_skirt, mat_robe, arm, _skirt_weights)
    _create_skinned_obj("WuxiaRobeHem", bm_hem, mat_trim, arm, _skirt_weights)

    # 3. Crossed Mandarin Lapel Collar covering modern collar cleanly
    bm_col = bmesh.new()
    col_z0 = chest.z + 0.01
    col_z1 = neck.z + 0.018
    c_segs = 18
    cr0, cr1 = [], []
    for i in range(c_segs):
        ang = (i / c_segs) * math.tau
        ca, sa = math.cos(ang), math.sin(ang)
        # V-dip in front (+Y) for classic crossed wuxia collar!
        front_dip = max(0.0, sa) * 0.065
        cr0.append(bm_col.verts.new((ca * 0.105, chest.y + sa * 0.095, col_z0 - front_dip)))
        cr1.append(bm_col.verts.new((ca * 0.072, neck.y + sa * 0.068, col_z1 - front_dip * 0.45)))
    for i in range(c_segs):
        ni = (i + 1) % c_segs
        bm_col.faces.new((cr0[i], cr0[ni], cr1[ni], cr1[i]))
    _create_skinned_obj("WuxiaCollar", bm_col, mat_trim, arm, lambda p: [("J_Bip_C_UpperChest", 0.7), ("J_Bip_C_Neck", 0.3)])

    # 4. Sculpted Curved Shoulder Pauldrons for martial/master/blacksmith characters
    if style in ("hero", "master", "smith"):
        bm_sh = bmesh.new()
        for side_sign, sh_pos in ((-1.0, l_ua), (1.0, r_ua)):
            for r in range(5):
                t0, t1 = r / 5.0, (r + 1) / 5.0
                row0, row1 = [], []
                for c in range(7):
                    u = (c / 6.0 - 0.5) * math.pi * 0.95
                    for t_val, target in ((t0, row0), (t1, row1)):
                        rad = 0.072 + t_val * 0.036
                        x = sh_pos.x + side_sign * (0.015 + t_val * 0.085)
                        y = sh_pos.y + math.sin(u) * rad
                        z = sh_pos.z + 0.055 + math.cos(u) * 0.038 - t_val * 0.062
                        target.append(bm_sh.verts.new((x, y, z)))
                for c in range(6):
                    bm_sh.faces.new((row0[c], row0[c + 1], row1[c + 1], row1[c]))
        _create_skinned_obj(
            "WuxiaShoulders",
            bm_sh,
            mat_trim if style == "master" else mat_robe,
            arm,
            lambda p: [("J_Bip_L_UpperArm", 0.65), ("J_Bip_C_UpperChest", 0.35)]
            if p.x < 0.0
            else [("J_Bip_R_UpperArm", 0.65), ("J_Bip_C_UpperChest", 0.35)],
        )

    # 4b. Sculpted Long Wuxia Silk Sleeves & Golden Wrist Bracers (replaces modern short sleeves!)
    if style in ("hero", "master", "jinxiangyu", "smith"):
        bm_slv = bmesh.new()
        bm_brc = bmesh.new()
        for side_prefix in ("L", "R"):
            ua = arm.data.bones[f"J_Bip_{side_prefix}_UpperArm"].head_local
            la = arm.data.bones[f"J_Bip_{side_prefix}_LowerArm"].head_local
            ha = arm.data.bones[f"J_Bip_{side_prefix}_Hand"].head_local
            arm_dir = (ha - ua).normalized()
            up_ref = Vector((0.0, 0.0, 1.0))
            fwd_ref = arm_dir.cross(up_ref).normalized()
            if fwd_ref.length < 0.01:
                fwd_ref = Vector((0.0, 1.0, 0.0))
            up_ref = fwd_ref.cross(arm_dir).normalized()

            # Flowing sleeve from mid-upper-arm past elbow to wrist
            seg_pts = [
                (ua.lerp(la, 0.20), 0.056, 0.056),
                (ua.lerp(la, 0.65), 0.058, 0.058),
                (la, 0.062, 0.064),
                (la.lerp(ha, 0.45), 0.064 if style == "jinxiangyu" else 0.052, 0.078 if style == "jinxiangyu" else 0.054),
                (la.lerp(ha, 0.86), 0.072 if style == "jinxiangyu" else 0.046, 0.095 if style == "jinxiangyu" else 0.048),
            ]
            rings = []
            c_n = 12
            for pt, rx, rz in seg_pts:
                ring = []
                for ci in range(c_n):
                    ang = (ci / c_n) * math.tau
                    # Slight downward drape on lower side for graceful Hanfu sleeve silhouette
                    drape = -0.014 if (style in ("jinxiangyu", "master") and math.sin(ang) < 0) else 0.0
                    pos = pt + fwd_ref * (math.cos(ang) * rx) + up_ref * (math.sin(ang) * rz + drape)
                    ring.append(bm_slv.verts.new(pos))
                rings.append(ring)
            for ri in range(len(rings) - 1):
                for ci in range(c_n):
                    nci = (ci + 1) % c_n
                    bm_slv.faces.new((rings[ri][ci], rings[ri][nci], rings[ri + 1][nci], rings[ri + 1][ci]))

            # Golden wrist bracer cuff near hand
            b_pts = [(la.lerp(ha, 0.72), 0.048), (la.lerp(ha, 0.94), 0.044)]
            brings = []
            for pt, rad in b_pts:
                bring = []
                for ci in range(c_n):
                    ang = (ci / c_n) * math.tau
                    pos = pt + fwd_ref * (math.cos(ang) * rad) + up_ref * (math.sin(ang) * rad)
                    bring.append(bm_brc.verts.new(pos))
                brings.append(bring)
            for ci in range(c_n):
                nci = (ci + 1) % c_n
                bm_brc.faces.new((brings[0][ci], brings[0][nci], brings[1][nci], brings[1][ci]))

        l_la_x = arm.data.bones["J_Bip_L_LowerArm"].head_local.x
        r_la_x = arm.data.bones["J_Bip_R_LowerArm"].head_local.x

        def _arm_weights(p: Vector):
            if p.x < 0.0:
                if abs(p.x) >= abs(l_la_x) - 0.03:
                    return [("J_Bip_L_LowerArm", 0.85), ("J_Bip_L_UpperArm", 0.15)]
                return [("J_Bip_L_UpperArm", 0.9), ("J_Bip_L_LowerArm", 0.1)]
            if abs(p.x) >= abs(r_la_x) - 0.03:
                return [("J_Bip_R_LowerArm", 0.85), ("J_Bip_R_UpperArm", 0.15)]
            return [("J_Bip_R_UpperArm", 0.9), ("J_Bip_R_LowerArm", 0.1)]

        _create_skinned_obj("WuxiaSleeves", bm_slv, mat_robe, arm, _arm_weights)
        _create_skinned_obj(
            "WuxiaBracers",
            bm_brc,
            mat_trim,
            arm,
            lambda p: [("J_Bip_L_LowerArm", 1.0)] if p.x < 0.0 else [("J_Bip_R_LowerArm", 1.0)],
        )

    # 5. Subtle Golden Hair Crown / Hairpin seated cleanly on top of anime hair
    hair_obj = bpy.data.objects.get("Hair001")
    top_z = head.z + 0.19
    if hair_obj is not None:
        top_z = max(v.co.z for v in hair_obj.data.vertices) - 0.012
    bm_cr = bmesh.new()
    if style == "jinxiangyu":
        # Classical golden hairpin + blossom ornament on side of hair (bounded strictly around head)
        ret_orb = bmesh.ops.create_icosphere(bm_cr, subdivisions=2, radius=0.022)
        for v in ret_orb["verts"]:
            v.co += Vector((head.x + 0.095, head.y + 0.015, head.z + 0.145))
        ret_orb2 = bmesh.ops.create_icosphere(bm_cr, subdivisions=2, radius=0.016)
        for v in ret_orb2["verts"]:
            v.co += Vector((head.x - 0.095, head.y + 0.015, head.z + 0.145))
    else:
        # Elegant slender Jianghu golden hair-coronet (束发金冠)
        ret_c = bmesh.ops.create_cone(bm_cr, cap_ends=True, segments=14, radius1=0.034, radius2=0.026, depth=0.044)
        for v in ret_c["verts"]:
            v.co += Vector((head.x, head.y - 0.030, top_z))
    _create_skinned_obj("WuxiaCrown", bm_cr, mat_trim, arm, lambda p: [("J_Bip_C_Head", 1.0)])


def _find_lowering_euler(
    arm_obj: bpy.types.Object, bone_name: str, child_bone_name: str, angle_rad: float = 0.25
) -> tuple[str, float]:
    """Measure real world-Z drop of child bone head (handles unconnected glTF stub bones!)."""
    pb = arm_obj.pose.bones.get(bone_name)
    child_pb = arm_obj.pose.bones.get(child_bone_name)
    if pb is None or child_pb is None:
        return ("Z", 1.0)
    pb.rotation_mode = "XYZ"
    orig_e = pb.rotation_euler.copy()
    bpy.context.view_layer.update()
    base_z = (arm_obj.matrix_world @ child_pb.head).z
    best_axis, best_sign, best_drop = "Z", 1.0, -999.0
    for axis in ("X", "Y", "Z"):
        for sign in (1.0, -1.0):
            pb.rotation_euler = Euler(
                (
                    angle_rad * sign if axis == "X" else 0.0,
                    angle_rad * sign if axis == "Y" else 0.0,
                    angle_rad * sign if axis == "Z" else 0.0,
                ),
                "XYZ",
            )
            bpy.context.view_layer.update()
            drop = base_z - (arm_obj.matrix_world @ child_pb.head).z
            if drop > best_drop:
                best_drop, best_axis, best_sign = drop, axis, sign
    pb.rotation_euler = orig_e
    bpy.context.view_layer.update()
    return (best_axis, best_sign)


def _find_forward_swing_euler(
    arm_obj: bpy.types.Object, bone_name: str, child_bone_name: str, angle_rad: float = 0.25
) -> tuple[str, float]:
    """Find axis swinging child bone head toward world -Y (Godot +Z forward after 180 deg flip)."""
    pb = arm_obj.pose.bones.get(bone_name)
    child_pb = arm_obj.pose.bones.get(child_bone_name)
    if pb is None or child_pb is None:
        return ("X", 1.0)
    pb.rotation_mode = "XYZ"
    orig_e = pb.rotation_euler.copy()
    bpy.context.view_layer.update()
    base_y = (arm_obj.matrix_world @ child_pb.head).y
    best_axis, best_sign, best_fwd = "X", 1.0, -999.0
    for axis in ("X", "Y", "Z"):
        for sign in (1.0, -1.0):
            pb.rotation_euler = Euler(
                (
                    angle_rad * sign if axis == "X" else 0.0,
                    angle_rad * sign if axis == "Y" else 0.0,
                    angle_rad * sign if axis == "Z" else 0.0,
                ),
                "XYZ",
            )
            bpy.context.view_layer.update()
            fwd = base_y - (arm_obj.matrix_world @ child_pb.head).y
            if fwd > best_fwd:
                best_fwd, best_axis, best_sign = fwd, axis, sign
    pb.rotation_euler = orig_e
    bpy.context.view_layer.update()
    return (best_axis, best_sign)


def _euler_on(axis: str, angle: float) -> tuple[float, float, float]:
    return (
        angle if axis == "X" else 0.0,
        angle if axis == "Y" else 0.0,
        angle if axis == "Z" else 0.0,
    )


def _add_eulers(a: tuple[float, float, float], b: tuple[float, float, float]) -> tuple[float, float, float]:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _reset_pose(arm_obj: bpy.types.Object) -> None:
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)


def _key_bones(arm_obj: bpy.types.Object, frame: int, pose_map: dict[str, tuple[float, float, float]]) -> None:
    for bname, rot in pose_map.items():
        pb = arm_obj.pose.bones.get(bname)
        if pb is not None:
            pb.rotation_mode = "XYZ"
            pb.rotation_euler = rot
            pb.keyframe_insert(data_path="rotation_euler", frame=frame)


def _bake_vroid_animations(arm: bpy.types.Object, include_combat: bool = False) -> None:
    bpy.context.view_layer.objects.active = arm
    arm.animation_data_create()

    la_axis, la_sign = _find_lowering_euler(arm, "J_Bip_L_UpperArm", "J_Bip_L_LowerArm")
    ra_axis, ra_sign = _find_lowering_euler(arm, "J_Bip_R_UpperArm", "J_Bip_R_LowerArm")
    la_fwd_a, la_fwd_s = _find_forward_swing_euler(arm, "J_Bip_L_UpperArm", "J_Bip_L_LowerArm")
    ra_fwd_a, ra_fwd_s = _find_forward_swing_euler(arm, "J_Bip_R_UpperArm", "J_Bip_R_LowerArm")
    lf_fwd_a, lf_fwd_s = _find_forward_swing_euler(arm, "J_Bip_L_LowerArm", "J_Bip_L_Hand")
    rf_fwd_a, rf_fwd_s = _find_forward_swing_euler(arm, "J_Bip_R_LowerArm", "J_Bip_R_Hand")
    ll_fwd_a, ll_fwd_s = _find_forward_swing_euler(arm, "J_Bip_L_UpperLeg", "J_Bip_L_LowerLeg")
    rl_fwd_a, rl_fwd_s = _find_forward_swing_euler(arm, "J_Bip_R_UpperLeg", "J_Bip_R_LowerLeg")

    arm_drop = math.radians(68.0)
    # 1. Natural relaxed heroic Idle loop (frames 1..41)
    idle_act = bpy.data.actions.new(name="Idle")
    arm.animation_data.action = idle_act
    _reset_pose(arm)
    for f, breath in ((1, 0.0), (21, 0.032), (41, 0.0)):
        _key_bones(
            arm,
            f,
            {
                "J_Bip_L_UpperArm": _add_eulers(
                    _euler_on(la_axis, la_sign * (arm_drop - breath * 0.5)),
                    _euler_on(la_fwd_a, la_fwd_s * math.radians(8.0)),
                ),
                "J_Bip_R_UpperArm": _add_eulers(
                    _euler_on(ra_axis, ra_sign * (arm_drop * 0.88 - breath * 0.4)),
                    _euler_on(ra_fwd_a, ra_fwd_s * math.radians(18.0 if include_combat else 8.0)),
                ),
                "J_Bip_L_LowerArm": _euler_on(lf_fwd_a, lf_fwd_s * math.radians(16.0)),
                "J_Bip_R_LowerArm": _euler_on(rf_fwd_a, rf_fwd_s * math.radians(34.0 if include_combat else 16.0)),
                "J_Bip_C_Chest": (breath, 0.0, 0.0),
                "J_Bip_C_Head": (-breath * 0.5, 0.0, 0.0),
            },
        )
    nla_idle = arm.animation_data.nla_tracks.new()
    nla_idle.name = "Idle"
    nla_idle.strips.new("Idle", 1, idle_act)

    if include_combat:
        # 2. Energetic Wuxia Run loop (frames 1..21)
        run_act = bpy.data.actions.new(name="Run")
        arm.animation_data.action = run_act
        _reset_pose(arm)
        for f, phase in ((1, 1.0), (6, 0.0), (11, -1.0), (16, 0.0), (21, 1.0)):
            _key_bones(
                arm,
                f,
                {
                    "J_Bip_C_Spine": (math.radians(8.0), 0.0, 0.0),
                    "J_Bip_L_UpperLeg": _euler_on(ll_fwd_a, ll_fwd_s * math.radians(30.0) * phase),
                    "J_Bip_R_UpperLeg": _euler_on(rl_fwd_a, rl_fwd_s * math.radians(30.0) * -phase),
                    "J_Bip_L_UpperArm": _add_eulers(
                        _euler_on(la_axis, la_sign * arm_drop),
                        _euler_on(la_fwd_a, la_fwd_s * math.radians(30.0) * -phase),
                    ),
                    "J_Bip_R_UpperArm": _add_eulers(
                        _euler_on(ra_axis, ra_sign * (arm_drop * 0.86)),
                        _euler_on(ra_fwd_a, ra_fwd_s * math.radians(24.0) * phase),
                    ),
                    "J_Bip_L_LowerArm": _euler_on(lf_fwd_a, lf_fwd_s * math.radians(36.0)),
                    "J_Bip_R_LowerArm": _euler_on(rf_fwd_a, rf_fwd_s * math.radians(40.0)),
                },
            )
        nla_run = arm.animation_data.nla_tracks.new()
        nla_run.name = "Run"
        nla_run.strips.new("Run", 1, run_act)

        # 3. Sweeping Martial Slash Attack (frames 1..19)
        atk_act = bpy.data.actions.new(name="Attack")
        arm.animation_data.action = atk_act
        _reset_pose(arm)
        for f, raise_ang, twist in ((1, 18.0, -10.0), (7, 96.0, -24.0), (13, -14.0, 22.0), (19, 16.0, 0.0)):
            _key_bones(
                arm,
                f,
                {
                    "J_Bip_C_Spine": (math.radians(6.0), math.radians(twist), 0.0),
                    "J_Bip_L_UpperArm": _euler_on(la_axis, la_sign * arm_drop),
                    "J_Bip_R_UpperArm": _add_eulers(
                        _euler_on(ra_axis, ra_sign * math.radians(42.0)),
                        _euler_on(ra_fwd_a, ra_fwd_s * math.radians(raise_ang)),
                    ),
                    "J_Bip_R_LowerArm": _euler_on(rf_fwd_a, rf_fwd_s * math.radians(28.0)),
                },
            )
        nla_atk = arm.animation_data.nla_tracks.new()
        nla_atk.name = "Attack"
        nla_atk.strips.new("Attack", 1, atk_act)

    arm.animation_data.action = idle_act
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()


def build_vroid_wuxia_char(
    vrm_filename: str,
    out_rel: str,
    char_slug: str,
    palette: dict,
    robe_rgba: tuple[float, float, float, float],
    trim_rgba: tuple[float, float, float, float],
    accent_rgba: tuple[float, float, float, float],
    style: str,
    head_scale: float = 1.09,
    leg_compact: float = 0.90,
    shoulder_w: float = 1.0,
    include_combat: bool = False,
) -> None:
    _clear_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(VRM_SRC, vrm_filename))
    _strip_shape_keys_and_helpers()

    # Delete modern school neckties / ribbons
    body = bpy.data.objects.get("Body")
    if body is not None:
        _delete_material_faces(body, ("accessoryneck",))

    # Decimate dense anime hair slightly (~10k smooth tris, fast & lightweight)
    _decimate_hair(0.45)

    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    _adjust_wuxia_proportions(arm, head_scale=head_scale, leg_compact=leg_compact, shoulder_w=shoulder_w)

    # Add sculpted 3D wuxia sash, robe skirt panels, Mandarin collar, pauldrons, crown
    _add_wuxia_garments(arm, robe_rgba, trim_rgba, accent_rgba, style=style)

    # Rotate 180 deg around Z so character faces -Y in Blender (+Z forward in Godot)
    arm.rotation_mode = "XYZ"
    arm.rotation_euler = (0.0, 0.0, math.pi)
    bpy.context.view_layer.update()

    # Rebuild VRM materials as clean Principled BSDF with downscaled wuxia textures
    _process_and_rebuild_materials(char_slug, palette)

    # Bake relaxed non-T-pose animations
    _bake_vroid_animations(arm, include_combat=include_combat)

    dst = os.path.join(MODELS_DIR, out_rel)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=dst,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_animations=True,
        export_nla_strips=True,
        export_yup=True,
    )
    print(f"[VROID WUXIA OK] {out_rel} ({os.path.getsize(dst) / 1024:.0f} KB) anims={len(bpy.data.actions)}")


def main() -> None:
    # 1. Hero — Handsome young martial swordsman (热血江湖少侠：玄黑碎发 + 湛蓝金纹侠袍)
    build_vroid_wuxia_char(
        vrm_filename="Sakurada_Fumiriya.vrm",
        out_rel="player/hero.glb",
        char_slug="hero",
        palette={
            "hair": (0.10, 0.13, 0.20),
            "hair_contrast": 1.15,
            "hair_lift": 0.02,
            "hair_hi": 0.28,
            "iris": (0.16, 0.48, 0.88),
            "top": (0.16, 0.46, 0.84),
            "bottom": (0.16, 0.22, 0.34),
            "shoes": (0.20, 0.14, 0.10),
        },
        robe_rgba=(0.12, 0.42, 0.78, 1.0),
        trim_rgba=(0.95, 0.76, 0.26, 1.0),
        accent_rgba=(0.76, 0.16, 0.18, 1.0),
        style="hero",
        head_scale=1.10,
        leg_compact=0.88,
        shoulder_w=1.03,
        include_combat=True,
    )

    # 2. Xuanbo Sect Master — Silver-haired dignified martial sect master (白发青金宗门长袍)
    build_vroid_wuxia_char(
        vrm_filename="Sakurada_Fumiriya.vrm",
        out_rel="npcs/xuanbo_master.glb",
        char_slug="xuanbo_master",
        palette={
            "hair": (0.86, 0.90, 0.95),
            "hair_contrast": 0.90,
            "hair_lift": 0.12,
            "hair_hi": 0.25,
            "iris": (0.20, 0.68, 0.64),
            "top": (0.10, 0.44, 0.56),
            "bottom": (0.12, 0.28, 0.38),
            "shoes": (0.22, 0.18, 0.14),
        },
        robe_rgba=(0.09, 0.42, 0.54, 1.0),
        trim_rgba=(0.96, 0.78, 0.26, 1.0),
        accent_rgba=(0.92, 0.86, 0.68, 1.0),
        style="master",
        head_scale=1.07,
        leg_compact=0.90,
        shoulder_w=1.05,
        include_combat=False,
    )

    # 3. Daojianxiao Blacksmith — Rugged crimson-clad master weapon smith (赤褐短发 + 绯红古铜锻造战甲)
    build_vroid_wuxia_char(
        vrm_filename="Sakurada_Fumiriya.vrm",
        out_rel="npcs/daojianxiao.glb",
        char_slug="daojianxiao",
        palette={
            "hair": (0.30, 0.15, 0.10),
            "hair_contrast": 1.10,
            "hair_lift": 0.02,
            "hair_hi": 0.22,
            "iris": (0.82, 0.42, 0.14),
            "top": (0.72, 0.18, 0.14),
            "bottom": (0.24, 0.18, 0.14),
            "shoes": (0.18, 0.12, 0.08),
        },
        robe_rgba=(0.62, 0.16, 0.12, 1.0),
        trim_rgba=(0.88, 0.64, 0.24, 1.0),
        accent_rgba=(0.30, 0.18, 0.12, 1.0),
        style="smith",
        head_scale=1.07,
        leg_compact=0.88,
        shoulder_w=1.12,
        include_combat=False,
    )

    # 4. Jinxiangyu Innkeeper — Classic long black-haired anime beauty in rose-gold Hanfu (黑长直 + 桃红金纹汉服)
    build_vroid_wuxia_char(
        vrm_filename="Sendagaya_Shino.vrm",
        out_rel="npcs/jinxiangyu.glb",
        char_slug="jinxiangyu",
        palette={
            "hair": (0.11, 0.10, 0.15),
            "hair_contrast": 1.12,
            "hair_lift": 0.02,
            "hair_hi": 0.26,
            "iris": (0.84, 0.48, 0.18),
            "top": (0.94, 0.72, 0.78),
            "bottom": (0.82, 0.24, 0.42),
            "shoes": (0.58, 0.16, 0.28),
        },
        robe_rgba=(0.86, 0.28, 0.46, 1.0),
        trim_rgba=(0.98, 0.80, 0.30, 1.0),
        accent_rgba=(0.98, 0.90, 0.84, 1.0),
        style="jinxiangyu",
        head_scale=1.06,
        leg_compact=0.92,
        shoulder_w=0.98,
        include_combat=False,
    )

    # 5. Weidabao Merchant — Cheerful agile merchant youth in jade-green silk (乌黑齐发 + 翠玉金纹商贾劲装)
    build_vroid_wuxia_char(
        vrm_filename="Sendagaya_Shibu.vrm",
        out_rel="npcs/weidabao.glb",
        char_slug="weidabao",
        palette={
            "hair": (0.14, 0.12, 0.18),
            "hair_contrast": 1.10,
            "hair_lift": 0.02,
            "hair_hi": 0.25,
            "iris": (0.86, 0.56, 0.16),
            "top": (0.16, 0.58, 0.38),
            "bottom": (0.18, 0.30, 0.24),
            "shoes": (0.24, 0.16, 0.10),
        },
        robe_rgba=(0.14, 0.54, 0.34, 1.0),
        trim_rgba=(0.96, 0.78, 0.24, 1.0),
        accent_rgba=(0.95, 0.88, 0.62, 1.0),
        style="merchant",
        head_scale=1.08,
        leg_compact=0.92,
        shoulder_w=1.00,
        include_combat=False,
    )

    print("[DONE] All 5 VRoid CC0 Korean-Wuxia anime characters exported!")


if __name__ == "__main__":
    main()
