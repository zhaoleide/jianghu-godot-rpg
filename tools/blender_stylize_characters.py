#!/usr/bin/env python3
"""Stylize Quaternius CC0 rigged characters & monsters into vibrant Korean-wuxia palettes.
Fixes Adventurer.glb 180-deg flip & Z=-5.24 offset, bakes natural martial Idle/Run/Attack
animations onto modular rigs so zero characters stand in stiff T-pose, and preserves all
existing monster animations intact!"""

from __future__ import annotations

import math
import os
import bpy
from mathutils import Euler, Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS_SRC = "/tmp/cc0_staging/chars"
MONS_SRC = "/tmp/cc0_staging/monsters"
MODELS_DIR = os.path.join(REPO_ROOT, "assets", "models")


def set_mat_color(
    mat_name_sub: str,
    rgba: tuple[float, float, float, float],
    roughness=0.62,
    metallic=0.0,
    em_str=0.0,
    exact=False,
) -> None:
    for mat in bpy.data.materials:
        hit = (mat.name == mat_name_sub) if exact else (mat_name_sub.lower() in mat.name.lower())
        if not hit:
            continue
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if not bsdf:
            continue
        if "Base Color" in bsdf.inputs and not bsdf.inputs["Base Color"].is_linked:
            bsdf.inputs["Base Color"].default_value = rgba
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = roughness
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = metallic
        if em_str > 0.0 and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = rgba
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = em_str


def cleanup_helper_meshes(drop_names: tuple[str, ...] = ("Icosphere",)) -> None:
    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and any(obj.name.startswith(p) for p in drop_names):
            bpy.data.objects.remove(obj, do_unlink=True)


def measure_world_bounds() -> tuple[float, float, float]:
    deps = bpy.context.evaluated_depsgraph_get()
    zs: list[float] = []
    ys: list[float] = []
    for o in bpy.data.objects:
        if o.type == "MESH":
            eo = o.evaluated_get(deps)
            m = eo.to_mesh()
            for v in m.vertices:
                w = eo.matrix_world @ v.co
                zs.append(w.z)
                ys.append(w.y)
            eo.to_mesh_clear()
    if not zs:
        return (0.0, 0.0, 0.0)
    return (min(zs), max(zs), sum(ys) / len(ys))


def recenter_adventurer() -> None:
    """Fix Adventurer.glb: shift armature edit bones, skinned mesh vertices, and *_end empties
    so feet sit cleanly at origin (glTF Y=[0.00, 1.86]) matching other Quaternius NPCs,
    and rotate RootNode 180 deg around Z so it faces -Y (Godot +Z)."""
    arm = bpy.data.objects.get("CharacterArmature")
    if arm is None or arm.type != "ARMATURE":
        return
    # In CharacterArmature local space, +Y points downward (Head≈0.034, Feet≈0.053)
    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
    max_y = max(v.co.y for o in mesh_objs for v in o.data.vertices)
    all_zs = [v.co.z for o in mesh_objs for v in o.data.vertices]
    mean_z = sum(all_zs) / len(all_zs)
    shift = Vector((0.0, max_y, mean_z))

    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in arm.data.edit_bones:
        eb.head -= shift
        eb.tail -= shift
    bpy.ops.object.mode_set(mode="OBJECT")

    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)

    for o in mesh_objs:
        for v in o.data.vertices:
            v.co -= shift
        o.data.update()

    for o in bpy.data.objects:
        if o.type == "EMPTY" and o.parent == arm:
            o.location -= shift

    root = bpy.data.objects.get("RootNode")
    if root is not None:
        root.rotation_mode = "XYZ"
        root.rotation_euler = (0.0, 0.0, math.pi)
        root.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()


