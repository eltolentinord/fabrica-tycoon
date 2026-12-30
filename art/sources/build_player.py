import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix


def clear_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)


def hex_to_linear(hex_str: str):
    hex_str = hex_str.lstrip('#')
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0

    def srgb_to_lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), 1.0)


def make_mat(name: str, hex_color: str, roughness: float = 0.72):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = hex_to_linear(hex_color)
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def set_flat(obj):
    if obj.type != 'MESH':
        return
    for poly in obj.data.polygons:
        poly.use_smooth = False


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_box(name, size, loc, mat, rot=(0.0, 0.0, 0.0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = obj.modifiers.new(name="Bevel", type='BEVEL')
        mod.width = bevel
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier="Bevel")
    assign_mat(obj, mat)
    set_flat(obj)
    return obj


def add_cyl(name, r, h, loc, mat, segs=10, rot=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    set_flat(obj)
    return obj


def add_sphere(name, r, loc, mat, segs=12, rings=8, scale=(1.0, 1.0, 1.0), rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    set_flat(obj)
    return obj


def build_character():
    clear_scene()

    # Paleta de colores fiel a la referencia
    mat_skin = make_mat("Skin", "#F2C2A2", 0.75)
    mat_cheek = make_mat("Cheek", "#EA9282", 0.8)
    mat_hair = make_mat("Hair", "#4A3022", 0.78)
    mat_eye_white = make_mat("EyeWhite", "#FAFAFA", 0.35)
    mat_eye_dark = make_mat("EyeDark", "#241610", 0.2)
    mat_beanie = make_mat("BeanieBlue", "#2E8CD9", 0.78)
    mat_beanie_cuff = make_mat("BeanieCuff", "#2378C2", 0.8)
    mat_orange = make_mat("JacketOrange", "#EC7424", 0.72)
    mat_orange_dark = make_mat("JacketOrangeDark", "#D26018", 0.75)
    mat_grey = make_mat("JacketGrey", "#7B828A", 0.75)
    mat_neck = make_mat("InnerGrey", "#4C5258", 0.8)
    mat_pants = make_mat("PantsGrey", "#464B52", 0.82)
    mat_patch = make_mat("PatchKhaki", "#6C6456", 0.82)
    mat_glove = make_mat("GloveTaupe", "#6A6052", 0.78)
    mat_boot = make_mat("BootBrown", "#805434", 0.72)
    mat_sole = make_mat("BootSole", "#242428", 0.85)
    mat_pack = make_mat("BackpackTan", "#8F846C", 0.78)
    mat_pack_dark = make_mat("BackpackStrap", "#5B5042", 0.8)

    parts = []

    # 1. BOTAS Y PIERNAS (z: 0.00 -> 0.58)
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        x_leg = sx * 0.135
        # Suela oscura
        parts.append(add_box(f"Sole_{side}", (0.14, 0.21, 0.045), (x_leg, -0.025, 0.0225), mat_sole, bevel=0.008))
        # Bota marrón
        parts.append(add_box(f"BootBase_{side}", (0.125, 0.19, 0.09), (x_leg, -0.02, 0.085), mat_boot, bevel=0.014))
        parts.append(add_cyl(f"BootShaft_{side}", 0.064, 0.12, (x_leg, 0.005, 0.175), mat_boot, segs=8))
        # Pantalón cargo
        parts.append(add_cyl(f"Leg_{side}", 0.082, 0.34, (x_leg, 0.0, 0.39), mat_pants, segs=8))
        # Parche en rodilla + bolsillo lateral
        parts.append(add_box(f"KneePatch_{side}", (0.075, 0.025, 0.085), (x_leg, -0.075, 0.37), mat_patch, bevel=0.006))
        parts.append(add_box(f"CargoPocket_{side}", (0.03, 0.09, 0.10), (x_leg + sx * 0.078, 0.0, 0.42), mat_pants, bevel=0.006))

    # Pelvis / cadera
    parts.append(add_box("Pelvis", (0.36, 0.22, 0.14), (0.0, 0.0, 0.54), mat_pants, bevel=0.02))

    # 2. TORSO / CHAQUETA NARANJA Y GRIS (z: 0.58 -> 1.00)
    parts.append(add_cyl("TorsoOrange", 0.22, 0.32, (0.0, 0.0, 0.73), mat_orange, segs=10, scale=(1.08, 0.78, 1.0)))
    # Dobladillo inferior chaqueta
    parts.append(add_cyl("JacketHem", 0.225, 0.06, (0.0, 0.0, 0.59), mat_orange_dark, segs=10, scale=(1.08, 0.78, 1.0)))
    # Canesú superior gris (hombros/pecho)
    parts.append(add_cyl("TorsoGrey", 0.215, 0.15, (0.0, 0.0, 0.90), mat_grey, segs=10, scale=(1.08, 0.76, 1.0)))
    # Solapa central + bolsillos frontales
    parts.append(add_box("ZipperPlacket", (0.04, 0.025, 0.35), (0.0, -0.17, 0.77), mat_orange_dark, bevel=0.005))
    parts.append(add_box("ChestPocket_R", (0.075, 0.025, 0.085), (-0.11, -0.168, 0.82), mat_orange_dark, bevel=0.006))
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        parts.append(add_box(f"FrontPocket_{side}", (0.095, 0.03, 0.095), (sx * 0.125, -0.16, 0.67), mat_grey, rot=(0.0, sx * 0.18, 0.0), bevel=0.006))

    # Cuello gris interior + cuello alto naranja
    parts.append(add_cyl("InnerNeck", 0.085, 0.09, (0.0, 0.0, 1.00), mat_neck, segs=10))
    parts.append(add_cyl("Collar", 0.145, 0.09, (0.0, 0.01, 0.985), mat_orange, segs=10, scale=(1.05, 0.95, 1.0)))

    # 3. BRAZOS Y GUANTES (pose A natural hacia abajo)
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        ang = sx * math.radians(-38.0)
        # Hombro / manga superior
        parts.append(add_cyl(f"UpperArm_{side}", 0.072, 0.20, (sx * 0.27, 0.0, 0.87), mat_orange, segs=8, rot=(0.0, ang, 0.0)))
        # Antebrazo
        parts.append(add_cyl(f"ForeArm_{side}", 0.068, 0.18, (sx * 0.38, -0.01, 0.74), mat_orange, segs=8, rot=(0.0, ang, 0.0)))
        # Parche codo
        parts.append(add_box(f"ElbowPatch_{side}", (0.06, 0.04, 0.07), (sx * 0.33, 0.048, 0.80), mat_patch, rot=(0.0, ang, 0.0), bevel=0.005))
        # Puño y mano/guante
        parts.append(add_cyl(f"GloveCuff_{side}", 0.072, 0.06, (sx * 0.445, -0.015, 0.66), mat_glove, segs=8, rot=(0.0, ang, 0.0)))
        parts.append(add_box(f"Hand_{side}", (0.085, 0.095, 0.11), (sx * 0.495, -0.02, 0.59), mat_glove, rot=(0.0, ang, 0.0), bevel=0.014))
        parts.append(add_box(f"Thumb_{side}", (0.035, 0.04, 0.065), (sx * 0.46, -0.065, 0.60), mat_glove, rot=(0.2, ang, 0.0), bevel=0.008))

    # 4. MOCHILA EN LA ESPALDA (+Y) Y CORREAS AL FRENTE
    parts.append(add_box("BackpackMain", (0.28, 0.14, 0.32), (0.0, 0.22, 0.78), mat_pack, bevel=0.022))
    parts.append(add_box("BackpackTopFlap", (0.29, 0.15, 0.09), (0.0, 0.22, 0.91), mat_pack, bevel=0.018))
    parts.append(add_box("BackpackPocket", (0.21, 0.06, 0.16), (0.0, 0.295, 0.72), mat_pack, bevel=0.015))
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        parts.append(add_box(f"PackStrapBack_{side}", (0.04, 0.02, 0.24), (sx * 0.08, 0.295, 0.82), mat_pack_dark, bevel=0.004))
        parts.append(add_box(f"PackSidePocket_{side}", (0.05, 0.09, 0.14), (sx * 0.155, 0.22, 0.73), mat_pack, bevel=0.01))
        # Correas sobre los hombros y pecho
        parts.append(add_box(f"ShoulderStrapTop_{side}", (0.048, 0.26, 0.03), (sx * 0.125, 0.05, 0.985), mat_pack_dark, bevel=0.005))
        parts.append(add_box(f"ShoulderStrapFront_{side}", (0.045, 0.03, 0.24), (sx * 0.125, -0.155, 0.87), mat_pack_dark, bevel=0.005))

    # 5. CABEZA ESTILIZADA (z: 1.02 -> 1.38)
    parts.append(add_sphere("Head", 0.215, (0.0, -0.01, 1.21), mat_skin, segs=14, rings=8, scale=(1.04, 0.96, 0.96)))
    # Orejas
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        parts.append(add_sphere(f"Ear_{side}", 0.052, (sx * 0.215, 0.0, 1.19), mat_skin, segs=8, rings=6, scale=(0.65, 0.85, 1.0)))
    # Cabello (laterales y nuca asomando bajo el gorro)
    parts.append(add_sphere("HairBack", 0.212, (0.0, 0.025, 1.23), mat_hair, segs=12, rings=7, scale=(1.03, 0.95, 0.92)))

    # Cara: ojos grandes expresivos, cejas, nariz, mejillas, sonrisa
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        ex = sx * 0.082
        parts.append(add_sphere(f"EyeWhite_{side}", 0.044, (ex, -0.19, 1.225), mat_eye_white, segs=10, rings=6, scale=(0.95, 0.55, 1.15)))
        parts.append(add_sphere(f"EyeIris_{side}", 0.032, (ex, -0.205, 1.225), mat_eye_dark, segs=10, rings=6, scale=(0.9, 0.5, 1.1)))
        parts.append(add_sphere(f"EyeGlint_{side}", 0.010, (ex + 0.012, -0.218, 1.242), mat_eye_white, segs=6, rings=4))
        parts.append(add_box(f"Brow_{side}", (0.068, 0.02, 0.022), (ex, -0.20, 1.292), mat_hair, rot=(0.0, sx * -0.12, 0.0), bevel=0.005))
        parts.append(add_sphere(f"Cheek_{side}", 0.034, (sx * 0.125, -0.175, 1.155), mat_cheek, segs=8, rings=4, scale=(1.1, 0.4, 0.7)))

    parts.append(add_sphere("Nose", 0.024, (0.0, -0.222, 1.178), mat_skin, segs=8, rings=5))
    parts.append(add_box("Mouth", (0.065, 0.018, 0.014), (0.0, -0.212, 1.125), mat_hair, bevel=0.003))

    # 6. GORRO AZUL CON BORDE DOBLADO Y POMPÓN (z: 1.24 -> 1.58)
    parts.append(add_sphere("BeanieDome", 0.228, (0.0, 0.005, 1.32), mat_beanie, segs=14, rings=7, scale=(1.03, 1.0, 0.92)))
    parts.append(add_cyl("BeanieCuff", 0.236, 0.085, (0.0, 0.002, 1.295), mat_beanie_cuff, segs=14, rot=(math.radians(-6.0), 0.0, 0.0), scale=(1.04, 1.0, 1.0)))
    parts.append(add_sphere("BeaniePom", 0.068, (0.0, 0.02, 1.54), mat_beanie, segs=10, rings=6))

    # Unir todo en un solo objeto limpio para exportar a Godot
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()

    hero = bpy.context.active_object
    hero.name = "PlayerCharacter"
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR', center='MEDIAN')

    # Añadir luz y cámara de estudio para verlo bien si lo abre en Blender
    bpy.ops.object.light_add(type='SUN', location=(3.0, -3.0, 5.0))
    sun = bpy.context.active_object
    sun.data.energy = 2.5

    out_dir = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models"
    os.makedirs(out_dir, exist_ok=True)
    blend_path = os.path.join(out_dir, "player.blend")
    glb_path = os.path.join(out_dir, "player.glb")

    bpy.ops.wm.save_as_mainfile(filepath=blend_path)

    # Exportar solo la malla del personaje (sin la luz)
    bpy.ops.object.select_all(action='DESELECT')
    hero.select_set(True)
    bpy.context.view_layer.objects.active = hero
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
    )
    print("EXPORTED_PLAYER_OK:", blend_path, glb_path)


if __name__ == "__main__":
    build_character()

