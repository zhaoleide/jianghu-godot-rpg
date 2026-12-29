#!/usr/bin/env python3
"""
Retarget 16 real CC0 Quaternius Universal Animation Library (UAL1 + UAL2)
full-body humanoid mocap animations onto our VRoid anime wuxia hero and NPCs
using mathematically exact world-space rest-delta quaternion retargeting.

Preserves all VRoid meshes, textures, face/eye blend/materials, and WuxiaGarment*
skinned robe geometry while replacing the stiff 9-bone procedural clips with
22+ bone grounded locomotion, sword combat combos, dash strikes, jumps, and spells.
"""

import os
import sys
import math
import bpy
from mathutils import Matrix, Vector, Quaternion, Euler

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UAL1_PATH = "/tmp/ual_staging/UAL1_Standard.glb"
UAL2_PATH = "/tmp/ual_staging/UAL2_Standard.glb"

# Top-down hierarchy order so parent pose matrices are always ready before children!
BONE_MAP = [
    ("pelvis", "J_Bip_C_Hips"),
    ("spine_01", "J_Bip_C_Spine"),
    ("spine_02", "J_Bip_C_Chest"),
    ("spine_03", "J_Bip_C_UpperChest"),
    ("neck_01", "J_Bip_C_Neck"),
    ("Head", "J_Bip_C_Head"),
    ("clavicle_l", "J_Bip_L_Shoulder"),
    ("upperarm_l", "J_Bip_L_UpperArm"),
    ("lowerarm_l", "J_Bip_L_LowerArm"),
    ("hand_l", "J_Bip_L_Hand"),
    ("clavicle_r", "J_Bip_R_Shoulder"),
    ("upperarm_r", "J_Bip_R_UpperArm"),
    ("lowerarm_r", "J_Bip_R_LowerArm"),
    ("hand_r", "J_Bip_R_Hand"),
    ("thigh_l", "J_Bip_L_UpperLeg"),
    ("calf_l", "J_Bip_L_LowerLeg"),
    ("foot_l", "J_Bip_L_Foot"),
    ("ball_l", "J_Bip_L_ToeBase"),
    ("thigh_r", "J_Bip_R_UpperLeg"),
    ("calf_r", "J_Bip_R_LowerLeg"),
    ("foot_r", "J_Bip_R_Foot"),
    ("ball_r", "J_Bip_R_ToeBase"),
]

# Right-hand finger curl for gripping weapon hilt cleanly
RIGHT_HAND_FINGERS = [
    "J_Bip_R_Index1", "J_Bip_R_Index2", "J_Bip_R_Index3",
    "J_Bip_R_Middle1", "J_Bip_R_Middle2", "J_Bip_R_Middle3",
    "J_Bip_R_Ring1", "J_Bip_R_Ring2", "J_Bip_R_Ring3",
    "J_Bip_R_Little1", "J_Bip_R_Little2", "J_Bip_R_Little3",
]

HERO_CLIPS = [
    # (source_file, source_action_prefix, output_name, keep_xy_hips, ground_lock)
    (UAL1_PATH, "Idle_Loop", "Idle", False, True),
    (UAL1_PATH, "Sword_Idle", "Sword_Idle", False, True),
    (UAL1_PATH, "Jog_Fwd_Loop", "Jog", False, True),
    (UAL1_PATH, "Sprint_Loop", "Sprint", False, True),
    (UAL1_PATH, "Jump_Start", "Jump_Start", False, False),
    (UAL1_PATH, "Jump_Loop", "Jump_Loop", False, False),
    (UAL2_PATH, "NinjaJump_Idle_Loop", "NinjaJump", False, False),
    (UAL1_PATH, "Sitting_Idle_Loop", "Sit", False, True),
    (UAL1_PATH, "Roll", "Roll", False, True),
    (UAL2_PATH, "Sword_Regular_A", "Combo_A", False, True),
    (UAL2_PATH, "Sword_Regular_B", "Combo_B", False, True),
    (UAL2_PATH, "Sword_Regular_C", "Combo_C", False, True),
    (UAL1_PATH, "Sword_Attack", "Slash", False, True),
    (UAL2_PATH, "Sword_Dash", "Dash_Strike", False, True),
    (UAL2_PATH, "Sword_Heavy_Combo", "Heavy_Combo", False, True),
    (UAL1_PATH, "Spell_Simple_Shoot", "Cast_Spell", False, True),
    (UAL1_PATH, "Hit_Chest", "Hit_React", False, True),
]