def _find_lowering_euler(arm_obj: bpy.types.Object, bone_name: str, angle_rad: float = 0.25) -> tuple[str, float]:
    """Programmatically find which local rotation axis lowers bone tail in world Z."""
    pb = arm_obj.pose.bones.get(bone_name)
    if pb is None:
        return ("X", 1.0)
    pb.rotation_mode = "XYZ"
    orig_e = pb.rotation_euler.copy()
    bpy.context.view_layer.update()
    base_z = (arm_obj.matrix_world @ pb.tail).z
    best_axis = "X"
    best_sign = 1.0
    best_drop = -999.0
    for axis in ("X", "Y", "Z"):
        for sign in (1.0, -1.0):
            pb.rotation_euler = Euler((
                angle_rad * sign if axis == "X" else 0.0,
                angle_rad * sign if axis == "Y" else 0.0,
                angle_rad * sign if axis == "Z" else 0.0,
            ), "XYZ")
            bpy.context.view_layer.update()
            new_z = (arm_obj.matrix_world @ pb.tail).z
            drop = base_z - new_z
            if drop > best_drop:
                best_drop = drop
                best_axis = axis
                best_sign = sign
    pb.rotation_euler = orig_e
    bpy.context.view_layer.update()
    return (best_axis, best_sign)


def _find_forward_swing_euler(arm_obj: bpy.types.Object, bone_name: str, angle_rad: float = 0.25) -> tuple[str, float]:
    """Find which local axis swings a limb forward (-Y in Blender / +Z in Godot)."""
    pb = arm_obj.pose.bones.get(bone_name)
    if pb is None:
        return ("X", 1.0)
    pb.rotation_mode = "XYZ"
    orig_e = pb.rotation_euler.copy()
    bpy.context.view_layer.update()
    base_y = (arm_obj.matrix_world @ pb.tail).y
    best_axis = "X"
    best_sign = 1.0
    best_fwd = -999.0
    for axis in ("X", "Y", "Z"):
        for sign in (1.0, -1.0):
            pb.rotation_euler = Euler((
                angle_rad * sign if axis == "X" else 0.0,
                angle_rad * sign if axis == "Y" else 0.0,
                angle_rad * sign if axis == "Z" else 0.0,
            ), "XYZ")
            bpy.context.view_layer.update()
            new_y = (arm_obj.matrix_world @ pb.tail).y
            fwd = base_y - new_y
            if fwd > best_fwd:
                best_fwd = fwd
                best_axis = axis
                best_sign = sign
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


