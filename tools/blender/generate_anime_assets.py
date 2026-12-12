"""
generate_anime_assets.py
Headless Blender 5.x pipeline that models 14 stylized 3D assets (including GiantRobot,
GiantTRex, AlienUFO, BattleTank, GiantZombie, GiantShark + 8 Anime assets), exports all
14 .fbx files into assets/blender_exports/, writes tools/blender/export_manifest.json,
AND generates src/shared/Data/BlenderModelBlueprints.luau directly from Blender's 3D
transforms so every Blender model materializes immediately in Roblox Studio!
"""

from __future__ import annotations

import json
import math
import os
import sys
from typing import Any, Callable, Dict, List, Tuple

import bmesh
import bpy
from bpy_extras.io_utils import axis_conversion
from mathutils import Euler, Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
EXPORT_DIR = os.path.join(REPO_ROOT, "assets", "blender_exports")
MANIFEST_PATH = os.path.join(os.path.dirname(__file__), "export_manifest.json")
LUAU_BLUEPRINTS_PATH = os.path.join(REPO_ROOT, "src", "shared", "Data", "BlenderModelBlueprints.luau")
MAX_TRIANGLES = 6000

# Pure rotation (+det): Blender (+X Right, +Y Forward, +Z Up) -> Roblox (+X Right, +Y Up, -Z Forward)
M_CONV: Matrix = axis_conversion(from_forward="Y", from_up="Z", to_forward="-Z", to_up="Y").to_4x4()
M_CONV_INV: Matrix = M_CONV.inverted()

_MAT_CACHE: Dict[str, bpy.types.Material] = {}
_PRIMITIVE_RECORDS: List[Dict[str, Any]] = []


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _MAT_CACHE.clear()
    _PRIMITIVE_RECORDS.clear()


