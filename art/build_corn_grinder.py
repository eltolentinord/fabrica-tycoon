import bpy
import math
import os

OUT_DIR = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models"

PALETTE = {
    "Mat_TealBlue": (0.24, 0.66, 0.88, 0.72, 0.0),
    "Mat_TealDark": (0.16, 0.48, 0.68, 0.76, 0.0),
    "Mat_Yellow": (0.98, 0.78, 0.20, 0.68, 0.0),
    "Mat_Steel": (0.72, 0.77, 0.82, 0.40, 0.42),
    "Mat_DarkMetal": (0.26, 0.29, 0.34, 0.50, 0.35),
    "Mat_CornGold": (0.98, 0.82, 0.18, 0.72, 0.0),
    "Mat_Dough": (0.95, 0.82, 0.54, 0.86, 0.0),
    "Mat_White": (0.94, 0.94, 0.92, 0.84, 0.0),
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


def add_cyl(name, r1, r2, height, loc, mat_name, parent=None, rot=(0, 0, 0), segs=12):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=height, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(get_mat(mat_name))
    if parent:
        obj.parent = parent
    return obj


def add_sphere(name, radius, loc, mat_name, parent=None, scale=(1, 1, 1), rot=(0, 0, 0), segs=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=6, radius=radius, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    obj.data.materials.append(get_mat(mat_name))
    if parent:
        obj.parent = parent
    return obj


def build_toothed_roller(name, loc, root):
    roller = bpy.data.objects.new(name, None)
    roller.location = loc
    bpy.context.collection.objects.link(roller)
    roller.parent = root
    # Eje metálico horizontal a lo largo de Y (Blender Y = Godot Z)
    add_cyl(f"{name}_Core", 0.16, 0.16, 0.96, (0, 0, 0), "Mat_DarkMetal", roller, rot=(math.pi * 0.5, 0, 0), segs=12)
    # 6 aspas/dientes sobresaliendo alrededor del eje X/Z
    for k in range(6):
        ang = k * (math.pi * 2.0 / 6.0)
        tx = math.cos(ang) * 0.18
        tz = math.sin(ang) * 0.18
        add_box(f"{name}_Tooth_{k}", (0.14, 0.88, 0.08), (tx, 0, tz), "Mat_Steel", roller, rot=(0, -ang, 0))
    return roller


def build_corn_grinder():
    clear_scene()
    root = bpy.data.objects.new("CornGrinder", None)
    bpy.context.collection.objects.link(root)

    # Base robusta con franja amarilla
    add_box("BasePlinth", (1.42, 1.24, 0.20), (0, 0, 0.10), "Mat_DarkMetal", root)
    add_box("HazardBand", (1.46, 1.28, 0.08), (0, 0, 0.22), "Mat_Yellow", root)

    # Cámara abierta de trituración (laterales gruesos dejando ver los rodillos arriba)
    add_box("WallBack", (1.30, 0.22, 0.72), (0, 0.46, 0.60), "Mat_TealBlue", root)
    add_box("WallFront", (1.30, 0.20, 0.54), (0, -0.46, 0.51), "Mat_TealBlue", root)
    add_box("WallLeft", (0.20, 1.12, 0.72), (-0.56, 0, 0.60), "Mat_TealDark", root)
    add_box("WallRight", (0.20, 1.12, 0.72), (0.56, 0, 0.60), "Mat_TealDark", root)

    # Rodillos dentados contrarrotativos (visibles desde arriba y en ángulo isométrico!)
    build_toothed_roller("RollerL", (-0.21, 0.0, 0.90), root)
    build_toothed_roller("RollerR", (0.21, 0.0, 0.90), root)

    # Tolva embudo ancha arriba (4 faldones inclinados dejando el hueco abierto al centro)
    add_box("HopperN", (1.38, 0.10, 0.48), (0, 0.62, 1.22), "Mat_Yellow", root, rot=(-0.42, 0, 0))
    add_box("HopperS", (1.38, 0.10, 0.48), (0, -0.62, 1.22), "Mat_Yellow", root, rot=(0.42, 0, 0))
    add_box("HopperW", (0.10, 1.24, 0.48), (-0.70, 0, 1.22), "Mat_Yellow", root, rot=(0, -0.42, 0))
    add_box("HopperE", (0.10, 1.24, 0.48), (0.70, 0, 1.22), "Mat_Yellow", root, rot=(0, 0.42, 0))

    # Mazorcas brincando dentro de la tolva (nodo HopperCorn animado)
    corn_grp = bpy.data.objects.new("HopperCorn", None)
    corn_grp.location = (0, 0, 1.12)
    bpy.context.collection.objects.link(corn_grp)
    corn_grp.parent = root
    for idx, (cx, cy, cz, rz) in enumerate([
        (-0.22, -0.18, 0.04, 0.4),
        (0.20, 0.14, 0.06, -0.5),
        (0.0, -0.04, 0.14, 1.1),
    ]):
        add_sphere(f"HopperCob_{idx}", 0.12, (cx, cy, cz), "Mat_CornGold", corn_grp, scale=(1.55, 0.72, 0.72), rot=(0.2, 0.15, rz), segs=8)

    # Engranaje/volante lateral animado (nodo CrankGear)
    gear = bpy.data.objects.new("CrankGear", None)
    gear.location = (0.76, -0.12, 0.68)
    bpy.context.collection.objects.link(gear)
    gear.parent = root
    add_cyl("GearDisc", 0.28, 0.28, 0.09, (0, 0, 0), "Mat_Yellow", gear, rot=(0, math.pi * 0.5, 0), segs=12)
    add_cyl("GearHub", 0.10, 0.10, 0.14, (0, 0, 0), "Mat_DarkMetal", gear, rot=(0, math.pi * 0.5, 0), segs=8)
    for s in range(6):
        ang = s * (math.pi * 2.0 / 6.0)
        sy = math.cos(ang) * 0.29
        sz = math.sin(ang) * 0.29
        add_box(f"GearTooth_{s}", (0.09, 0.10, 0.08), (0, sy, sz), "Mat_Steel", gear, rot=(ang, 0, 0))

    # Boquilla frontal por donde sale la masa molida
    add_box("Chute", (0.56, 0.34, 0.26), (0, -0.66, 0.40), "Mat_Steel", root, rot=(0.25, 0, 0))
    add_sphere("MasaSpill", 0.18, (0, -0.78, 0.32), "Mat_Dough", root, scale=(1.2, 0.8, 0.6), segs=8)

    out_path = os.path.join(OUT_DIR, "corn_grinder.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported {out_path}")


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    build_corn_grinder()

