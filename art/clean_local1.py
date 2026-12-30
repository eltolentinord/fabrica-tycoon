import bpy, os

SRC = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/world/local_1.glb"
DROP_PREFIXES = (
    "BS_Walls",
    "FA_Facade",
    "FB_Facade",
    "ODA_Props",
    "ODB_Props",
    "Door_Entrance_L",
    "Door_Entrance_R",
    "Door_Exit_L",
    "Col_Counter",
    "Col_Silo",
    "Col_Wall_South",
    "Col_Door_",
)

before_kb = os.path.getsize(SRC) / 1024.0
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)

def tri_count():
    total = 0
    for obj in bpy.data.objects:
        if obj.type == 'MESH':
            deps = bpy.context.evaluated_depsgraph_get()
            ev = obj.evaluated_get(deps)
            mesh = ev.to_mesh()
            mesh.calc_loop_triangles()
            total += len(mesh.loop_triangles)
            ev.to_mesh_clear()
    return total

before_t = tri_count()
removed = []
for obj in list(bpy.data.objects):
    if obj.type == 'MESH' and any(obj.name.startswith(p) for p in DROP_PREFIXES):
        removed.append(obj.name)
        bpy.data.objects.remove(obj, do_unlink=True)

# Clean unused datablocks
for _ in range(3):
    for m in list(bpy.data.meshes):
        if m.users == 0: bpy.data.meshes.remove(m)
    for mat in list(bpy.data.materials):
        if mat.users == 0: bpy.data.materials.remove(mat)
    for img in list(bpy.data.images):
        if img.users == 0: bpy.data.images.remove(img)

after_t = tri_count()
bpy.ops.export_scene.gltf(
    filepath=SRC,
    export_format='GLB',
    export_apply=True,
    export_yup=True,
)
after_kb = os.path.getsize(SRC) / 1024.0
print(f"CLEANED local_1.glb: removed={removed}")
print(f"local_1.glb: tris {before_t} -> {after_t} | KB {before_kb:.1f} -> {after_kb:.1f}")