def bake_modular_animations(include_combat: bool = False) -> None:
    """Bake natural non-T-pose Idle (and optional Run + Attack) clips pushed to NLA tracks."""
    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if not arms:
        return
    arm = arms[0]
    bpy.context.view_layer.objects.active = arm
    arm.animation_data_create()

    la_axis, la_sign = _find_lowering_euler(arm, "UpperArm.L")
    ra_axis, ra_sign = _find_lowering_euler(arm, "UpperArm.R")
    ll_fwd_axis, ll_fwd_sign = _find_forward_swing_euler(arm, "UpperLeg.L")
    rl_fwd_axis, rl_fwd_sign = _find_forward_swing_euler(arm, "UpperLeg.R")
    lf_fwd_axis, lf_fwd_sign = _find_forward_swing_euler(arm, "LowerArm.L")
    rf_fwd_axis, rf_fwd_sign = _find_forward_swing_euler(arm, "LowerArm.R")
    la_fwd_axis, la_fwd_sign = _find_forward_swing_euler(arm, "UpperArm.L")
    ra_fwd_axis, ra_fwd_sign = _find_forward_swing_euler(arm, "UpperArm.R")

    arm_drop = math.radians(58.0)
    # 1. Relaxed heroic Idle loop (frames 1..41)
    idle_act = bpy.data.actions.new(name="Idle")
    arm.animation_data.action = idle_act
    _reset_pose(arm)
    for f, breath in ((1, 0.0), (21, 0.045), (41, 0.0)):
        _key_bones(arm, f, {
            "UpperArm.L": _euler_on(la_axis, la_sign * (arm_drop - breath * 0.6)),
            "UpperArm.R": _add_eulers(
                _euler_on(ra_axis, ra_sign * (arm_drop * 0.88 - breath * 0.5)),
                _euler_on(ra_fwd_axis, ra_fwd_sign * math.radians(14.0)),
            ),
            "LowerArm.L": _euler_on(lf_fwd_axis, lf_fwd_sign * math.radians(18.0)),
            "LowerArm.R": _euler_on(rf_fwd_axis, rf_fwd_sign * math.radians(32.0)),
            "Chest": (breath, 0.0, 0.0),
            "Head": (-breath * 0.6, 0.0, 0.0),
        })
    nla_idle = arm.animation_data.nla_tracks.new()
    nla_idle.name = "Idle"
    nla_idle.strips.new("Idle", 1, idle_act)

    if include_combat:
        # 2. Energetic Run loop (frames 1..21)
        run_act = bpy.data.actions.new(name="Run")
        arm.animation_data.action = run_act
        _reset_pose(arm)
        for f, phase in ((1, 1.0), (6, 0.0), (11, -1.0), (16, 0.0), (21, 1.0)):
            _key_bones(arm, f, {
                "Torso": (math.radians(10.0), 0.0, 0.0),
                "UpperLeg.L": _euler_on(ll_fwd_axis, ll_fwd_sign * math.radians(34.0) * phase),
                "UpperLeg.R": _euler_on(rl_fwd_axis, rl_fwd_sign * math.radians(34.0) * -phase),
                "UpperArm.L": _add_eulers(
                    _euler_on(la_axis, la_sign * arm_drop),
                    _euler_on(la_fwd_axis, la_fwd_sign * math.radians(36.0) * -phase),
                ),
                "UpperArm.R": _add_eulers(
                    _euler_on(ra_axis, ra_sign * (arm_drop * 0.85)),
                    _euler_on(ra_fwd_axis, ra_fwd_sign * math.radians(28.0) * phase),
                ),
                "LowerArm.L": _euler_on(lf_fwd_axis, lf_fwd_sign * math.radians(38.0)),
                "LowerArm.R": _euler_on(rf_fwd_axis, rf_fwd_sign * math.radians(40.0)),
            })
        nla_run = arm.animation_data.nla_tracks.new()
        nla_run.name = "Run"
        nla_run.strips.new("Run", 1, run_act)

        # 3. Sweeping Attack slash arc (frames 1..19)
        atk_act = bpy.data.actions.new(name="Attack")
        arm.animation_data.action = atk_act
        _reset_pose(arm)
        for f, raise_ang, twist in ((1, 20.0, -10.0), (7, 105.0, -28.0), (13, -15.0, 26.0), (19, 14.0, 0.0)):
            _key_bones(arm, f, {
                "Torso": (math.radians(6.0), math.radians(twist), 0.0),
                "UpperArm.L": _euler_on(la_axis, la_sign * arm_drop),
                "UpperArm.R": _add_eulers(
                    _euler_on(ra_axis, ra_sign * math.radians(38.0)),
                    _euler_on(ra_fwd_axis, ra_fwd_sign * math.radians(raise_ang)),
                ),
                "LowerArm.R": _euler_on(rf_fwd_axis, rf_fwd_sign * math.radians(28.0)),
            })
        nla_atk = arm.animation_data.nla_tracks.new()
        nla_atk.name = "Attack"
        nla_atk.strips.new("Attack", 1, atk_act)

    # Set Idle frame 1 as default active pose so rest export matches relaxed stance
    arm.animation_data.action = idle_act
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()


def export_rigged(out_rel: str, with_anims: bool = True) -> None:
    dst = os.path.join(MODELS_DIR, out_rel)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=dst,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_animations=with_anims,
        export_nla_strips=True,
        export_yup=True,
    )
    min_z, max_z, mean_y = measure_world_bounds()
    print(f"[CHAR/MOB OK] {out_rel} ({os.path.getsize(dst)} B) anims={len(bpy.data.actions)} z=[{min_z:.2f},{max_z:.2f}] y={mean_y:.2f}")