NPC_CLIPS = [
    (UAL1_PATH, "Idle_Loop", "Idle", False, True),
    (UAL1_PATH, "Idle_Talking_Loop", "Talk", False, True),
]


def _find_action(prefix: str):
    # Exact match with _Armature suffix or startswith
    for a in bpy.data.actions:
        if a.name == prefix or a.name == prefix + "_Armature":
            return a
    for a in bpy.data.actions:
        if a.name.startswith(prefix):
            return a
    return None


def _clear_pose(arm):
    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)


def _get_rest_rots(arm):
    """Return (arm_local_rots, world_rots) 3x3 dictionaries for all bones."""
    w_rot = arm.matrix_world.to_3x3().normalized()
    arm_rots = {}
    world_rots = {}
    for b in arm.data.bones:
        r_arm = b.matrix_local.to_3x3().normalized()
        arm_rots[b.name] = r_arm
        world_rots[b.name] = (w_rot @ r_arm).normalized()
    return arm_rots, world_rots


def _find_grip_curl_quat(dst_arm, bone_name: str, angle_rad: float) -> Quaternion:
    """Compute local quaternion curling a right-hand finger inward (toward palm / -Z in world T-pose)."""
    b = dst_arm.data.bones.get(bone_name)
    if b is None:
        return Quaternion((1.0, 0.0, 0.0, 0.0))
    # In world T-pose, right hand extends along -X, forward is -Y, down is -Z.
    # Rotating around +Y by -angle curls -X finger tips downward (-Z) into the palm!
    w_rot = dst_arm.matrix_world.to_3x3().normalized()
    world_rot = Matrix.Rotation(-angle_rad, 3, "Y")
    m_rest_w = (w_rot @ b.matrix_local.to_3x3().normalized()).normalized()
    local_rot = m_rest_w.inverted() @ world_rot @ m_rest_w
    return local_rot.to_quaternion().normalized()


