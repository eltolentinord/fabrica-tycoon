import math
import os
import bpy
from mathutils import Vector


# --------------------------------------------------------------------------
# Cliente chibi low-poly — mismo estilo que el jugador (primitivas + flat).
# Sudadera verde con capucha, shorts marrones, gorra roja y zapatillas.
# --------------------------------------------------------------------------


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
    bsdf = None
    for node in mat.node_tree.nodes:
        if node.type == 'BSDF_PRINCIPLED':
            bsdf = node
            break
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


def add_sphere(name, r, loc, mat, segs=14, rings=8, scale=(1.0, 1.0, 1.0), rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    set_flat(obj)
    return obj


def build_customer():
    clear_scene()

    # ---------------- Paleta ----------------
    mat_skin = make_mat("C_Skin", "#F2C2A2", 0.75)
    mat_cheek = make_mat("C_Cheek", "#EA9282", 0.80)
    mat_hair = make_mat("C_Hair", "#5A3A26", 0.78)
    mat_eye_white = make_mat("C_EyeWhite", "#FAFAFA", 0.35)
    mat_eye_dark = make_mat("C_EyeDark", "#241610", 0.20)
    mat_hoodie = make_mat("C_HoodieGreen", "#4CA55F", 0.78)
    mat_hoodie_dark = make_mat("C_HoodieGreenDark", "#37804A", 0.80)
    mat_shorts = make_mat("C_ShortsBrown", "#7E5535", 0.80)
    mat_shorts_dark = make_mat("C_ShortsBrownDark", "#63402A", 0.82)
    mat_cap = make_mat("C_CapRed", "#D5453C", 0.75)
    mat_cap_dark = make_mat("C_CapRedDark", "#A9322C", 0.78)
    mat_shoe = make_mat("C_ShoeWhite", "#EFEAE2", 0.70)
    mat_shoe_dark = make_mat("C_ShoeSole", "#3A3A42", 0.85)
    mat_shoe_accent = make_mat("C_ShoeAccent", "#D5453C", 0.72)
    mat_string = make_mat("C_String", "#E8E4DA", 0.75)

    parts = []

    # ---------------- Zapatillas (z 0 -> 0.13) ----------------
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        x = sx * 0.088
        parts.append(add_box(f"Sole_{side}", (0.155, 0.26, 0.05), (x, -0.035, 0.025), mat_shoe_dark, bevel=0.014))
        parts.append(add_box(f"Shoe_{side}", (0.145, 0.235, 0.085), (x, -0.035, 0.088), mat_shoe, bevel=0.026))
        parts.append(add_box(f"ToeCap_{side}", (0.135, 0.075, 0.055), (x, -0.135, 0.078), mat_shoe, bevel=0.018))
        parts.append(add_box(f"Stripe_{side}", (0.15, 0.05, 0.022), (x, -0.075, 0.105), mat_shoe_accent, bevel=0.006))
        # Tobillo / calcetín
        parts.append(add_cyl(f"Ankle_{side}", 0.058, 0.055, (x, -0.01, 0.145), mat_shoe, segs=8))

    # ---------------- Piernas cortas (z 0.13 -> 0.36) ----------------
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        x = sx * 0.088
        parts.append(add_cyl(f"Leg_{side}", 0.062, 0.24, (x, 0.0, 0.265), mat_skin, segs=8))

    # ---------------- Shorts marrones (z 0.34 -> 0.52) ----------------
    parts.append(add_box("ShortsHip", (0.34, 0.235, 0.16), (0.0, 0.0, 0.475), mat_shorts, bevel=0.035))
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        parts.append(add_box(f"ShortsLeg_{side}", (0.140, 0.215, 0.13), (sx * 0.096, 0.0, 0.395),
                             mat_shorts, bevel=0.026))
        # Bajo de la pernera un poco más oscuro
        parts.append(add_cyl(f"ShortsHem_{side}", 0.076, 0.035, (sx * 0.096, 0.0, 0.338),
                             mat_shorts_dark, segs=8))
    # Cordón de la cintura
    parts.append(add_box("WaistString", (0.09, 0.03, 0.018), (0.0, -0.118, 0.515), mat_string, bevel=0.005))

    # ---------------- Sudadera verde (z 0.50 -> 0.92) ----------------
    parts.append(add_cyl("HoodieTorso", 0.185, 0.36, (0.0, 0.0, 0.705), mat_hoodie, segs=12, scale=(1.06, 0.88, 1.0)))
    # Bajo de la sudadera
    parts.append(add_cyl("HoodieHem", 0.19, 0.055, (0.0, 0.0, 0.535), mat_hoodie_dark, segs=12, scale=(1.06, 0.88, 1.0)))
    # Hombros redondeados
    parts.append(add_sphere("HoodieShoulders", 0.19, (0.0, 0.0, 0.855), mat_hoodie, segs=12, rings=6,
                            scale=(1.06, 0.88, 0.55)))
    # Bolsillo canguro
    parts.append(add_box("KangarooPocket", (0.225, 0.035, 0.115), (0.0, -0.158, 0.625), mat_hoodie_dark, bevel=0.014))
    # Capucha caída en la espalda (+Y) con relieve interior
    parts.append(add_sphere("Hood", 0.138, (0.0, 0.145, 0.785), mat_hoodie, segs=12, rings=6,
                            scale=(1.0, 0.68, 0.98)))
    parts.append(add_sphere("HoodInner", 0.092, (0.0, 0.178, 0.80), mat_hoodie_dark, segs=10, rings=5,
                            scale=(0.9, 0.42, 0.88)))
    # Cuello de la capucha
    parts.append(add_cyl("HoodCollar", 0.128, 0.075, (0.0, 0.045, 0.885), mat_hoodie, segs=12,
                         scale=(1.06, 0.95, 1.0), rot=(math.radians(10.0), 0.0, 0.0)))
    # Cordones
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        parts.append(add_cyl(f"Drawstring_{side}", 0.008, 0.075, (sx * 0.042, -0.162, 0.795),
                             mat_string, segs=6, rot=(math.radians(6.0), 0.0, 0.0)))

    # ---------------- Brazos cortos en A-pose (z 0.85 -> 0.53) ----------------
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        ang = sx * math.radians(-16.0)
        # Hombro redondeado que une la manga con el torso
        parts.append(add_sphere(f"Shoulder_{side}", 0.066, (sx * 0.205, -0.006, 0.828), mat_hoodie,
                                segs=10, rings=6, scale=(1.0, 0.95, 0.95)))
        parts.append(add_cyl(f"UpperArm_{side}", 0.062, 0.17, (sx * 0.222, -0.008, 0.775),
                             mat_hoodie, segs=8, rot=(0.0, ang, 0.0)))
        parts.append(add_cyl(f"ForeArm_{side}", 0.056, 0.15, (sx * 0.285, -0.018, 0.645),
                             mat_hoodie, segs=8, rot=(0.0, ang, 0.0)))
        parts.append(add_cyl(f"Cuff_{side}", 0.058, 0.045, (sx * 0.322, -0.024, 0.578),
                             mat_hoodie_dark, segs=8, rot=(0.0, ang, 0.0)))
        parts.append(add_sphere(f"Hand_{side}", 0.052, (sx * 0.340, -0.030, 0.535), mat_skin, segs=8, rings=6,
                                scale=(0.95, 1.0, 0.9)))

    # ---------------- Cabeza grande redonda (centro z 1.11) ----------------
    parts.append(add_sphere("Head", 0.245, (0.0, -0.005, 1.105), mat_skin, segs=16, rings=10,
                            scale=(1.02, 0.97, 1.0)))
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        parts.append(add_sphere(f"Ear_{side}", 0.048, (sx * 0.240, 0.0, 1.082), mat_skin, segs=8, rings=6,
                                scale=(0.40, 0.72, 0.92)))

    # Cara: ojos grandes, sonrisa pequeña (pegados a la superficie de la cabeza)
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        ex = sx * 0.093
        parts.append(add_sphere(f"EyeWhite_{side}", 0.052, (ex, -0.207, 1.125), mat_eye_white,
                                segs=12, rings=7, scale=(0.95, 0.42, 1.15)))
        parts.append(add_sphere(f"EyeIris_{side}", 0.038, (ex, -0.220, 1.122), mat_eye_dark,
                                segs=10, rings=6, scale=(0.9, 0.34, 1.08)))
        parts.append(add_sphere(f"EyeGlint_{side}", 0.011, (ex + 0.015, -0.230, 1.146), mat_eye_white,
                                segs=6, rings=4))
        parts.append(add_sphere(f"Cheek_{side}", 0.038, (sx * 0.148, -0.178, 1.045), mat_cheek,
                                segs=8, rings=4, scale=(1.1, 0.30, 0.72)))
    parts.append(add_sphere("Nose", 0.022, (0.0, -0.246, 1.072), mat_skin, segs=8, rings=5))
    # Sonrisa: tres piezas pequeñas formando una curva suave
    parts.append(add_box("MouthMid", (0.042, 0.012, 0.011), (0.0, -0.2135, 0.995), mat_hair, bevel=0.003))
    for side, sx in [("L", 1.0), ("R", -1.0)]:
        parts.append(add_box(f"MouthSide_{side}", (0.020, 0.012, 0.010), (sx * 0.029, -0.2115, 1.001),
                             mat_hair, rot=(0.0, sx * -0.30, 0.0), bevel=0.003))

    # ---------------- Gorra roja (z 1.24 -> 1.40) ----------------
    parts.append(add_sphere("CapDome", 0.252, (0.0, 0.0, 1.262), mat_cap, segs=16, rings=8,
                            scale=(1.03, 1.0, 0.70)))
    # Banda pegada a la unión cabeza-gorra (radio calibrado para no asomar)
    parts.append(add_cyl("CapBand", 0.248, 0.045, (0.0, 0.0, 1.198), mat_cap_dark, segs=16,
                         scale=(1.01, 1.0, 1.0)))
    # Visera al frente (-Y), inclinada hacia abajo para que se lea desde el frente
    parts.append(add_box("CapBrim", (0.335, 0.215, 0.038), (0.0, -0.315, 1.243), mat_cap,
                         rot=(math.radians(-11.0), 0.0, 0.0), bevel=0.013))
    parts.append(add_sphere("CapButton", 0.026, (0.0, 0.0, 1.432), mat_cap_dark, segs=8, rings=5))
    # Costura central de la gorra
    parts.append(add_box("CapSeam", (0.016, 0.24, 0.03), (0.0, 0.0, 1.385), mat_cap_dark, bevel=0.005))

    # ---------------- Unir ----------------
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()

    obj = bpy.context.active_object
    obj.name = "CustomerCharacter"
    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR', center='MEDIAN')

    out_dir = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models"
    os.makedirs(out_dir, exist_ok=True)
    blend_path = os.path.join(out_dir, "customer.blend")
    glb_path = os.path.join(out_dir, "customer.glb")

    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format='GLB', use_selection=True, export_yup=True)
    print("EXPORTED_CUSTOMER_OK:", blend_path, glb_path)
    return obj