def build_hero() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHARS_SRC, "Adventurer.glb"))
    cleanup_helper_meshes(("Icosphere",))
    recenter_adventurer()
    # Delete Backpack AFTER recentering so root shift matches weidabao.glb (z=[0, 1.86])
    cleanup_helper_meshes(("Backpack",))
    set_mat_color("Green", (0.10, 0.38, 0.78, 1.0), 0.56, exact=True)
    set_mat_color("LightGreen", (0.94, 0.94, 0.90, 1.0), 0.65, exact=True)
    set_mat_color("Brown", (0.24, 0.14, 0.10, 1.0), 0.72, exact=True)
    set_mat_color("Brown2", (0.88, 0.66, 0.20, 1.0), 0.34, 0.55, exact=True)
    set_mat_color("Grey", (0.18, 0.24, 0.34, 1.0), 0.62, exact=True)
    set_mat_color("Gold", (0.96, 0.76, 0.24, 1.0), 0.28, 0.78, exact=True)
    set_mat_color("Hair", (0.09, 0.08, 0.11, 1.0), 0.45, exact=True)
    set_mat_color("Eyebrows", (0.09, 0.08, 0.11, 1.0), 0.50, exact=True)
    set_mat_color("Skin", (0.98, 0.84, 0.72, 1.0), 0.62, exact=True)
    bake_modular_animations(include_combat=True)
    # Double-check mesh rest Z: shift RootNode if still offset below ground
    min_z, _max_z, _my = measure_world_bounds()
    if min_z < -0.5:
        rn = bpy.data.objects.get("RootNode")
        if rn is not None:
            rn.location.z -= min_z
            bpy.context.view_layer.update()
    export_rigged("player/hero.glb", with_anims=True)


def build_npcs() -> None:
    # 1. Xuanbo Sect Master (teal & royal gold, silver hair)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHARS_SRC, "King.glb"))
    cleanup_helper_meshes(("Icosphere",))
    set_mat_color("Blue", (0.08, 0.36, 0.48, 1.0), 0.52, exact=True)
    set_mat_color("Beige", (0.94, 0.90, 0.78, 1.0), 0.62, exact=True)
    set_mat_color("Gold", (0.96, 0.74, 0.22, 1.0), 0.28, 0.76, exact=True)
    set_mat_color("Hair_White", (0.86, 0.89, 0.93, 1.0), 0.58, exact=True)
    set_mat_color("Skin", (0.96, 0.82, 0.70, 1.0), 0.62, exact=True)
    bake_modular_animations(include_combat=False)
    export_rigged("npcs/xuanbo_master.glb", with_anims=True)

    # 2. Daojianxiao Blacksmith (vermilion tunic, bronze trim, rugged apron)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHARS_SRC, "Farmer.glb"))
    cleanup_helper_meshes(("Icosphere",))
    set_mat_color("Red", (0.68, 0.14, 0.12, 1.0), 0.58, exact=True)
    set_mat_color("LightBlue", (0.28, 0.18, 0.14, 1.0), 0.72, exact=True)
    set_mat_color("Beige", (0.92, 0.80, 0.58, 1.0), 0.64, exact=True)
    set_mat_color("Brown", (0.26, 0.14, 0.08, 1.0), 0.70, exact=True)
    set_mat_color("Brown2", (0.82, 0.56, 0.22, 1.0), 0.36, 0.50, exact=True)
    set_mat_color("Skin", (0.94, 0.78, 0.64, 1.0), 0.62, exact=True)
    bake_modular_animations(include_combat=False)
    export_rigged("npcs/daojianxiao.glb", with_anims=True)

    # 3. Jinxiangyu Innkeeper (rose-peach silk & cream trim, gold sash)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHARS_SRC, "Medieval.glb"))
    cleanup_helper_meshes(("Icosphere",))
    set_mat_color("White", (0.98, 0.92, 0.88, 1.0), 0.56, exact=True)
    set_mat_color("Brown", (0.82, 0.24, 0.42, 1.0), 0.54, exact=True)
    set_mat_color("LightBrown", (0.94, 0.52, 0.62, 1.0), 0.56, exact=True)
    set_mat_color("DarkBrown", (0.14, 0.10, 0.12, 1.0), 0.48, exact=True)
    set_mat_color("Gold", (0.98, 0.78, 0.28, 1.0), 0.28, 0.76, exact=True)
    set_mat_color("Skin", (0.99, 0.86, 0.78, 1.0), 0.58, exact=True)
    bake_modular_animations(include_combat=False)
    export_rigged("npcs/jinxiangyu.glb", with_anims=True)

    # 4. Weidabao Merchant (emerald jade & gold, keeps merchant backpack!)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHARS_SRC, "Adventurer.glb"))
    cleanup_helper_meshes(("Icosphere",))
    recenter_adventurer()
    set_mat_color("Green", (0.14, 0.52, 0.34, 1.0), 0.58, exact=True)
    set_mat_color("LightGreen", (0.96, 0.88, 0.62, 1.0), 0.60, exact=True)
    set_mat_color("Gold", (0.95, 0.74, 0.20, 1.0), 0.30, 0.72, exact=True)
    set_mat_color("Skin", (0.96, 0.82, 0.70, 1.0), 0.62, exact=True)
    bake_modular_animations(include_combat=False)
    export_rigged("npcs/weidabao.glb", with_anims=True)