def _retarget_clip(src_arm, dst_arm, src_action, out_name: str,
                   src_world_rest: dict, dst_arm_rest: dict, dst_world_rest: dict,
                   src_hips_rest_w: Vector, dst_hips_rest_w: Vector,
                   dst_min_foot_z_w: float,
                   keep_xy_hips: bool, ground_lock: bool, curl_sword_hand: bool):
    scene = bpy.context.scene
    if src_arm.animation_data is None:
        src_arm.animation_data_create()
    src_arm.animation_data.action = src_action

    f_start = int(round(src_action.frame_range[0]))
    f_end = int(round(src_action.frame_range[1]))
    if f_end <= f_start:
        f_end = f_start + 1

    # Sample at 1-frame step for crisp snappy combat, or 2-frame step for long loops > 65 frames
    step = 2 if (f_end - f_start) > 65 else 1
    frames = list(range(f_start, f_end + 1, step))
    if frames[-1] != f_end:
        frames.append(f_end)

    out_action = bpy.data.actions.new(name=out_name)
    out_action.use_fake_user = True
    if dst_arm.animation_data is None:
        dst_arm.animation_data_create()
    dst_arm.animation_data.action = out_action

    _clear_pose(dst_arm)
    hips_scale = dst_hips_rest_w.z / max(src_hips_rest_w.z, 0.01)

    w_src = src_arm.matrix_world.to_3x3().normalized()
    w_dst = dst_arm.matrix_world.to_3x3().normalized()
    w_dst_inv = w_dst.inverted()

    # Pre-build finger curl quats if hero holds weapon
    finger_quats = {}
    if curl_sword_hand:
        for fn in RIGHT_HAND_FINGERS:
            if fn in dst_arm.pose.bones:
                ang = math.radians(62.0 if fn.endswith("1") else (72.0 if fn.endswith("2") else 48.0))
                finger_quats[fn] = _find_grip_curl_quat(dst_arm, fn, ang)

    # Cache mapped pairs that actually exist on both rigs
    active_pairs = [
        (sb, db) for (sb, db) in BONE_MAP
        if sb in src_arm.pose.bones and db in dst_arm.pose.bones
    ]

    # Track previous quaternions per bone for continuous sign (prevent slerp 360° flips!)
    prev_quats = {}

    for frame in frames:
        scene.frame_set(frame)
        bpy.context.view_layer.update()

        dst_pose_arm = {}
        if "Root" in dst_arm_rest:
            dst_pose_arm["Root"] = dst_arm_rest["Root"].copy()

        # 1. Compute exact top-down bone rotations in WORLD space (handles 180° Z-flipped VRoid armatures!)
        for sb, db in active_pairs:
            src_pb = src_arm.pose.bones[sb]
            dst_pb = dst_arm.pose.bones[db]
            dst_bone = dst_arm.data.bones[db]

            r_src_pose_w = (w_src @ src_pb.matrix.to_3x3().normalized()).normalized()
            r_src_rest_w = src_world_rest[sb]
            delta_world = r_src_pose_w @ r_src_rest_w.inverted()

            r_dst_rest_w = dst_world_rest[db]
            r_dst_target_w = (delta_world @ r_dst_rest_w).normalized()
            r_dst_target_arm = (w_dst_inv @ r_dst_target_w).normalized()

            r_dst_rest_arm = dst_arm_rest[db]
            p_bone = dst_bone.parent
            while p_bone is not None and p_bone.name not in dst_pose_arm:
                p_bone = p_bone.parent
            if p_bone is not None:
                r_p_pose_arm = dst_pose_arm[p_bone.name]
                r_p_rest_arm = dst_arm_rest[p_bone.name]
                m_basis = r_dst_rest_arm.inverted() @ r_p_rest_arm @ r_p_pose_arm.inverted() @ r_dst_target_arm
            else:
                m_basis = r_dst_rest_arm.inverted() @ r_dst_target_arm

            q = m_basis.to_quaternion().normalized()
            if db in prev_quats and q.dot(prev_quats[db]) < 0.0:
                q = -q
            prev_quats[db] = q.copy()

            dst_pb.rotation_mode = "QUATERNION"
            dst_pb.rotation_quaternion = q
            dst_pose_arm[db] = r_dst_target_arm

        # 2. Curl right-hand fingers around weapon hilt
        for fn, fq in finger_quats.items():
            fpb = dst_arm.pose.bones[fn]
            fpb.rotation_mode = "QUATERNION"
            fpb.rotation_quaternion = fq

        # 3. Compute grounded pelvis displacement in WORLD space, then project to dst_hips local bone space
        src_hips_pb = src_arm.pose.bones["pelvis"]
        dst_hips_pb = dst_arm.pose.bones["J_Bip_C_Hips"]
        src_hips_pos_w = src_arm.matrix_world @ src_hips_pb.matrix.translation
        disp_w = (src_hips_pos_w - src_hips_rest_w) * hips_scale
        if not keep_xy_hips:
            disp_w.x *= 0.25  # keep natural hip sway, eliminate drift
            disp_w.y = 0.0    # in-place locomotion (Godot CharacterBody3D drives forward velocity!)

        r_hips_rest_w = dst_world_rest["J_Bip_C_Hips"]
        dst_hips_pb.location = r_hips_rest_w.inverted() @ disp_w

        if ground_lock:
            bpy.context.view_layer.update()
            foot_z_vals = []
            for fb_name in ("J_Bip_L_ToeBase", "J_Bip_R_ToeBase", "J_Bip_L_Foot", "J_Bip_R_Foot"):
                fpb = dst_arm.pose.bones.get(fb_name)
                if fpb is not None:
                    foot_z_vals.append((dst_arm.matrix_world @ fpb.head).z)
            if foot_z_vals:
                min_fz = min(foot_z_vals)
                target_floor = max(0.032, dst_min_foot_z_w)
                if min_fz < target_floor:
                    disp_w.z += (target_floor - min_fz)
                    dst_hips_pb.location = r_hips_rest_w.inverted() @ disp_w
                elif out_name in ("Idle", "Sword_Idle", "Talk") and min_fz > target_floor + 0.012:
                    disp_w.z -= (min_fz - target_floor)
                    dst_hips_pb.location = r_hips_rest_w.inverted() @ disp_w

        # Verify first frame limb direction match on Idle / Sword_Idle / Jog
        if frame == frames[0] and out_name in ("Idle", "Sword_Idle", "Jog"):
            bpy.context.view_layer.update()
            s_ua = (src_arm.matrix_world @ src_arm.pose.bones["lowerarm_l"].head) - (
                src_arm.matrix_world @ src_arm.pose.bones["upperarm_l"].head)
            d_ua = (dst_arm.matrix_world @ dst_arm.pose.bones["J_Bip_L_LowerArm"].head) - (
                dst_arm.matrix_world @ dst_arm.pose.bones["J_Bip_L_UpperArm"].head)
            s_th = (src_arm.matrix_world @ src_arm.pose.bones["calf_l"].head) - (
                src_arm.matrix_world @ src_arm.pose.bones["thigh_l"].head)
            d_th = (dst_arm.matrix_world @ dst_arm.pose.bones["J_Bip_L_LowerLeg"].head) - (
                dst_arm.matrix_world @ dst_arm.pose.bones["J_Bip_L_UpperLeg"].head)
            arm_err = math.degrees(s_ua.angle(d_ua))
            leg_err = math.degrees(s_th.angle(d_th))
            print(f"    [VERIFY {out_name}] L_UpperArm err={arm_err:.1f}deg (dst_z={d_ua.z:.3f}), "
                  f"L_Thigh err={leg_err:.1f}deg (dst_y={d_th.y:.3f})")

        # 4. Insert keyframes on mapped bones + fingers
        out_f = frame - f_start
        dst_hips_pb.keyframe_insert(data_path="location", frame=out_f)
        for _sb, db in active_pairs:
            dst_arm.pose.bones[db].keyframe_insert(data_path="rotation_quaternion", frame=out_f)
        if frame == frames[0] or frame == frames[-1]:
            for fn in finger_quats.keys():
                dst_arm.pose.bones[fn].keyframe_insert(data_path="rotation_quaternion", frame=out_f)

    # Set linear interpolation on keyframes for crisp combat timing
    for fc in out_action.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "LINEAR"

    return out_action