# --------------------------------------------------------------------------
# Hoja de referencia: frente / lado / espalda, misma escala y altura
# --------------------------------------------------------------------------

PREVIEW_DIR = "/home/cesardev/.cache/fabrica_previews"


def setup_render():
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    sc = bpy.context.scene

    ids = [i.identifier for i in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
    eevee = [i for i in ids if 'EEVEE' in i]
    if eevee:
        sc.render.engine = eevee[0]
    elif 'BLENDER_WORKBENCH' in ids:
        sc.render.engine = 'BLENDER_WORKBENCH'

    sc.render.resolution_x = 600
    sc.render.resolution_y = 900
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.film_transparent = False
    try:
        sc.eevee.taa_render_samples = 32
    except Exception:
        pass
    try:
        sc.eevee.use_shadows = True
    except Exception:
        pass
    try:
        sc.view_settings.view_transform = 'Standard'
    except Exception:
        pass

    # Fondo gris claro plano
    world = bpy.data.worlds.get('World') or bpy.data.worlds.new('World')
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get('Background')
    if bg is None:
        bg = world.node_tree.nodes.new('ShaderNodeBackground')
        out = world.node_tree.nodes.get('World Output') or world.node_tree.nodes.new('ShaderNodeOutputWorld')
        world.node_tree.links.new(bg.outputs['Background'], out.inputs['Surface'])
    bg.inputs['Color'].default_value = (0.72, 0.72, 0.72, 1.0)
    bg.inputs['Strength'].default_value = 1.0

    # Luces de estudio suaves
    for name, loc, energy, size in [
        ("KeyLight", (2.6, -3.4, 3.2), 320.0, 4.0),
        ("FillLight", (-3.2, -2.2, 1.8), 140.0, 5.0),
        ("RimLight", (0.0, 3.6, 2.8), 180.0, 4.0),
    ]:
        ld = bpy.data.lights.new(name, 'AREA')
        ld.energy = energy
        ld.size = size
        lo = bpy.data.objects.new(name, ld)
        bpy.context.scene.collection.objects.link(lo)
        lo.location = loc
        d = Vector((0.0, 0.0, 0.75)) - Vector(loc)
        lo.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()

    # Cámara ortográfica
    cd = bpy.data.cameras.new("TurnCam")
    cam = bpy.data.objects.new("TurnCam", cd)
    bpy.context.scene.collection.objects.link(cam)
    cd.type = 'ORTHO'
    cd.ortho_scale = 1.72
    sc.camera = cam
    return cam


def render_turnaround(obj):
    cam = setup_render()
    sc = bpy.context.scene
    target = Vector((0.0, 0.0, 0.73))
    dist = 6.0

    views = [
        ("front", Vector((0.0, -dist, 0.73))),
        ("side", Vector((dist, 0.0, 0.73))),
        ("back", Vector((0.0, dist, 0.73))),
    ]
    out = []
    for name, pos in views:
        cam.location = pos
        d = target - pos
        cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        path = os.path.join(PREVIEW_DIR, f"customer_{name}.png")
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
        out.append(path)
    print("TURNAROUND_RENDERED:", out)
    return out


if __name__ == "__main__":
    character = build_customer()
    render_turnaround(character)