def get_material(
    name: str,
    rgba: Tuple[float, float, float, float],
    roughness: float = 0.45,
    metallic: float = 0.0,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    if name in _MAT_CACHE and _MAT_CACHE[name].name in bpy.data.materials:
        return _MAT_CACHE[name]

    mat = bpy.data.materials.new(name=name)
    if getattr(mat, "node_tree", None) is None:
        mat.use_nodes = True

    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

    bsdf.inputs["Base Color"].default_value = rgba
    if "Roughness" in bsdf.inputs:
        bsdf.inputs["Roughness"].default_value = roughness
    if "Metallic" in bsdf.inputs:
        bsdf.inputs["Metallic"].default_value = metallic
    if emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = rgba
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    mat["rbx_rgb"] = [int(round(rgba[0] * 255)), int(round(rgba[1] * 255)), int(round(rgba[2] * 255))]
    if emission_strength >= 0.6:
        mat["rbx_mat"] = "Neon"
    elif metallic >= 0.7:
        mat["rbx_mat"] = "Metal"
    elif roughness <= 0.16:
        mat["rbx_mat"] = "Glass"
    else:
        mat["rbx_mat"] = "SmoothPlastic"

    _MAT_CACHE[name] = mat
    return mat


def _record_roblox_part(
    name: str,
    rbx_shape: str,
    rbx_size: Tuple[float, float, float],
    loc: Tuple[float, float, float],
    rot_deg: Tuple[float, float, float],
    mat: bpy.types.Material,
    extra_local_rot_rbx: Matrix | None = None,
) -> None:
    rot_b = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
    mat_b = Matrix.Translation(Vector(loc)) @ rot_b
    mat_r = M_CONV @ mat_b @ M_CONV_INV
    if extra_local_rot_rbx is not None:
        mat_r = mat_r @ extra_local_rot_rbx

    t = mat_r.to_translation()
    cf = [
        round(t.x, 3),
        round(t.y, 3),
        round(t.z, 3),
        round(mat_r[0][0], 4),
        round(mat_r[0][1], 4),
        round(mat_r[0][2], 4),
        round(mat_r[1][0], 4),
        round(mat_r[1][1], 4),
        round(mat_r[1][2], 4),
        round(mat_r[2][0], 4),
        round(mat_r[2][1], 4),
        round(mat_r[2][2], 4),
    ]
    _PRIMITIVE_RECORDS.append({
        "Name": name,
        "Shape": rbx_shape,
        "Size": [round(max(0.08, s), 3) for s in rbx_size],
        "CF": cf,
        "Color": list(mat["rbx_rgb"]),
        "Mat": str(mat["rbx_mat"]),
    })


def _ensure_object_mode() -> None:
    if bpy.context.active_object and bpy.context.active_object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")


def _create_bmesh_object(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = False

    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def add_box(
    parts: List[bpy.types.Object],
    name: str,
    size: Tuple[float, float, float],
    loc: Tuple[float, float, float],
    mat: bpy.types.Material,
    rot_deg: Tuple[float, float, float] = (0.0, 0.0, 0.0),
    taper_top: Tuple[float, float] = (1.0, 1.0),
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
        if v.co.z > 0:
            v.co.x *= taper_top[0]
            v.co.y *= taper_top[1]
    obj = _create_bmesh_object(name, bm, mat)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    parts.append(obj)

    avg_tx = 0.5 * (1.0 + taper_top[0])
    avg_ty = 0.5 * (1.0 + taper_top[1])
    # Blender (sx, sy, sz) -> Roblox (sx, sz, sy)
    _record_roblox_part(name, "Block", (sx * avg_tx, sz, sy * avg_ty), loc, rot_deg, mat)
    return obj


def add_cylinder(
    parts: List[bpy.types.Object],
    name: str,
    radius1: float,
    radius2: float,
    depth: float,
    segments: int,
    loc: Tuple[float, float, float],
    mat: bpy.types.Material,
    rot_deg: Tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
    )
    obj = _create_bmesh_object(name, bm, mat)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    parts.append(obj)

    # In Blender cone/cylinder axis is Z -> Roblox Y. Roblox Cylinder Part has axis along X!
    # Rotating +90 deg around Z in Roblox local space aligns Part X-axis with local Y-axis!
    diam = max(radius1, radius2) * 2.0
    rot_z90 = Matrix.Rotation(math.radians(90.0), 4, "Z")
    _record_roblox_part(name, "Cylinder", (depth, diam, diam), loc, rot_deg, mat, extra_local_rot_rbx=rot_z90)
    return obj


def add_sphere(
    parts: List[bpy.types.Object],
    name: str,
    radius: float,
    loc: Tuple[float, float, float],
    mat: bpy.types.Material,
    scale: Tuple[float, float, float] = (1.0, 1.0, 1.0),
    rot_deg: Tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=radius)
    for v in bm.verts:
        v.co.x *= scale[0]
        v.co.y *= scale[1]
        v.co.z *= scale[2]
    obj = _create_bmesh_object(name, bm, mat)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    parts.append(obj)

    d = radius * 2.0
    shape = "Ball" if abs(scale[0] - 1.0) < 0.05 and abs(scale[1] - 1.0) < 0.05 and abs(scale[2] - 1.0) < 0.05 else "Block"
    _record_roblox_part(name, shape, (d * scale[0], d * scale[2], d * scale[1]), loc, rot_deg, mat)
    return obj


def add_ring(
    parts: List[bpy.types.Object],
    name: str,
    major_radius: float,
    minor_radius: float,
    major_segments: int,
    minor_segments: int,
    loc: Tuple[float, float, float],
    mat: bpy.types.Material,
    rot_deg: Tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> bpy.types.Object:
    bm = bmesh.new()
    rings: List[List[bmesh.types.BMVert]] = []
    for i in range(major_segments):
        theta = (2.0 * math.pi * i) / major_segments
        ct, st = math.cos(theta), math.sin(theta)
        loop: List[bmesh.types.BMVert] = []
        for j in range(minor_segments):
            phi = (2.0 * math.pi * j) / minor_segments
            r = major_radius + minor_radius * math.cos(phi)
            loop.append(bm.verts.new((r * ct, r * st, minor_radius * math.sin(phi))))
        rings.append(loop)

    for i in range(major_segments):
        ni = (i + 1) % major_segments
        for j in range(minor_segments):
            nj = (j + 1) % minor_segments
            bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))

    obj = _create_bmesh_object(name, bm, mat)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    parts.append(obj)

    seg_count = min(12, major_segments)
    chord = 2.0 * major_radius * math.sin(math.pi / seg_count) * 1.08
    thick = minor_radius * 2.0
    base_rot = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
    base_tr = Matrix.Translation(Vector(loc)) @ base_rot
    for k in range(seg_count):
        ang = (2.0 * math.pi * k) / seg_count
        local_m = Matrix.Translation(Vector((math.cos(ang) * major_radius, math.sin(ang) * major_radius, 0.0))) @ Matrix.Rotation(ang, 4, "Z")
        world_m = base_tr @ local_m
        pos = world_m.to_translation()
        eul = world_m.to_euler("XYZ")
        _record_roblox_part(
            f"{name}_Seg{k}",
            "Block",
            (thick, thick, chord),
            (pos.x, pos.y, pos.z),
            tuple(math.degrees(v) for v in eul),
            mat,
        )
    return obj


def finalize_and_join(asset_key: str, parts: List[bpy.types.Object]) -> Tuple[bpy.types.Object, int, List[float]]:
    _ensure_object_mode()
    bpy.ops.object.select_all(action="DESELECT")

    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]

    if len(parts) > 1:
        bpy.ops.object.join()

    joined = bpy.context.view_layer.objects.active
    joined.name = asset_key
    joined.data.name = f"{asset_key}_Mesh"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    mesh = joined.data
    mesh.calc_loop_triangles()
    tri_count = len(mesh.loop_triangles)

    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.y for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    dims = [round(max(xs) - min(xs), 3), round(max(ys) - min(ys), 3), round(max(zs) - min(zs), 3)]
    return joined, tri_count, dims


# =============================================================================
# NEW SURVIVE YOUR IDEAS GIANT 3D MODELS (+Y = Forward, +Z = Up in Blender)
# =============================================================================

# 1. GiantRobot (~34 studs tall Colossal Mecha Robot for "ROBO" / "ROBOT" / "MECHA")
def build_giant_robot() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    cobalt = get_material("MechaCobalt", (0.14, 0.36, 0.88, 1.0), roughness=0.28, metallic=0.78)
    white_armor = get_material("MechaWhite", (0.92, 0.95, 0.99, 1.0), roughness=0.25, metallic=0.55)
    crimson = get_material("MechaCrimson", (0.92, 0.14, 0.20, 1.0), roughness=0.3, metallic=0.65)
    dark_joint = get_material("MechaJoint", (0.15, 0.17, 0.22, 1.0), roughness=0.5, metallic=0.8)
    gold = get_material("MechaGold", (1.0, 0.80, 0.14, 1.0), roughness=0.22, metallic=0.9)
    cyan_glow = get_material("MechaCore", (0.0, 0.92, 1.0, 1.0), roughness=0.1, emission_strength=2.4)
    visor_glow = get_material("MechaVisor", (1.0, 0.22, 0.30, 1.0), roughness=0.1, emission_strength=2.4)

    # Feet, Legs, Knees & Thighs
    for sx in (-3.6, 3.6):
        add_box(parts, f"FootBase_{sx}", (3.8, 5.8, 1.8), (sx, 0.8, 0.9), crimson)
        add_box(parts, f"ToeGuard_{sx}", (3.2, 2.2, 1.4), (sx, 3.2, 0.7), white_armor, taper_top=(0.85, 0.6))
        add_cylinder(parts, f"AnkleJoint_{sx}", 1.2, 1.2, 1.6, 10, (sx, 0.0, 2.3), dark_joint)
        add_box(parts, f"ShinArmor_{sx}", (3.3, 3.6, 7.6), (sx, 0.0, 6.6), cobalt, taper_top=(1.08, 1.05))
        add_box(parts, f"KneeSpike_{sx}", (2.2, 1.6, 2.4), (sx, 2.1, 10.4), gold, taper_top=(0.6, 0.4))
        add_box(parts, f"Thigh_{sx}", (3.0, 3.2, 6.4), (sx, 0.0, 14.2), white_armor)

    # Pelvis & Waist Skirt Armor
    add_box(parts, "PelvisCore", (9.2, 4.4, 2.8), (0.0, 0.0, 18.0), dark_joint)
    add_box(parts, "WaistCenter", (3.2, 4.8, 3.2), (0.0, 0.3, 18.0), crimson)
    for sx in (-3.6, 3.6):
        add_box(parts, f"HipSkirt_{sx}", (2.6, 4.6, 3.0), (sx, 0.2, 17.8), white_armor, rot_deg=(0.0, sx * 8.0, 0.0))

    # Torso, Chest Vents & Glowing Reactor Core
    add_box(parts, "Abdomen", (6.8, 4.4, 3.2), (0.0, 0.0, 20.6), crimson)
    add_box(parts, "ChestArmor", (11.2, 6.2, 6.4), (0.0, 0.2, 24.8), cobalt, taper_top=(1.12, 1.05))
    add_box(parts, "CollarGuard", (7.4, 4.8, 1.4), (0.0, 0.2, 28.3), white_armor)
    for sx in (-3.1, 3.1):
        add_box(parts, f"ChestVent_{sx}", (2.4, 0.8, 1.8), (sx, 3.2, 25.4), gold)
    add_cylinder(parts, "ArcReactor", 1.55, 1.55, 1.1, 12, (0.0, 3.15, 24.8), cyan_glow, rot_deg=(90.0, 0.0, 0.0))

    # Jetpack Backpack & Twin Thrusters
    add_box(parts, "Jetpack", (7.2, 3.2, 5.8), (0.0, -3.8, 24.8), dark_joint)
    for sx in (-2.2, 2.2):
        add_cylinder(parts, f"ThrusterBell_{sx}", 1.35, 0.9, 2.4, 10, (sx, -4.4, 21.4), crimson, rot_deg=(-16.0, 0.0, 0.0))
        add_cylinder(parts, f"BeamSaberRack_{sx}", 0.45, 0.45, 5.2, 8, (sx * 1.2, -4.6, 29.0), white_armor, rot_deg=(-18.0, sx * 8.0, 0.0))

    # Shoulders + Left Mega Fist + Right Heavy Laser Cannon Arm
    for sx in (-7.6, 7.6):
        sign = 1.0 if sx > 0 else -1.0
        add_box(parts, f"ShoulderPauldron_{sx}", (4.4, 5.6, 4.2), (sx, 0.0, 26.8), white_armor, rot_deg=(0.0, sign * -12.0, 0.0))
        add_box(parts, f"ShoulderTrim_{sx}", (4.8, 4.2, 1.1), (sx * 1.04, 0.0, 28.6), crimson, rot_deg=(0.0, sign * -12.0, 0.0))
        add_box(parts, f"UpperArm_{sx}", (2.5, 2.5, 4.8), (sx, 0.0, 22.8), dark_joint)

    # Left Arm (-X): Armored Forearm + Shield + Fist
    add_box(parts, "LeftForearm", (2.9, 3.2, 5.4), (-7.8, 1.2, 18.6), cobalt, rot_deg=(-22.0, 0.0, 0.0))
    add_box(parts, "LeftShield", (1.2, 4.8, 9.2), (-9.6, 1.6, 19.2), crimson, rot_deg=(-15.0, 0.0, 0.0))
    add_box(parts, "LeftShieldCross", (1.35, 3.4, 6.8), (-9.7, 1.6, 19.2), white_armor, rot_deg=(-15.0, 0.0, 0.0))
    add_box(parts, "LeftFist", (2.8, 2.8, 2.4), (-7.8, 2.6, 15.6), dark_joint)

    # Right Arm (+X): Aimed Forward Plasma Cannon!
    add_box(parts, "RightForearm", (3.2, 5.6, 3.2), (7.8, 3.0, 20.8), cobalt, rot_deg=(0.0, 0.0, 0.0))
    add_cylinder(parts, "CannonBarrel", 1.35, 1.15, 7.4, 12, (7.8, 8.2, 20.8), dark_joint, rot_deg=(90.0, 0.0, 0.0))
    add_cylinder(parts, "CannonMuzzleGlow", 1.05, 1.05, 0.9, 12, (7.8, 11.8, 20.8), cyan_glow, rot_deg=(90.0, 0.0, 0.0))

    # Head, Visor & Iconic Golden V-Fin Antenna
    add_cylinder(parts, "Neck", 1.3, 1.3, 1.4, 10, (0.0, 0.0, 29.2), dark_joint)
    add_box(parts, "HeadHelm", (4.4, 4.6, 4.2), (0.0, 0.2, 31.6), white_armor, taper_top=(0.92, 0.92))
    add_box(parts, "VisorEyes", (3.6, 0.8, 1.1), (0.0, 2.25, 31.7), visor_glow)
    add_box(parts, "HeadCrest", (1.1, 4.8, 1.6), (0.0, 0.1, 34.0), crimson)
    for sx in (-1.0, 1.0):
        add_box(parts, f"VFin_{sx}", (3.8, 0.5, 0.9), (sx * 2.1, 2.2, 33.8), gold, rot_deg=(0.0, sx * -28.0, 0.0), taper_top=(0.4, 0.5))
    return parts


# 2. GiantTRex (~28 studs tall Kaiju / Dinosaur for "DINOSSAURO" / "T-REX" / "KAIJU")
def build_giant_trex() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    scales = get_material("DinoGreen", (0.18, 0.62, 0.28, 1.0), roughness=0.5)
    belly = get_material("DinoBelly", (0.82, 0.85, 0.52, 1.0), roughness=0.55)
    spine_glow = get_material("DinoSpine", (0.0, 0.92, 1.0, 1.0), roughness=0.2, emission_strength=1.8)
    tooth = get_material("DinoTeeth", (0.96, 0.96, 0.94, 1.0), roughness=0.3)
    eye = get_material("DinoEye", (1.0, 0.78, 0.1, 1.0), roughness=0.15, emission_strength=1.8)

    for sx in (-3.2, 3.2):
        add_box(parts, f"Foot_{sx}", (3.2, 5.2, 1.6), (sx, 1.0, 0.8), scales)
        add_box(parts, f"Leg_{sx}", (3.0, 3.6, 7.2), (sx, -0.2, 5.0), scales, rot_deg=(10.0, 0.0, 0.0))
        add_box(parts, f"Thigh_{sx}", (3.8, 5.2, 6.8), (sx, -0.4, 10.8), scales)

    # Body & Belly
    add_box(parts, "Torso", (7.8, 11.2, 9.6), (0.0, 1.4, 15.2), scales, rot_deg=(-26.0, 0.0, 0.0), taper_top=(0.82, 0.85))
    add_box(parts, "Belly", (5.8, 9.2, 8.6), (0.0, 2.6, 14.6), belly, rot_deg=(-26.0, 0.0, 0.0))

    # Sweeping Tail + Dorsal Spines
    add_box(parts, "Tail1", (5.4, 8.4, 5.4), (0.0, -6.2, 11.8), scales, rot_deg=(12.0, 0.0, 0.0), taper_top=(0.75, 0.75))
    add_box(parts, "Tail2", (3.4, 8.6, 3.4), (0.0, -13.2, 9.8), scales, rot_deg=(8.0, 0.0, 0.0), taper_top=(0.45, 0.45))
    for i in range(5):
        add_box(parts, f"DorsalPlate_{i}", (1.1, 2.2, 2.8), (0.0, 2.4 - i * 3.0, 20.6 - i * 1.8), spine_glow, rot_deg=(-20.0, 0.0, 0.0), taper_top=(0.25, 0.4))

    # Tiny T-Rex Arms
    for sx in (-4.1, 4.1):
        add_box(parts, f"TinyArm_{sx}", (1.3, 3.4, 1.3), (sx, 6.2, 16.8), scales, rot_deg=(24.0, 0.0, 0.0))

    # Neck, Snout, Open Jaw & Teeth
    add_box(parts, "Neck", (5.6, 5.6, 5.4), (0.0, 5.2, 20.8), scales, rot_deg=(-18.0, 0.0, 0.0))
    add_box(parts, "UpperSkull", (6.2, 8.8, 4.2), (0.0, 8.8, 24.2), scales)
    add_box(parts, "LowerJaw", (5.2, 7.6, 2.0), (0.0, 8.4, 20.8), scales, rot_deg=(18.0, 0.0, 0.0))
    for sx in (-2.2, 2.2):
        add_box(parts, f"Eye_{sx}", (0.8, 1.2, 1.0), (sx * 1.42, 6.8, 25.0), eye)
        for t in range(3):
            add_box(parts, f"Tooth_{sx}_{t}", (0.55, 0.55, 1.2), (sx, 6.8 + t * 2.1, 22.0), tooth, taper_top=(0.2, 0.2))
    return parts


# 3. AlienUFO (~26-stud Flying Saucer for "OVNI" / "UFO" / "ALIEN")
def build_alien_ufo() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    silver = get_material("UFOSilver", (0.78, 0.83, 0.90, 1.0), roughness=0.22, metallic=0.88)
    dark_rim = get_material("UFORim", (0.20, 0.24, 0.32, 1.0), roughness=0.35, metallic=0.8)
    dome_glass = get_material("UFODome", (0.25, 0.92, 1.0, 1.0), roughness=0.10)
    neon_green = get_material("UFOAlien", (0.22, 1.0, 0.42, 1.0), roughness=0.15, emission_strength=2.2)

    add_cylinder(parts, "LowerHull", 6.5, 13.0, 2.2, 16, (0.0, 0.0, -1.1), dark_rim)
    add_cylinder(parts, "MainDisc", 13.5, 7.2, 2.6, 16, (0.0, 0.0, 1.2), silver)
    add_sphere(parts, "CockpitDome", 5.6, (0.0, 0.0, 2.4), dome_glass, scale=(1.0, 1.0, 0.72))
    add_sphere(parts, "AlienHead", 1.8, (0.0, 0.8, 3.8), neon_green, scale=(0.9, 0.8, 1.15))
    add_cylinder(parts, "TractorCore", 3.6, 4.2, 0.9, 12, (0.0, 0.0, -2.3), neon_green)

    for i in range(8):
        ang = math.radians(i * 45)
        add_sphere(parts, f"RimLight_{i}", 0.95, (math.cos(ang) * 11.8, math.sin(ang) * 11.8, 0.4), neon_green)
    return parts


# 4. BattleTank (~18-stud Heavy Military Tank for "TANQUE" / "TANK")
def build_battle_tank() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    olive = get_material("TankOlive", (0.26, 0.38, 0.22, 1.0), roughness=0.55, metallic=0.35)
    armor = get_material("TankArmor", (0.34, 0.46, 0.28, 1.0), roughness=0.48, metallic=0.4)
    tread = get_material("TankTread", (0.10, 0.11, 0.13, 1.0), roughness=0.82)
    barrel_mat = get_material("TankSteel", (0.22, 0.25, 0.28, 1.0), roughness=0.35, metallic=0.8)
    muzzle = get_material("TankGlow", (1.0, 0.55, 0.1, 1.0), roughness=0.2, emission_strength=1.5)

    for sx in (-4.8, 4.8):
        add_box(parts, f"TrackBlock_{sx}", (2.4, 16.4, 3.2), (sx, 0.0, 1.6), tread)
        add_box(parts, f"Fender_{sx}", (2.6, 16.8, 0.7), (sx, 0.0, 3.35), armor)

    add_box(parts, "MainHull", (7.6, 15.6, 3.2), (0.0, 0.0, 2.8), olive, taper_top=(0.92, 0.88))
    add_box(parts, "TurretBody", (6.2, 7.6, 2.8), (0.0, -0.6, 5.6), armor, taper_top=(0.86, 0.86))
    add_cylinder(parts, "CommanderHatch", 1.3, 1.3, 0.8, 10, (-1.2, -1.4, 7.2), barrel_mat)
    add_cylinder(parts, "MainCannon", 0.72, 0.62, 11.5, 12, (0.0, 8.2, 5.7), barrel_mat, rot_deg=(90.0, 0.0, 0.0))
    add_cylinder(parts, "MuzzleBrake", 0.95, 0.95, 1.4, 10, (0.0, 14.0, 5.7), muzzle, rot_deg=(90.0, 0.0, 0.0))
    return parts


# 5. GiantZombie (~18-stud Classic Roblox Mutant Zombie for "ZUMBI" / "ZOMBIE")
def build_giant_zombie() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    skin = get_material("ZombieGreen", (0.36, 0.68, 0.32, 1.0), roughness=0.55)
    shirt = get_material("ZombieBrown", (0.38, 0.26, 0.18, 1.0), roughness=0.7)
    pants = get_material("ZombiePants", (0.18, 0.26, 0.52, 1.0), roughness=0.65)
    eyes = get_material("ZombieEyes", (1.0, 0.18, 0.18, 1.0), roughness=0.15, emission_strength=2.0)

    for sx in (-1.9, 1.9):
        add_box(parts, f"Leg_{sx}", (3.4, 3.4, 6.8), (sx, 0.0, 3.4), pants)
    add_box(parts, "Torso", (7.0, 3.6, 7.0), (0.0, 0.0, 10.3), shirt)
    for sx in (-5.2, 5.2):
        add_box(parts, f"OutstretchedArm_{sx}", (3.2, 7.0, 3.2), (sx, 2.8, 12.0), skin)
    add_box(parts, "Head", (4.6, 4.6, 4.6), (0.0, 0.2, 16.2), skin)
    for sx in (-1.0, 1.0):
        add_box(parts, f"Eye_{sx}", (0.9, 0.4, 0.7), (sx, 2.4, 16.6), eyes)
    return parts


# 6. GiantShark (~24-stud Megalodon Shark for "TUBARAO" / "SHARK")
def build_giant_shark() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    blue_gray = get_material("SharkTop", (0.22, 0.38, 0.56, 1.0), roughness=0.35)
    white = get_material("SharkBelly", (0.94, 0.96, 0.98, 1.0), roughness=0.4)
    red_mouth = get_material("SharkMouth", (0.78, 0.14, 0.20, 1.0), roughness=0.5)
    eye = get_material("SharkEye", (0.06, 0.06, 0.08, 1.0), roughness=0.2)

    add_box(parts, "BodyMain", (6.2, 14.5, 5.8), (0.0, 0.0, 4.2), blue_gray, taper_top=(0.85, 0.9))
    add_box(parts, "Belly", (5.4, 13.5, 2.2), (0.0, 0.4, 2.1), white)
    add_box(parts, "Snout", (5.2, 5.6, 3.4), (0.0, 9.2, 4.8), blue_gray, taper_top=(0.65, 0.55))
    add_box(parts, "OpenJaw", (4.4, 4.8, 1.6), (0.0, 8.4, 2.2), red_mouth, rot_deg=(16.0, 0.0, 0.0))
    add_box(parts, "TailSection", (3.6, 7.2, 3.6), (0.0, -9.8, 4.2), blue_gray, taper_top=(0.5, 0.5))
    add_box(parts, "TailFin", (0.8, 3.4, 7.4), (0.0, -14.2, 4.8), blue_gray, rot_deg=(-18.0, 0.0, 0.0), taper_top=(0.4, 0.6))
    add_box(parts, "DorsalFin", (0.9, 4.2, 5.2), (0.0, -0.5, 8.8), blue_gray, rot_deg=(20.0, 0.0, 0.0), taper_top=(0.3, 0.35))
    for sx in (-4.4, 4.4):
        add_box(parts, f"PectoralFin_{sx}", (4.6, 3.2, 0.8), (sx, 2.0, 2.6), blue_gray, rot_deg=(0.0, sx * 16.0, -sx * 15.0))
        add_sphere(parts, f"Eye_{sx}", 0.55, (sx * 0.56, 8.2, 5.4), eye)
    return parts


# =============================================================================
# ORIGINAL 8 ANIME ASSETS (Preserved & Exported to Both FBX + Luau Blueprints)
# =============================================================================

def build_torii_gate_shrine() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    crimson = get_material("ToriiCrimson", (0.84, 0.14, 0.16, 1.0), roughness=0.4)
    obsidian = get_material("ToriiObsidian", (0.14, 0.15, 0.19, 1.0), roughness=0.55)
    gold = get_material("ToriiGold", (1.0, 0.80, 0.16, 1.0), roughness=0.25, metallic=0.8)

    for sx in (-5.5, 5.5):
        add_cylinder(parts, f"Pedestal_{sx}", 1.35, 1.15, 2.2, 12, (sx, 0.0, 1.1), obsidian)
        add_cylinder(parts, f"Pillar_{sx}", 0.92, 0.84, 15.0, 12, (sx, 0.0, 9.2), crimson)
    add_box(parts, "NukiBeam", (15.4, 0.85, 1.15), (0.0, 0.0, 13.4), crimson)
    add_box(parts, "KasagiCenter", (15.2, 1.5, 1.25), (0.0, 0.0, 16.5), crimson)
    add_box(parts, "CapCenter", (15.5, 1.75, 0.65), (0.0, 0.0, 17.35), obsidian)
    for sign in (-1.0, 1.0):
        add_box(parts, f"Wing_{sign}", (3.4, 1.45, 1.15), (sign * 8.9, 0.0, 17.05), crimson, rot_deg=(0.0, -sign * 14.0, 0.0))
        add_box(parts, f"CapWing_{sign}", (3.6, 1.7, 0.6), (sign * 9.0, 0.0, 17.85), obsidian, rot_deg=(0.0, -sign * 14.0, 0.0))
    add_box(parts, "PlaqueFrame", (2.1, 0.95, 2.6), (0.0, 0.0, 14.9), obsidian)
    add_box(parts, "PlaqueGoldTrim", (1.6, 1.05, 2.1), (0.0, 0.0, 14.9), gold)
    return parts


def build_pagoda_roof_tier() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    slate = get_material("PagodaSlate", (0.22, 0.26, 0.36, 1.0), roughness=0.45)
    crimson = get_material("PagodaCrimson", (0.82, 0.18, 0.20, 1.0), roughness=0.42)
    gold = get_material("PagodaGold", (1.0, 0.82, 0.18, 1.0), roughness=0.25, metallic=0.85)
    trim = get_material("PagodaPaper", (0.96, 0.93, 0.86, 1.0), roughness=0.6)

    add_box(parts, "WallCore", (12.0, 12.0, 5.2), (0.0, 0.0, 2.6), crimson)
    add_box(parts, "WindowTrim", (12.25, 12.25, 2.4), (0.0, 0.0, 2.7), trim)
    add_box(parts, "LowerEave", (18.4, 18.4, 1.1), (0.0, 0.0, 5.6), slate, taper_top=(0.82, 0.82))
    add_box(parts, "MidSlope", (15.2, 15.2, 1.6), (0.0, 0.0, 6.8), slate, taper_top=(0.62, 0.62))
    add_box(parts, "UpperCap", (9.6, 9.6, 1.2), (0.0, 0.0, 8.1), slate, taper_top=(0.42, 0.42))
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(parts, f"CornerTip_{sx}_{sy}", (2.4, 2.4, 0.7), (sx * 9.0, sy * 9.0, 6.1), gold, rot_deg=(-sy * 18.0, sx * 18.0, 0.0))
    add_cylinder(parts, "SpireBase", 1.1, 0.25, 3.2, 8, (0.0, 0.0, 10.2), gold)
    return parts


def build_truck_kun() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    white = get_material("TruckWhite", (0.95, 0.96, 0.98, 1.0), roughness=0.32)
    stripe = get_material("TruckCyan", (0.0, 0.78, 1.0, 1.0), roughness=0.25)
    glass = get_material("TruckWindshield", (0.22, 0.52, 0.78, 1.0), roughness=0.12)
    dark = get_material("TruckChassis", (0.16, 0.18, 0.22, 1.0), roughness=0.65)
    rubber = get_material("TruckTire", (0.10, 0.10, 0.12, 1.0), roughness=0.85)
    headlight = get_material("TruckLight", (1.0, 0.92, 0.45, 1.0), roughness=0.1, emission_strength=2.0)

    # +Y is Forward -> maps to -Z (LookVector) in Roblox!
    add_box(parts, "CargoBox", (6.8, 9.6, 5.8), (0.0, -1.8, 4.4), white)
    add_box(parts, "CargoStripe", (7.0, 9.4, 0.75), (0.0, -1.8, 3.3), stripe)
    add_box(parts, "CabBody", (6.5, 4.2, 5.2), (0.0, 5.2, 4.1), white)
    add_box(parts, "Windshield", (5.9, 0.35, 2.0), (0.0, 7.2, 5.0), glass, rot_deg=(-8.0, 0.0, 0.0))
    add_box(parts, "FrontGrille", (4.2, 0.35, 1.15), (0.0, 7.28, 3.1), dark)
    add_box(parts, "FrontBumper", (6.9, 0.75, 0.9), (0.0, 7.35, 1.9), dark)
    add_box(parts, "UnderChassis", (5.4, 13.4, 0.9), (0.0, 0.3, 1.3), dark)
    for sx in (-2.55, 2.55):
        add_box(parts, f"Headlight_{sx}", (1.1, 0.3, 0.65), (sx, 7.32, 2.85), headlight)
    for sx in (-3.1, 3.1):
        for sy in (-3.6, 4.8):
            add_cylinder(parts, f"Wheel_{sx}_{sy}", 1.35, 1.35, 0.95, 12, (sx, sy, 1.35), rubber, rot_deg=(0.0, 90.0, 0.0))
            add_cylinder(parts, f"Rim_{sx}_{sy}", 0.7, 0.7, 1.02, 10, (sx, sy, 1.35), white, rot_deg=(0.0, 90.0, 0.0))
    return parts


def build_anime_katana() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    steel = get_material("KatanaSteel", (0.86, 0.90, 0.96, 1.0), roughness=0.18, metallic=0.92)
    edge_glow = get_material("KatanaEdge", (0.2, 0.92, 1.0, 1.0), roughness=0.2, emission_strength=0.8)
    gold = get_material("KatanaGold", (0.98, 0.78, 0.16, 1.0), roughness=0.25, metallic=0.88)
    wrap = get_material("KatanaWrap", (0.14, 0.12, 0.18, 1.0), roughness=0.75)

    add_box(parts, "Pommel", (0.24, 0.34, 0.22), (0.0, 0.0, -1.55), gold)
    add_box(parts, "Tsuka", (0.20, 0.28, 1.45), (0.0, 0.0, -0.75), wrap)
    add_cylinder(parts, "Tsuba", 0.56, 0.56, 0.12, 12, (0.0, 0.0, 0.02), gold)
    add_box(parts, "Habaki", (0.14, 0.34, 0.35), (0.0, 0.0, 0.24), gold)
    for i in range(6):
        z = 0.75 + i * 0.85
        curve_y = (i * i) * 0.022
        tilt = i * 1.4
        taper = 1.0 - (i * 0.09)
        add_box(parts, f"BladeSeg_{i}", (0.08 * taper, 0.26 * taper, 0.9), (0.0, curve_y, z), steel if i % 2 == 0 else edge_glow, rot_deg=(tilt, 0.0, 0.0))
    add_box(parts, "Kissaki", (0.06, 0.22, 0.7), (0.0, 0.88, 5.75), steel, rot_deg=(9.0, 0.0, 0.0), taper_top=(0.2, 0.1))
    return parts


def build_demon_greatsword() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    black_steel = get_material("DemonSteel", (0.15, 0.14, 0.20, 1.0), roughness=0.35, metallic=0.82)
    crimson_rune = get_material("DemonCrimson", (0.95, 0.12, 0.24, 1.0), roughness=0.22, emission_strength=1.4)
    wrap = get_material("DemonGrip", (0.24, 0.10, 0.12, 1.0), roughness=0.72)

    add_box(parts, "Grip", (0.28, 0.34, 1.8), (0.0, 0.0, -0.95), wrap)
    add_cylinder(parts, "Pommel", 0.38, 0.22, 0.45, 6, (0.0, 0.0, -2.0), black_steel)
    add_box(parts, "GuardCore", (0.48, 2.2, 0.42), (0.0, 0.0, 0.05), black_steel)
    for sy in (-1.15, 1.15):
        add_box(parts, f"GuardHorn_{sy}", (0.32, 0.85, 0.55), (0.0, sy, 0.35), crimson_rune, rot_deg=(28.0 * (1 if sy > 0 else -1), 0.0, 0.0), taper_top=(0.3, 0.3))
    add_box(parts, "MainBlade", (0.20, 1.15, 5.4), (0.0, 0.0, 2.9), black_steel, taper_top=(0.75, 0.72))
    add_box(parts, "CrimsonFuller", (0.24, 0.24, 4.6), (0.0, 0.0, 2.7), crimson_rune)
    add_box(parts, "BladeTip", (0.18, 0.85, 1.3), (0.0, 0.0, 6.2), black_steel, taper_top=(0.08, 0.08))
    return parts


def build_floating_obelisk() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    marble = get_material("ObeliskMarble", (0.86, 0.88, 0.94, 1.0), roughness=0.42)
    crystal = get_material("ObeliskMana", (0.0, 0.82, 1.0, 1.0), roughness=0.15, emission_strength=1.5)
    gold = get_material("ObeliskGold", (0.98, 0.80, 0.2, 1.0), roughness=0.25, metallic=0.85)

    add_box(parts, "BaseSpire", (2.6, 2.6, 3.2), (0.0, 0.0, -3.4), marble, taper_top=(1.15, 1.15))
    add_box(parts, "MidMonolith", (3.2, 3.2, 6.4), (0.0, 0.0, 2.0), marble, taper_top=(0.75, 0.75))
    add_box(parts, "ManaRing", (3.45, 3.45, 0.55), (0.0, 0.0, 0.15), crystal)
    add_box(parts, "ApexPyramid", (2.3, 2.3, 2.5), (0.0, 0.0, 6.8), gold, taper_top=(0.05, 0.05))
    for i in range(4):
        ang = math.radians(i * 90 + 45)
        add_box(parts, f"Shard_{i}", (0.65, 0.65, 2.2), (math.cos(ang) * 3.1, math.sin(ang) * 3.1, 2.4), crystal, rot_deg=(0.0, 12.0, math.degrees(ang)))
    return parts


def build_cursed_wheel() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    gold = get_material("DharmaGold", (1.0, 0.80, 0.14, 1.0), roughness=0.22, metallic=0.92)
    core = get_material("DharmaCore", (0.20, 0.18, 0.26, 1.0), roughness=0.45, metallic=0.5)

    add_ring(parts, "OuterRing", 4.2, 0.42, 24, 8, (0.0, 0.0, 0.0), gold)
    add_cylinder(parts, "CenterHub", 1.1, 1.1, 0.9, 12, (0.0, 0.0, 0.0), core)
    for i in range(8):
        ang = math.radians(i * 45)
        cx = math.cos(ang) * 3.1
        cy = math.sin(ang) * 3.1
        add_cylinder(parts, f"Spoke_{i}", 0.24, 0.24, 5.8, 8, (cx * 0.5, cy * 0.5, 0.0), gold, rot_deg=(90.0, 0.0, math.degrees(ang) - 90.0))
        bx = math.cos(ang) * 5.2
        by = math.sin(ang) * 5.2
        add_cylinder(parts, f"HandleTip_{i}", 0.52, 0.34, 1.2, 8, (bx, by, 0.0), gold, rot_deg=(90.0, 0.0, math.degrees(ang) - 90.0))
    return parts


def build_colossal_crown_mask() -> List[bpy.types.Object]:
    parts: List[bpy.types.Object] = []
    armor = get_material("MaskArmor", (0.18, 0.18, 0.26, 1.0), roughness=0.35, metallic=0.65)
    crimson = get_material("MaskEyeGlow", (1.0, 0.16, 0.24, 1.0), roughness=0.15, emission_strength=2.0)
    gold = get_material("MaskGold", (1.0, 0.80, 0.16, 1.0), roughness=0.25, metallic=0.9)

    add_box(parts, "FacePlate", (4.4, 3.2, 4.0), (0.0, 0.0, 0.0), armor, taper_top=(1.12, 1.05))
    add_box(parts, "JawVisor", (3.6, 2.8, 1.4), (0.0, 0.35, -1.8), armor, taper_top=(1.08, 1.0))
    add_box(parts, "CrownBand", (4.9, 3.6, 0.85), (0.0, 0.0, 2.1), gold)
    for sx in (-1.0, 1.0):
        add_box(parts, f"EyeSlit_{sx}", (1.15, 0.35, 0.45), (sx * 1.1, 1.62, 0.35), crimson, rot_deg=(0.0, -sx * 14.0, 0.0))
        add_box(parts, f"Fang_{sx}", (0.35, 0.35, 1.15), (sx * 1.15, 1.55, -1.2), gold, taper_top=(0.1, 0.1))
        add_box(parts, f"HornLow_{sx}", (0.85, 0.85, 2.8), (sx * 2.5, 0.2, 2.9), gold, rot_deg=(12.0, sx * 32.0, 0.0), taper_top=(0.55, 0.55))
        add_box(parts, f"HornTip_{sx}", (0.52, 0.52, 2.4), (sx * 3.4, 0.6, 5.1), crimson, rot_deg=(18.0, sx * 18.0, 0.0), taper_top=(0.12, 0.12))
    add_box(parts, "CenterCrest", (0.7, 0.5, 2.6), (0.0, 1.6, 3.2), gold, taper_top=(0.15, 0.25))
    return parts


ASSET_SPECS: List[Tuple[str, str, Callable[[], List[bpy.types.Object]]]] = [
    ("GiantRobot", "giant_robot.fbx", build_giant_robot),
    ("GiantTRex", "giant_trex.fbx", build_giant_trex),
    ("AlienUFO", "alien_ufo.fbx", build_alien_ufo),
    ("BattleTank", "battle_tank.fbx", build_battle_tank),
    ("GiantZombie", "giant_zombie.fbx", build_giant_zombie),
    ("GiantShark", "giant_shark.fbx", build_giant_shark),
    ("ToriiGateShrine", "torii_gate_shrine.fbx", build_torii_gate_shrine),
    ("PagodaRoofTier", "pagoda_roof_tier.fbx", build_pagoda_roof_tier),
    ("TruckKun", "truck_kun.fbx", build_truck_kun),
    ("AnimeKatana", "anime_katana.fbx", build_anime_katana),
    ("DemonGreatsword", "demon_greatsword.fbx", build_demon_greatsword),
    ("FloatingObelisk", "floating_obelisk.fbx", build_floating_obelisk),
    ("CursedWheel", "cursed_wheel.fbx", build_cursed_wheel),
    ("ColossalCrownMask", "colossal_crown_mask.fbx", build_colossal_crown_mask),
]


def write_luau_blueprints(blueprints: Dict[str, List[Dict[str, Any]]]) -> None:
    lines: List[str] = [
        "--!strict",
        "-- BlenderModelBlueprints.luau",
        "-- Auto-exported from Blender 5.3.0 via tools/blender/generate_anime_assets.py",
        "",
        "export type PartSpec = {",
        "\tName: string,",
        "\tShape: string,",
        "\tSize: { number },",
        "\tCF: { number },",
        "\tColor: { number },",
        "\tMat: string,",
        "}",
        "",
        "local BlenderModelBlueprints: { [string]: { PartSpec } } = {",
    ]
    for key, part_list in blueprints.items():
        lines.append(f"\t{key} = {{")
        for p in part_list:
            sz = ", ".join(str(x) for x in p["Size"])
            cf = ", ".join(str(x) for x in p["CF"])
            col = ", ".join(str(x) for x in p["Color"])
            lines.append(
                f'\t\t{{ Name = "{p["Name"]}", Shape = "{p["Shape"]}", Size = {{ {sz} }}, CF = {{ {cf} }}, Color = {{ {col} }}, Mat = "{p["Mat"]}" }},'
            )
        lines.append("\t},")
    lines.append("}")
    lines.append("")
    lines.append("return BlenderModelBlueprints")
    lines.append("")

    os.makedirs(os.path.dirname(LUAU_BLUEPRINTS_PATH), exist_ok=True)
    with open(LUAU_BLUEPRINTS_PATH, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def main() -> int:
    os.makedirs(EXPORT_DIR, exist_ok=True)
    manifest: Dict[str, Any] = {
        "max_triangles": MAX_TRIANGLES,
        "export_dir": "assets/blender_exports",
        "assets": [],
    }
    all_blueprints: Dict[str, List[Dict[str, Any]]] = {}

    for asset_key, filename, builder_fn in ASSET_SPECS:
        reset_scene()
        parts = builder_fn()
        all_blueprints[asset_key] = list(_PRIMITIVE_RECORDS)
        joined, tri_count, dims = finalize_and_join(asset_key, parts)

        if tri_count <= 0 or tri_count >= MAX_TRIANGLES:
            raise RuntimeError(
                f"Asset '{asset_key}' triangle budget violation: {tri_count} (must be 1..{MAX_TRIANGLES - 1})"
            )

        bpy.ops.object.select_all(action="DESELECT")
        joined.select_set(True)
        bpy.context.view_layer.objects.active = joined

        fbx_path = os.path.join(EXPORT_DIR, filename)
        bpy.ops.export_scene.fbx(
            filepath=fbx_path,
            use_selection=True,
            global_scale=1.0,
            apply_scale_options="FBX_SCALE_ALL",
            object_types={"MESH"},
            use_mesh_modifiers=True,
            mesh_smooth_type="OFF",
            axis_forward="-Z",
            axis_up="Y",
            path_mode="AUTO",
        )

        size_bytes = os.path.getsize(fbx_path)
        if size_bytes <= 0:
            raise RuntimeError(f"Exported FBX is empty: {fbx_path}")

        print(
            f"[BLENDER][OK] {asset_key} -> {filename} | tris={tri_count} | parts={len(all_blueprints[asset_key])} | dims={dims}"
        )
        manifest["assets"].append({
            "key": asset_key,
            "filename": filename,
            "triangles": tri_count,
            "blueprint_parts": len(all_blueprints[asset_key]),
            "dimensions_studs": dims,
            "bytes": size_bytes,
            "status": "OK",
        })

    write_luau_blueprints(all_blueprints)
    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    print(f"[BLENDER] Exported {len(ASSET_SPECS)} FBX models + Luau blueprints: {LUAU_BLUEPRINTS_PATH}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:
        print(f"[BLENDER][ERROR] {exc}", file=sys.stderr)
        sys.exit(1)
