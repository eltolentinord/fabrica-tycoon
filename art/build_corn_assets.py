import bpy
import math
import os

OUT_DIR = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models"

PALETTE = {
    "Mat_CornGold": (0.98, 0.80, 0.16, 0.72, 0.0),
    "Mat_CornBright": (1.0, 0.87, 0.28, 0.68, 0.0),
    "Mat_LeafGreen": (0.30, 0.68, 0.26, 0.80, 0.0),
    "Mat_LeafLight": (0.44, 0.78, 0.34, 0.78, 0.0),
    "Mat_Soil": (0.36, 0.23, 0.14, 0.95, 0.0),
    "Mat_SoilDark": (0.28, 0.18, 0.11, 0.96, 0.0),
    "Mat_Wood": (0.64, 0.42, 0.24, 0.86, 0.0),
    "Mat_WoodLight": (0.78, 0.56, 0.34, 0.84, 0.0),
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


def add_sphere(name, radius, loc, mat_name, parent=None, scale=(1, 1, 1), rot=(0, 0, 0), segs=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=8, radius=radius, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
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


def build_maiz_item():
    clear_scene()
    root = bpy.data.objects.new("Maiz", None)
    bpy.context.collection.objects.link(root)

    # Mazorca dorada chunky horizontal (fácil de apilar en la bandeja del jugador)
    add_sphere("CobBody", 0.16, (0.0, 0.0, 0.11), "Mat_CornGold", root, scale=(1.55, 0.72, 0.72), segs=12)
    # Anillos de granos estilizados
    for ox in (-0.12, -0.02, 0.08):
        add_cyl(f"Ring_{ox}", 0.112, 0.112, 0.035, (ox, 0.0, 0.11), "Mat_CornBright", root, rot=(0, math.pi * 0.5, 0), segs=10)
    # Hojas verdes envolviendo un extremo
    add_sphere("HuskL", 0.12, (-0.16, 0.075, 0.11), "Mat_LeafGreen", root, scale=(1.1, 0.36, 0.55), rot=(0.0, -0.25, -0.35), segs=8)
    add_sphere("HuskR", 0.12, (-0.16, -0.075, 0.11), "Mat_LeafGreen", root, scale=(1.1, 0.36, 0.55), rot=(0.0, -0.25, 0.35), segs=8)
    add_cyl("Stem", 0.032, 0.042, 0.08, (-0.25, 0.0, 0.11), "Mat_LeafLight", root, rot=(0, math.pi * 0.5, 0), segs=8)

    export_glb("maiz.glb")


def build_corn_field():
    clear_scene()
    root = bpy.data.objects.new("CornField", None)
    bpy.context.collection.objects.link(root)

    # Cajón de madera estilo huerto bonito (cabe cómodo en 1.8 x 1.8)
    add_box("BedSoil", (1.62, 1.62, 0.24), (0, 0, 0.12), "Mat_Soil", root)
    add_box("BorderN", (1.78, 0.14, 0.30), (0, 0.84, 0.15), "Mat_Wood", root)
    add_box("BorderS", (1.78, 0.14, 0.30), (0, -0.84, 0.15), "Mat_Wood", root)
    add_box("BorderW", (0.14, 1.56, 0.30), (-0.84, 0, 0.15), "Mat_Wood", root)
    add_box("BorderE", (0.14, 1.56, 0.30), (0.84, 0, 0.15), "Mat_Wood", root)

    # Surcos de tierra oscura
    for ry in (-0.42, 0.02, 0.44):
        add_box(f"Furrow_{ry}", (1.42, 0.24, 0.08), (-0.04, ry, 0.26), "Mat_SoilDark", root)

    # Tallos de maíz animados (nodo CornStalks)
    stalks = bpy.data.objects.new("CornStalks", None)
    stalks.location = (0, 0, 0.24)
    bpy.context.collection.objects.link(stalks)
    stalks.parent = root

    positions = [
        (-0.50, -0.42, 1.25), (-0.08, -0.40, 1.40), (0.34, -0.42, 1.18),
        (-0.48,  0.04, 1.38), (-0.02,  0.02, 1.52), (0.40,  0.04, 1.32),
        (-0.46,  0.46, 1.22), ( 0.00,  0.44, 1.42), (0.42,  0.44, 1.26),
    ]
    for idx, (sx, sy, h) in enumerate(positions):
        add_cyl(f"Stalk_{idx}", 0.055, 0.032, h, (sx, sy, h * 0.5), "Mat_LeafGreen", stalks, segs=8)
        # 2 hojas curvas por tallo
        ang = (idx * 1.1) % math.pi
        add_sphere(f"LeafA_{idx}", 0.16, (sx + math.cos(ang) * 0.16, sy + math.sin(ang) * 0.16, h * 0.55), "Mat_LeafLight", stalks, scale=(1.5, 0.35, 0.22), rot=(0, -0.35, ang), segs=8)
        add_sphere(f"LeafB_{idx}", 0.15, (sx - math.cos(ang) * 0.15, sy - math.sin(ang) * 0.15, h * 0.72), "Mat_LeafGreen", stalks, scale=(1.4, 0.34, 0.20), rot=(0, 0.38, ang), segs=8)
        # Mazorca dorada visible saliendo de cada tallo
        add_sphere(f"Cob_{idx}", 0.10, (sx + 0.10, sy - 0.06, h * 0.58), "Mat_CornGold", stalks, scale=(0.82, 0.82, 1.55), rot=(0.2, 0.35, idx * 0.7), segs=8)
        # Penacho dorado arriba
        add_cyl(f"Tassel_{idx}", 0.06, 0.01, 0.18, (sx, sy, h + 0.08), "Mat_CornBright", stalks, segs=6)

    # Canasta de madera en el frente/esquina llena de mazorcas listas para recoger
    add_cyl("Basket", 0.26, 0.32, 0.34, (0.52, -0.46, 0.39), "Mat_WoodLight", root, segs=10)
    for b_idx, (bx, by, bz) in enumerate([(0.46, -0.48, 0.56), (0.58, -0.43, 0.56), (0.52, -0.52, 0.62)]):
        add_sphere(f"BasketCob_{b_idx}", 0.095, (bx, by, bz), "Mat_CornBright", root, scale=(1.45, 0.78, 0.78), rot=(0.25, 0.3, b_idx * 0.9), segs=8)

    export_glb("corn_field.glb")


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    build_maiz_item()
    build_corn_field()
    print("CORN ASSETS BUILT!")