def build_monsters() -> None:
    # 1. Giant Spirit Frog (巨臂灵蛙)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MONS_SRC, "Frog.glb"))
    cleanup_helper_meshes(("Icosphere",))
    set_mat_color("Green", (0.16, 0.68, 0.30, 1.0), 0.50, exact=True)
    set_mat_color("Yellow", (0.96, 0.88, 0.42, 1.0), 0.62, exact=True)
    set_mat_color("Red", (0.92, 0.26, 0.20, 1.0), 0.40, em_str=0.45, exact=True)
    export_rigged("enemies/frog.glb", with_anims=True)

    # 2. Steppe Grey Wolf (荒原灰狼)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MONS_SRC, "Wolf.glb"))
    cleanup_helper_meshes(("Icosphere",))
    set_mat_color("Main", (0.44, 0.50, 0.58, 1.0), 0.78, exact=True)
    set_mat_color("Main_Light", (0.86, 0.88, 0.90, 1.0), 0.80, exact=True)
    set_mat_color("Eyes_Black", (1.0, 0.68, 0.14, 1.0), 0.22, em_str=0.6, exact=True)
    export_rigged("enemies/wolf.glb", with_anims=True)

    # 3. Rampaging Wild Boar (狂暴野猪)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MONS_SRC, "Bull.glb"))
    cleanup_helper_meshes(("Icosphere",))
    set_mat_color("Main", (0.44, 0.24, 0.14, 1.0), 0.84, exact=True)
    set_mat_color("Main_Light", (0.28, 0.15, 0.09, 1.0), 0.86, exact=True)
    set_mat_color("Horns", (0.95, 0.90, 0.76, 1.0), 0.36, exact=True)
    set_mat_color("Muzzle", (0.72, 0.42, 0.34, 1.0), 0.70, exact=True)
    set_mat_color("Eye_Black", (0.95, 0.22, 0.16, 1.0), 0.20, em_str=0.7, exact=True)
    for obj in bpy.data.objects:
        if obj.type == "ARMATURE":
            obj.scale = (obj.scale.x * 1.08, obj.scale.y * 0.84, obj.scale.z * 0.78)
    export_rigged("enemies/boar.glb", with_anims=True)

    # 4. Blood-Axe Bandit Boss (血斧山贼首领)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CHARS_SRC, "KnightCharacter.glb"))
    cleanup_helper_meshes(("Icosphere",))
    set_mat_color("Armor", (0.26, 0.12, 0.16, 1.0), 0.32, 0.76, exact=True)
    set_mat_color("Boots", (0.14, 0.10, 0.12, 1.0), 0.56, 0.30, exact=True)
    set_mat_color("Skin", (0.90, 0.74, 0.62, 1.0), 0.62, exact=True)
    export_rigged("enemies/bandit_boss.glb", with_anims=True)


def main() -> None:
    build_hero()
    build_npcs()
    build_monsters()
    print("[DONE] All 9 rigged stylized characters & monsters exported.")


if __name__ == "__main__":
    main()
