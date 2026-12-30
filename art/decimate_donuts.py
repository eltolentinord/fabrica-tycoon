import bpy, os

MODELS_DIR = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models"
TARGETS = [
    ("dona_simple.glb", 0.36),
    ("dona_glaseada.glb", 0.34),
    ("dona_premium.glb", 0.34),
]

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

for fname, ratio in TARGETS:
    path = os.path.join(MODELS_DIR, fname)
    before_kb = os.path.getsize(path) / 1024.0
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    before_t = tri_count()

    for obj in bpy.data.objects:
        if obj.type == 'MESH':
            # Solo reducir mallas grandes (> 80 tris) para no deformar chispas pequeñas
            obj.data.calc_loop_triangles()
            if len(obj.data.loop_triangles) > 80:
                mod = obj.modifiers.new(name="OptDec", type='DECIMATE')
                mod.ratio = ratio
                mod.use_collapse_triangulate = True
                bpy.context.view_layer.objects.active = obj
                bpy.ops.object.modifier_apply(modifier=mod.name)

    after_t = tri_count()
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        export_apply=True,
        export_yup=True,
    )
    after_kb = os.path.getsize(path) / 1024.0
    print(f"{fname}: tris {before_t} -> {after_t} ({100*(after_t-before_t)/max(1,before_t):.1f}%) | KB {before_kb:.1f} -> {after_kb:.1f}")