def process_character(glb_rel_path: str, clip_specs: list, curl_sword_hand: bool):
    full_path = os.path.join(REPO, glb_rel_path)
    print(f"\n=== Retargeting {glb_rel_path} ({len(clip_specs)} clips) ===")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30

    # 1. Load target VRoid character GLB
    bpy.ops.import_scene.gltf(filepath=full_path)
    dst_objs = set(bpy.data.objects)
    dst_arm = [o for o in dst_objs if o.type == "ARMATURE"][0]

    # Clear old placeholder actions/NLA on target
    if dst_arm.animation_data is not None:
        dst_arm.animation_data.action = None
        for tr in list(dst_arm.animation_data.nla_tracks):
            dst_arm.animation_data.nla_tracks.remove(tr)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)

    _clear_pose(dst_arm)
    bpy.context.view_layer.update()
    dst_arm_rest, dst_world_rest = _get_rest_rots(dst_arm)
    dst_hips_rest_w = dst_arm.matrix_world @ dst_arm.data.bones["J_Bip_C_Hips"].head_local
    dst_min_foot_z_w = min(
        (dst_arm.matrix_world @ dst_arm.data.bones["J_Bip_L_ToeBase"].head_local).z,
        (dst_arm.matrix_world @ dst_arm.data.bones["J_Bip_R_ToeBase"].head_local).z,
    )

    # 2. Import each needed UAL library once and retarget its clips
    needed_files = []
    for spec in clip_specs:
        if spec[0] not in needed_files:
            needed_files.append(spec[0])

    baked_actions = []
    for ual_file in needed_files:
        before_objs = set(bpy.data.objects)
        before_actions = set(bpy.data.actions)
        bpy.ops.import_scene.gltf(filepath=ual_file)
        new_objs = set(bpy.data.objects) - before_objs
        new_actions = set(bpy.data.actions) - before_actions
        src_arm = [o for o in new_objs if o.type == "ARMATURE"][0]

        _clear_pose(src_arm)
        bpy.context.view_layer.update()
        _src_arm_rest, src_world_rest = _get_rest_rots(src_arm)
        src_hips_rest_w = src_arm.matrix_world @ src_arm.data.bones["pelvis"].head_local

        for src_path, prefix, out_name, keep_xy, ground_lock in clip_specs:
            if src_path != ual_file:
                continue
            src_act = None
            for a in new_actions:
                if a.name == prefix or a.name == prefix + "_Armature":
                    src_act = a
                    break
            if src_act is None:
                for a in new_actions:
                    if a.name.startswith(prefix):
                        src_act = a
                        break
            if src_act is None:
                print(f"  WARNING: Clip '{prefix}' not found in {ual_file}!")
                continue
            out_act = _retarget_clip(
                src_arm, dst_arm, src_act, out_name,
                src_world_rest, dst_arm_rest, dst_world_rest,
                src_hips_rest_w, dst_hips_rest_w,
                dst_min_foot_z_w,
                keep_xy, ground_lock, curl_sword_hand
            )
            baked_actions.append(out_act)
            print(f"  [OK] {out_name:14s} <- {src_act.name} (frames={int(out_act.frame_range[1])}, fcurves={len(out_act.fcurves)})")

        # Cleanly remove temporary UAL mannequin & source actions
        for obj in list(new_objs):
            bpy.data.objects.remove(obj, do_unlink=True)
        for act in list(new_actions):
            if act not in baked_actions:
                bpy.data.actions.remove(act)

    # 3. Push every baked action onto its own NLA track so glTF exports ALL clips cleanly!
    dst_arm.animation_data.action = None
    for act in baked_actions:
        tr = dst_arm.animation_data.nla_tracks.new()
        tr.name = act.name
        st = tr.strips.new(act.name, int(act.frame_range[0]), act)
        st.name = act.name
    _clear_pose(dst_arm)
    bpy.context.view_layer.update()

    # 4. Export back to GLB cleanly
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=full_path,
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="",
        export_optimize_animation_size=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    sz_mb = os.path.getsize(full_path) / (1024 * 1024)
    print(f"=== Exported {glb_rel_path}: {sz_mb:.2f} MB, {len(baked_actions)} clips ===")


def main():
    process_character("assets/models/player/hero.glb", HERO_CLIPS, curl_sword_hand=True)
    for npc_glb in [
        "assets/models/npcs/xuanbo_master.glb",
        "assets/models/npcs/daojianxiao.glb",
        "assets/models/npcs/jinxiangyu.glb",
        "assets/models/npcs/weidabao.glb",
    ]:
        process_character(npc_glb, NPC_CLIPS, curl_sword_hand=False)


if __name__ == "__main__":
    main()
