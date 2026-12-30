import bpy
import math
import os

OUT_DIR = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models"

PALETTE = {
    "Mat_White": (0.94, 0.94, 0.92, 0.85, 0.0),
    "Mat_Cream": (0.96, 0.89, 0.74, 0.88, 0.0),
    "Mat_Dough": (0.94, 0.78, 0.50, 0.85, 0.0),
    "Mat_Steel": (0.68, 0.74, 0.78, 0.45, 0.35),
    "Mat_DarkMetal": (0.26, 0.28, 0.32, 0.55, 0.30),
    "Mat_SkyBlue": (0.36, 0.74, 0.94, 0.75, 0.0),
    "Mat_SiloBlue": (0.58, 0.78, 0.95, 0.75, 0.0),
    "Mat_Red": (0.88, 0.28, 0.24, 0.78, 0.0),
    "Mat_Pink": (0.95, 0.50, 0.68, 0.72, 0.0),
    "Mat_Glaze": (0.98, 0.38, 0.62, 0.35, 0.0),
    "Mat_Yellow": (0.96, 0.78, 0.22, 0.72, 0.0),
    "Mat_Choco": (0.38, 0.22, 0.14, 0.80, 0.0),
    "Mat_Cyan": (0.28, 0.82, 0.90, 0.75, 0.0),
    "Mat_OrangeGlow": (1.0, 0.55, 0.14, 0.40, 0.0),
    "Mat_Glass": (0.72, 0.88, 0.96, 0.25, 0.0),
    "Mat_Sack": (0.88, 0.80, 0.66, 0.92, 0.0),
}


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_mat(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    r, g, b, rough, metal = PALETTE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if name == "Mat_OrangeGlow":
            bsdf.inputs["Emission Color"].default_value = (1.0, 0.45, 0.08, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 0.8
    return mat


def add_box(name, size, loc, mat_name, parent=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    obj.data.materials.append(get_mat(mat_name))
    if parent:
        obj.parent = parent
    return obj


def add_cyl(name, radius, height, loc, mat_name, parent=None, rot=(0, 0, 0), segs=14):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=height, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(get_mat(mat_name))
    if parent:
        obj.parent = parent
    return obj


def add_cone(name, r1, r2, height, loc, mat_name, parent=None, segs=14):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=height, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(get_mat(mat_name))
    if parent:
        obj.parent = parent
    return obj


def add_sphere(name, radius, loc, mat_name, parent=None, scale=(1, 1, 1), segs=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=8, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    obj.data.materials.append(get_mat(mat_name))
    if parent:
        obj.parent = parent
    return obj


def add_torus(name, major_r, minor_r, loc, mat_name, parent=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=16, minor_segments=8,
        major_radius=major_r, minor_radius=minor_r,
        location=loc, rotation=rot
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(get_mat(mat_name))
    if parent:
        obj.parent = parent
    return obj


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported {path}")


def build_flour_silo():
    clear_scene()
    root = bpy.data.objects.new("FlourSilo", None)
    bpy.context.collection.objects.link(root)

    # 4 patas metálicas con base
    for sx in (-0.42, 0.42):
        for sy in (-0.42, 0.42):
            add_cyl(f"Leg_{sx}_{sy}", 0.07, 0.65, (sx, sy, 0.325), "Mat_DarkMetal", root)
            add_cyl(f"Foot_{sx}_{sy}", 0.11, 0.06, (sx, sy, 0.03), "Mat_Steel", root)

    # Embudo inferior + tanque cilíndrico alto
    add_cone("Hopper", 0.64, 0.20, 0.45, (0, 0, 0.68), "Mat_Steel", root)
    add_cyl("SiloTank", 0.64, 1.15, (0, 0, 1.45), "Mat_SiloBlue", root, segs=16)
    add_cyl("SiloBandMid", 0.66, 0.10, (0, 0, 1.45), "Mat_White", root, segs=16)
    add_cone("SiloRoof", 0.68, 0.12, 0.38, (0, 0, 2.21), "Mat_SkyBlue", root, segs=16)
    add_cyl("SiloCap", 0.14, 0.12, (0, 0, 2.44), "Mat_Steel", root)

    # Mirilla vertical con harina blanca visible
    add_box("SightFrame", (0.24, 0.10, 0.64), (0, -0.62, 1.45), "Mat_DarkMetal", root)
    add_box("SightFlour", (0.16, 0.11, 0.54), (0, -0.63, 1.45), "Mat_White", root)

    # Escalera lateral
    for side in (-0.12, 0.12):
        add_cyl(f"LadderRail_{side}", 0.025, 1.50, (0.66, side, 1.25), "Mat_DarkMetal", root)
    for rz in (0.65, 0.90, 1.15, 1.40, 1.65, 1.90):
        add_cyl(f"Rung_{rz}", 0.02, 0.24, (0.66, 0, rz), "Mat_DarkMetal", root, rot=(math.pi * 0.5, 0, 0))

    # Sacos de harina apilados en la base
    add_sphere("Sack1", 0.22, (-0.18, -0.18, 0.16), "Mat_Sack", root, scale=(1.2, 0.9, 0.7))
    add_sphere("Sack2", 0.22, (0.18, -0.14, 0.16), "Mat_Sack", root, scale=(1.1, 0.95, 0.7))
    add_sphere("Sack3", 0.20, (0.0, -0.16, 0.36), "Mat_Sack", root, scale=(1.15, 0.85, 0.68))

    export_glb("flour_silo.glb")


def build_mixer():
    clear_scene()
    root = bpy.data.objects.new("Mixer", None)
    bpy.context.collection.objects.link(root)

    # Pedestal bajo y ancho en forma de C
    add_box("BasePlate", (1.35, 1.25, 0.18), (0, 0, 0.09), "Mat_White", root)
    add_box("Pedestal", (1.15, 0.45, 0.65), (0, 0.35, 0.50), "Mat_SkyBlue", root)
    add_box("HeadArm", (0.55, 0.85, 0.34), (0, 0.10, 1.32), "Mat_SkyBlue", root)
    add_cyl("HeadCap", 0.26, 0.14, (0, -0.12, 1.54), "Mat_White", root)

    # Gran bol metálico abierto adelante
    add_cyl("BowlOuter", 0.48, 0.56, (0, -0.18, 0.46), "Mat_Steel", root, segs=16)
    add_torus("BowlRim", 0.46, 0.045, (0, -0.18, 0.74), "Mat_White", root)
    add_sphere("DoughMound", 0.38, (0, -0.18, 0.66), "Mat_Dough", root, scale=(1.0, 1.0, 0.52))

    # Batidor giratorio (nodo Whisk para animar)
    whisk = bpy.data.objects.new("Whisk", None)
    whisk.location = (0, -0.18, 1.15)
    bpy.context.collection.objects.link(whisk)
    whisk.parent = root
    add_cyl("WhiskShaft", 0.045, 0.52, (0, 0, -0.22), "Mat_DarkMetal", whisk)
    add_box("WhiskBladeA", (0.48, 0.06, 0.14), (0, 0, -0.38), "Mat_Steel", whisk)
    add_box("WhiskBladeB", (0.06, 0.48, 0.14), (0, 0, -0.38), "Mat_Steel", whisk)

    # Botones frontales
    add_cyl("BtnGreen", 0.06, 0.05, (-0.36, 0.10, 0.72), "Mat_Cyan", root, rot=(math.pi * 0.5, 0, 0))
    add_cyl("BtnRed", 0.06, 0.05, (-0.36, 0.10, 0.56), "Mat_Red", root, rot=(math.pi * 0.5, 0, 0))

    export_glb("mixer.glb")


def build_oven():
    clear_scene()
    root = bpy.data.objects.new("Oven", None)
    bpy.context.collection.objects.link(root)

    # Cuerpo robusto de horno rojo ladrillo
    add_box("OvenPlinth", (1.42, 1.28, 0.22), (0, 0, 0.11), "Mat_DarkMetal", root)
    add_box("OvenBody", (1.36, 1.18, 1.10), (0, 0, 0.77), "Mat_Red", root)
    add_box("OvenTopTrim", (1.44, 1.24, 0.12), (0, 0, 1.36), "Mat_Cream", root)

    # Chimenea alta atrás
    add_cyl("ChimneyBase", 0.20, 0.65, (-0.32, 0.28, 1.72), "Mat_DarkMetal", root)
    add_cone("ChimneyCap", 0.28, 0.06, 0.16, (-0.32, 0.28, 2.12), "Mat_Steel", root)

    # Puerta frontal de cristal con brillo naranja interior
    add_box("DoorFrame", (0.94, 0.10, 0.62), (0, -0.60, 0.72), "Mat_DarkMetal", root)
    glow = add_box("OvenGlow", (0.80, 0.08, 0.48), (0, -0.62, 0.72), "Mat_OrangeGlow", root)
    add_box("DoorHandle", (0.54, 0.08, 0.06), (0, -0.68, 1.06), "Mat_Steel", root)

    # Perillas de temperatura
    for kx in (-0.36, 0.0, 0.36):
        add_cyl(f"Knob_{kx}", 0.065, 0.08, (kx, -0.62, 1.18), "Mat_Cream", root, rot=(math.pi * 0.5, 0, 0))

    export_glb("oven.glb")


def build_glazer():
    clear_scene()
    root = bpy.data.objects.new("Glazer", None)
    bpy.context.collection.objects.link(root)

    # Base abierta con rejilla de escurrido
    add_box("BaseTray", (1.40, 1.20, 0.22), (0, 0, 0.11), "Mat_Cream", root)
    add_box("DripPool", (1.02, 0.84, 0.06), (0, 0, 0.24), "Mat_Glaze", root)

    # Dos columnas laterales formando un arco abierto
    add_box("PillarL", (0.28, 0.90, 1.22), (-0.54, 0, 0.82), "Mat_Pink", root)
    add_box("PillarR", (0.28, 0.90, 1.22), (0.54, 0, 0.82), "Mat_Pink", root)

    # Tanque superior de glaseado
    add_box("TopTank", (1.42, 0.96, 0.44), (0, 0, 1.56), "Mat_Pink", root)
    add_cyl("GlazeVat", 0.38, 0.22, (0, 0, 1.84), "Mat_Glaze", root, segs=16)

    # Boquillas y cortina de glaseado (nodo GlazeWaterfall animado)
    wf = bpy.data.objects.new("GlazeWaterfall", None)
    wf.location = (0, 0, 1.0)
    bpy.context.collection.objects.link(wf)
    wf.parent = root
    for nx in (-0.30, 0.0, 0.30):
        add_cyl(f"Nozzle_{nx}", 0.05, 0.22, (nx, 0, 0.28), "Mat_Steel", wf)
        add_cyl(f"Stream_{nx}", 0.04, 0.68, (nx, 0, -0.18), "Mat_Glaze", wf)

    export_glb("glazer.glb")


def build_decorator():
    clear_scene()
    root = bpy.data.objects.new("Decorator", None)
    bpy.context.collection.objects.link(root)

    # Base amarilla + plato giratorio (nodo Turntable)
    add_box("BaseUnit", (1.36, 1.22, 0.28), (0, 0, 0.14), "Mat_Yellow", root)
    tt = bpy.data.objects.new("Turntable", None)
    tt.location = (0, -0.06, 0.32)
    bpy.context.collection.objects.link(tt)
    tt.parent = root
    add_cyl("Platter", 0.44, 0.08, (0, 0, 0.04), "Mat_White", tt, segs=16)
    add_torus("SampleDonut", 0.18, 0.065, (0, 0, 0.12), "Mat_Dough", tt)
    add_torus("SampleGlaze", 0.18, 0.055, (0, 0, 0.14), "Mat_Choco", tt)

    # Arco trasero amarillo que sostiene el brazo dispensador
    add_box("GantryPost", (0.34, 0.34, 1.38), (0, 0.44, 0.96), "Mat_Yellow", root)

    # Brazo articulado con 4 tubos de chispas de colores (nodo SprinkleArm)
    arm = bpy.data.objects.new("SprinkleArm", None)
    arm.location = (0, 0.0, 1.50)
    bpy.context.collection.objects.link(arm)
    arm.parent = root
    add_box("ArmBridge", (0.96, 0.56, 0.22), (0, 0.14, 0.0), "Mat_Yellow", arm)

    tub_colors = [
        (-0.33, "Mat_Pink"),
        (-0.11, "Mat_Cyan"),
        (0.11, "Mat_Choco"),
        (0.33, "Mat_Red"),
    ]
    for tx, mname in tub_colors:
        add_cyl(f"SprinkleTube_{tx}", 0.075, 0.42, (tx, -0.04, 0.28), mname, arm)
        add_cone(f"SprinkleTip_{tx}", 0.065, 0.02, 0.18, (tx, -0.04, -0.18), "Mat_Steel", arm)

    export_glb("decorator.glb")


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    build_flour_silo()
    build_mixer()
    build_oven()
    build_glazer()
    build_decorator()
    print("ALL 5 DONUT MACHINES BUILT!")

