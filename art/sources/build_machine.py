import math
import os
import bpy
from mathutils import Vector

# --------------------------------------------------------------------------
# Máquina industrial low-poly para el tycoon.
# Referencia: cuerpo de acero con cantoneras azules, tolva de entrada (-X),
# rampa de salida (-Y), panel con botones + manómetro, baliza verde, patas
# de tubo con bridas y franjas de peligro en la falda.
# --------------------------------------------------------------------------

PREVIEW_DIR = "/home/cesardev/.cache/fabrica_previews"
OUT_DIR = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models"


def clear_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)


def hex_to_linear(hex_str):
    hex_str = hex_str.lstrip('#')
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0

    def srgb_to_lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), 1.0)


def make_mat(name, hex_color, roughness=0.6, metallic=0.0):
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
        bsdf.inputs["Metallic"].default_value = metallic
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


def add_pipe(name, p1, p2, r, mat, segs=8):
    a, b = Vector(p1), Vector(p2)
    vec = b - a
    length = vec.length
    mid = (a + b) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=length, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = vec.to_track_quat('Z', 'Y').to_euler()
    assign_mat(obj, mat)
    set_flat(obj)
    return obj


def add_sphere(name, r, loc, mat, segs=12, rings=6, scale=(1.0, 1.0, 1.0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(obj, mat)
    set_flat(obj)
    return obj


def build_machine():
    clear_scene()

    steel = make_mat("M_Steel", "#98A1AB", 0.55, 0.25)
    steel_light = make_mat("M_SteelLight", "#AAB2BB", 0.55, 0.25)
    steel_dark = make_mat("M_SteelDark", "#6E7681", 0.6, 0.3)
    blue = make_mat("M_Blue", "#3E86D6", 0.5)
    blue_dark = make_mat("M_BlueDark", "#2C6CB2", 0.55)
    yellow = make_mat("M_HazardYellow", "#F0C33C", 0.6)
    black = make_mat("M_HazardBlack", "#23262B", 0.65)
    inner = make_mat("M_Inner", "#3A3F46", 0.85)
    green = make_mat("M_Beacon", "#4ED97A", 0.35)
    red = make_mat("M_BtnRed", "#D9483F", 0.45)
    green_btn = make_mat("M_BtnGreen", "#47B85A", 0.45)
    white = make_mat("M_Gauge", "#F2F4F6", 0.4)

    parts = []

    # ---------------- Patas de tubo con bridas ----------------
    for sx in (1.0, -1.0):
        for sy in (1.0, -1.0):
            foot_x, foot_y = sx * 0.86, sy * 0.78
            parts.append(add_cyl(f"Foot_{sx}_{sy}", 0.125, 0.05, (foot_x, foot_y, 0.025), steel_dark, segs=10))
            parts.append(add_cyl(f"Flange_{sx}_{sy}", 0.105, 0.045, (foot_x, foot_y, 0.067), steel, segs=10))
            parts.append(add_cyl(f"Leg_{sx}_{sy}", 0.085, 0.315, (foot_x, foot_y, 0.245), steel, segs=10))
            parts.append(add_sphere(f"Elbow_{sx}_{sy}", 0.092, (foot_x, foot_y, 0.405), steel, segs=10, rings=5))
            parts.append(add_pipe(f"LegArm_{sx}_{sy}",
                                  (sx * 0.58, sy * 0.52, 0.405),
                                  (foot_x, foot_y, 0.405), 0.085, steel, segs=10))

    # ---------------- Falda con franjas de peligro ----------------
    parts.append(add_box("Skirt", (1.52, 1.38, 0.26), (0.0, 0.0, 0.49), steel, bevel=0.035))
    # Banda de peligro
    hazard = add_box("HazardBand", (1.06, 0.035, 0.185), (0.0, -0.700, 0.49), yellow)
    stripes = []
    for i in range(-4, 5):
        s = add_box(f"Stripe_{i}", (0.075, 0.05, 0.44), (i * 0.21, -0.705, 0.49), black,
                    rot=(0.0, math.radians(45.0), 0.0))
        stripes.append(s)
    bpy.ops.object.select_all(action='DESELECT')
    for s in stripes:
        s.select_set(True)
    bpy.context.view_layer.objects.active = stripes[0]
    bpy.ops.object.join()
    stripe_obj = bpy.context.active_object
    stripe_obj.name = "HazardStripes"
    mod = stripe_obj.modifiers.new("Clip", 'BOOLEAN')
    mod.operation = 'INTERSECT'
    mod.object = hazard
    mod.solver = 'EXACT'
    bpy.ops.object.modifier_apply(modifier="Clip")
    stripe_obj.location.y -= 0.005
    parts.append(hazard)
    parts.append(stripe_obj)

    # Cantoneras azules de la base
    for sx in (1.0, -1.0):
        for sy in (1.0, -1.0):
            parts.append(add_box(f"BaseBracket_{sx}_{sy}", (0.14, 0.14, 0.30),
                                 (sx * 0.745, sy * 0.675, 0.49), blue, bevel=0.02))
    # Placa de anclaje bajo la falda
    parts.append(add_box("SkirtUnder", (1.40, 1.26, 0.06), (0.0, 0.0, 0.375), steel_dark, bevel=0.02))

    # ---------------- Cuerpo principal ----------------
    parts.append(add_box("Body", (1.44, 1.30, 0.90), (0.0, 0.0, 1.07), steel, bevel=0.055))
    # Junta horizontal que separa paneles inferiores/superiores
    parts.append(add_box("BodySeam", (1.315, 1.185, 0.022), (0.0, 0.0, 0.700), inner))
    # Costillas verticales azules en las esquinas
    for sx in (1.0, -1.0):
        for sy in (1.0, -1.0):
            parts.append(add_box(f"CornerTrim_{sx}_{sy}", (0.105, 0.105, 0.86),
                                 (sx * 0.722, sy * 0.652, 1.07), blue, bevel=0.02))

    # Panel frontal hundido (zona de salida)
    parts.append(add_box("FrontRecess", (0.70, 0.035, 0.44), (0.0, -0.658, 1.00), inner, bevel=0.015))
    # Remaches del frente
    for sx in (1.0, -1.0):
        for z in (0.70, 1.42):
            parts.append(add_cyl(f"Bolt_{sx}_{z}", 0.026, 0.03, (sx * 0.60, -0.662, z), steel_dark,
                                 segs=8, rot=(math.radians(90.0), 0.0, 0.0)))
    # Paneles laterales con remaches
    for sx in (1.0, -1.0):
        parts.append(add_box(f"SidePanel_{sx}", (0.03, 0.84, 0.54), (sx * 0.722, 0.0, 1.10),
                             steel_dark, bevel=0.012))
        for sy2 in (1.0, -1.0):
            for z in (0.88, 1.32):
                parts.append(add_cyl(f"SideBolt_{sx}_{sy2}_{z}", 0.024, 0.028,
                                     (sx * 0.742, sy2 * 0.40, z), inner, segs=8,
                                     rot=(0.0, math.radians(90.0), 0.0)))

    # ---------------- Tapa superior ----------------
    parts.append(add_box("TopRim", (1.50, 1.36, 0.075), (0.0, 0.0, 1.552), blue, bevel=0.02))
    parts.append(add_box("TopPlate", (1.34, 1.20, 0.085), (0.0, 0.0, 1.615), steel_light, bevel=0.03))
    for sx in (1.0, -1.0):
        for sy in (1.0, -1.0):
            parts.append(add_cyl(f"TopBolt_{sx}_{sy}", 0.030, 0.024,
                                 (sx * 0.55, sy * 0.46, 1.665), steel_dark, segs=8))

    # ---------------- Tolva de entrada (-X) ----------------
    tray_x = -0.86
    parts.append(add_box("TrayFloor", (0.36, 0.74, 0.05), (tray_x, 0.0, 1.10), steel, bevel=0.012))
    parts.append(add_box("TrayInner", (0.30, 0.66, 0.03), (tray_x, 0.0, 1.125), inner))
    for sy in (1.0, -1.0):
        parts.append(add_box(f"TraySide_{sy}", (0.36, 0.045, 0.15), (tray_x, sy * 0.36, 1.165),
                             steel, bevel=0.012))
    parts.append(add_box("TrayOuter", (0.045, 0.74, 0.15), (tray_x - 0.18, 0.0, 1.165), steel, bevel=0.012))
    # Borde azul de la tolva
    parts.append(add_box("TrayLip", (0.05, 0.78, 0.035), (tray_x - 0.18, 0.0, 1.25), blue, bevel=0.008))
    for sy in (1.0, -1.0):
        parts.append(add_box(f"TrayLipSide_{sy}", (0.38, 0.05, 0.035), (tray_x, sy * 0.385, 1.25),
                             blue, bevel=0.008))

    # ---------------- Rampa de salida (-Y) ----------------
    parts.append(add_box("ChuteFloor", (0.48, 0.50, 0.09), (0.0, -0.870, 0.915), steel,
                         rot=(math.radians(20.0), 0.0, 0.0), bevel=0.018))
    for sx in (1.0, -1.0):
        parts.append(add_box(f"ChuteWall_{sx}", (0.07, 0.50, 0.21), (sx * 0.238, -0.870, 0.985),
                             steel, rot=(math.radians(20.0), 0.0, 0.0), bevel=0.014))
    parts.append(add_box("ChuteLip", (0.56, 0.07, 0.15), (0.0, -1.075, 0.825), blue, bevel=0.016))
    # Capó sobre la boca de salida
    parts.append(add_box("ChuteHood", (0.68, 0.34, 0.11), (0.0, -0.700, 1.165), steel, bevel=0.02))
    parts.append(add_box("ChuteHoodTrim", (0.70, 0.06, 0.115), (0.0, -0.855, 1.165), blue, bevel=0.012))

    # ---------------- Panel de control ----------------
    parts.append(add_box("ControlPanel", (0.46, 0.055, 0.22), (0.34, -0.678, 1.315), steel_dark, bevel=0.018))
    parts.append(add_cyl("BtnRedRing", 0.052, 0.02, (0.20, -0.700, 1.372), inner, segs=10,
                         rot=(math.radians(90.0), 0.0, 0.0)))
    parts.append(add_cyl("BtnRed", 0.040, 0.035, (0.20, -0.712, 1.372), red, segs=10,
                         rot=(math.radians(90.0), 0.0, 0.0)))
    parts.append(add_cyl("BtnGreenRing", 0.052, 0.02, (0.20, -0.700, 1.268), inner, segs=10,
                         rot=(math.radians(90.0), 0.0, 0.0)))
    parts.append(add_cyl("BtnGreen", 0.040, 0.035, (0.20, -0.712, 1.268), green_btn, segs=10,
                         rot=(math.radians(90.0), 0.0, 0.0)))
    parts.append(add_box("SwitchBase", (0.075, 0.04, 0.115), (0.31, -0.700, 1.32), inner, bevel=0.008))
    parts.append(add_box("Switch", (0.03, 0.05, 0.075), (0.31, -0.722, 1.335), black,
                         rot=(math.radians(-12.0), 0.0, 0.0), bevel=0.006))
    # Manómetro
    parts.append(add_cyl("GaugeRim", 0.082, 0.03, (0.535, -0.690, 1.315), inner, segs=14,
                         rot=(math.radians(90.0), 0.0, 0.0)))
    parts.append(add_cyl("GaugeFace", 0.068, 0.032, (0.535, -0.706, 1.315), white, segs=14,
                         rot=(math.radians(90.0), 0.0, 0.0)))
    parts.append(add_box("GaugeNeedle", (0.008, 0.012, 0.055), (0.545, -0.724, 1.326), black,
                         rot=(0.0, math.radians(-32.0), 0.0)))

    # ---------------- Baliza superior (la cúpula va aparte para animarla) ----------------
    parts.append(add_cyl("BeaconBase", 0.082, 0.045, (0.44, -0.40, 1.675), steel_dark, segs=12))
    parts.append(add_cyl("BeaconRing", 0.070, 0.03, (0.44, -0.40, 1.705), steel, segs=12))
    dome = add_sphere("BeaconDome", 0.085, (0.44, -0.40, 1.755), green, segs=12, rings=7,
                      scale=(1.0, 1.0, 1.12))

    # ---------------- Puerta de acceso trasera ----------------
    parts.append(add_box("BackDoorFrame", (1.04, 0.025, 0.74), (0.0, 0.648, 1.03), inner, bevel=0.012))
    parts.append(add_box("BackDoor", (0.98, 0.035, 0.68), (0.0, 0.660, 1.03), steel, bevel=0.02))
    parts.append(add_box("BackDoorInset", (0.84, 0.02, 0.40), (0.0, 0.672, 0.93), steel_dark, bevel=0.012))
    for i in range(4):
        parts.append(add_box(f"Vent_{i}", (0.62, 0.025, 0.035), (0.0, 0.682, 0.82 + i * 0.075),
                             inner, bevel=0.006))
    for sx in (1.0, -1.0):
        for sz in (1.0, -1.0):
            parts.append(add_cyl(f"DoorBolt_{sx}_{sz}", 0.026, 0.03,
                                 (sx * 0.40, 0.686, 1.03 + sz * 0.23), steel_dark,
                                 segs=8, rot=(math.radians(90.0), 0.0, 0.0)))
    parts.append(add_box("DoorHandle", (0.11, 0.055, 0.05), (0.35, 0.690, 1.22), blue, bevel=0.012))
    parts.append(add_box("BackNamePlate", (0.30, 0.03, 0.055), (0.0, 0.665, 1.40), blue_dark, bevel=0.008))

    # ---------------- Unir ----------------
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = "MachineBody"

    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    for target_obj in (obj, dome):
        bpy.ops.object.select_all(action='DESELECT')
        target_obj.select_set(True)
        bpy.context.view_layer.objects.active = target_obj
        bpy.ops.object.origin_set(type='ORIGIN_CURSOR', center='MEDIAN')

    os.makedirs(OUT_DIR, exist_ok=True)
    blend_path = os.path.join(OUT_DIR, "machine.blend")
    glb_path = os.path.join(OUT_DIR, "machine.glb")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    dome.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format='GLB', use_selection=True, export_yup=True)
    print("EXPORTED_MACHINE_OK:", blend_path, glb_path)
    return obj


# --------------------------------------------------------------------------
# Hoja de referencia: isométrica 3/4, frente, lateral y espalda
# --------------------------------------------------------------------------

def setup_render():
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    sc = bpy.context.scene
    ids = [i.identifier for i in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
    eevee = [i for i in ids if 'EEVEE' in i]
    if eevee:
        sc.render.engine = eevee[0]
    elif 'BLENDER_WORKBENCH' in ids:
        sc.render.engine = 'BLENDER_WORKBENCH'
    sc.render.resolution_x = 640
    sc.render.resolution_y = 640
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.film_transparent = False
    try:
        sc.eevee.taa_render_samples = 48
    except Exception:
        pass
    try:
        sc.view_settings.view_transform = 'Standard'
    except Exception:
        pass

    world = bpy.data.worlds.get('World') or bpy.data.worlds.new('World')
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get('Background')
    if bg is None:
        bg = world.node_tree.nodes.new('ShaderNodeBackground')
        out = world.node_tree.nodes.get('World Output') or world.node_tree.nodes.new('ShaderNodeOutputWorld')
        world.node_tree.links.new(bg.outputs['Background'], out.inputs['Surface'])
    bg.inputs['Color'].default_value = (0.74, 0.74, 0.74, 1.0)
    bg.inputs['Strength'].default_value = 0.85

    suns = []
    for name, energy in [("KeySun", 1.7), ("FillSun", 1.0), ("RimSun", 0.8)]:
        ld = bpy.data.lights.new(name, 'SUN')
        ld.energy = energy
        ld.angle = math.radians(28.0)
        lo = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(lo)
        suns.append(lo)

    cd = bpy.data.cameras.new("SheetCam")
    cam = bpy.data.objects.new("SheetCam", cd)
    sc.collection.objects.link(cam)
    cd.type = 'ORTHO'
    cd.ortho_scale = 3.05
    sc.camera = cam
    return cam, suns


def aim(obj, direction):
    obj.rotation_euler = Vector(direction).normalized().to_track_quat('-Z', 'Y').to_euler()


def render_views(cam, suns):
    sc = bpy.context.scene
    target = Vector((0.0, 0.0, 0.90))
    views = [
        ("iso", Vector((-3.9, -3.9, 3.0))),
        ("front", Vector((0.0, -6.0, 0.90))),
        ("side", Vector((-6.0, 0.0, 0.90))),
        ("back", Vector((0.0, 6.0, 0.90))),
    ]
    out = []
    for name, pos in views:
        cam.location = pos
        d = (target - pos).normalized()
        cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        right = d.cross(Vector((0.0, 0.0, 1.0))).normalized()

        key_pos = target - d * 4.0 - right * 3.4 + Vector((0.0, 0.0, 3.4))
        fill_pos = target - d * 4.0 + right * 3.6 + Vector((0.0, 0.0, 1.0))
        rim_pos = target + d * 3.0 + Vector((0.0, 0.0, 2.6))
        for sun, p in zip(suns, [key_pos, fill_pos, rim_pos]):
            sun.location = p
            aim(sun, target - p)

        path = os.path.join(PREVIEW_DIR, f"machine_{name}.png")
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
        out.append(path)
    print("MACHINE_RENDERED:", out)
    return out


if __name__ == "__main__":
    machine = build_machine()
    cam, suns = setup_render()
    render_views(cam, suns)
