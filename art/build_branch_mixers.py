import bpy, math, os
from mathutils import Vector

OUT_DIR = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models"
os.makedirs(OUT_DIR, exist_ok=True)

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name, rgba, rough=0.65, metallic=0.0, emission=None, emission_strength=0.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m

def add_bevel(obj, width=0.04, segs=2):
    mod = obj.modifiers.new(name="Bevel", type='BEVEL')
    mod.width = width
    mod.segments = segs
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)

def mk_box(name, size, loc, mat, rot=(0,0,0), bevel=0.0, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0.0:
        add_bevel(o, bevel, 2)
    o.data.materials.append(mat)
    if parent:
        o.parent = parent
    return o

def mk_cyl(name, r, h, loc, mat, segs=16, rot=(0,0,0), parent=None, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r, radius2=r2, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    if parent:
        o.parent = parent
    return o

def mk_sphere(name, r, loc, mat, segs=10, rings=7, scale=(1,1,1), rot=(0,0,0), parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(mat)
    if parent:
        o.parent = parent
    return o

def mk_torus(name, maj_r, min_r, loc, mat, rot=(0,0,0), maj_seg=18, min_seg=8, parent=None):
    bpy.ops.mesh.primitive_torus_add(major_radius=maj_r, minor_radius=min_r, major_segments=maj_seg, minor_segments=min_seg, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    if parent:
        o.parent = parent
    return o

def mk_empty(name, loc=(0,0,0)):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    bpy.context.collection.objects.link(e)
    return e

def export_glb(path):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    print("EXPORTED:", path, "bytes:", os.path.getsize(path))

# ---------------------------------------------------------
# 1. STRAWBERRY JUICER (Exprimidor de fresas)
# ---------------------------------------------------------
clear_scene()
m_pink   = make_mat("Mat_CoralPink",  (0.95, 0.42, 0.48, 1.0), 0.72)
m_pdark  = make_mat("Mat_CoralDark",  (0.76, 0.22, 0.30, 1.0), 0.76)
m_plight = make_mat("Mat_CoralLight", (0.99, 0.68, 0.72, 1.0), 0.68)
m_steel  = make_mat("Mat_Steel",      (0.72, 0.76, 0.80, 1.0), 0.34, 0.55)
m_glass  = make_mat("Mat_GlassHop",   (0.78, 0.92, 0.98, 1.0), 0.20, 0.05)
m_berry  = make_mat("Mat_BerryRed",   (0.92, 0.14, 0.24, 1.0), 0.52)
m_leaf   = make_mat("Mat_LeafGreen",  (0.24, 0.68, 0.28, 1.0), 0.76)
m_pulp   = make_mat("Mat_PulpDrop",   (0.98, 0.48, 0.62, 1.0), 0.40)

# 4 stubby feet
for fx in (-0.48, 0.48):
    for fy in (-0.42, 0.42):
        mk_cyl("Foot", 0.12, 0.12, (fx, fy, 0.06), m_pdark, 10)

# Main chunky rounded body + base plate
mk_box("BasePlate", (1.22, 1.06, 0.16), (0.0, 0.0, 0.18), m_pdark, bevel=0.05)
mk_box("BodyShell", (1.10, 0.96, 1.02), (0.0, 0.0, 0.70), m_pink, bevel=0.10)
mk_box("TopCap",    (1.06, 0.92, 0.12), (0.0, 0.0, 1.22), m_plight, bevel=0.04)

# Recessed front frame & steel press cylinder
mk_box("PressFrame", (0.74, 0.16, 0.48), (0.0, -0.44, 0.82), m_pdark, bevel=0.03)
press_grp = mk_empty("RollerPress", (0.0, -0.48, 0.84))
mk_cyl("PressDrum", 0.15, 0.58, (0.0, 0.0, 0.0), m_steel, 14, rot=(0, math.pi*0.5, 0), parent=press_grp)
mk_box("PressBar", (0.60, 0.04, 0.06), (0.0, -0.14, 0.0), m_plight, parent=press_grp)

# Front switch panel
mk_box("SwitchPlate", (0.34, 0.08, 0.18), (-0.18, -0.50, 0.42), m_plight, bevel=0.02)
mk_box("SwitchBtnL", (0.08, 0.06, 0.10), (-0.26, -0.54, 0.42), m_pdark, bevel=0.01)
mk_box("SwitchBtnR", (0.08, 0.06, 0.10), (-0.10, -0.54, 0.42), m_leaf, bevel=0.01)

# Left stainless steel input tray
mk_box("InputTray", (0.52, 0.56, 0.08), (-0.78, 0.0, 0.54), m_steel, bevel=0.02)
mk_box("InputRimF", (0.52, 0.06, 0.14), (-0.78, -0.25, 0.59), m_steel, bevel=0.01)
mk_box("InputRimB", (0.52, 0.06, 0.14), (-0.78,  0.25, 0.59), m_steel, bevel=0.01)
mk_box("InputRimL", (0.06, 0.56, 0.14), (-1.01,  0.0,  0.59), m_steel, bevel=0.01)

# Curved front-right pulp spout & animated hanging drop
mk_cyl("SpoutBase", 0.11, 0.14, (0.28, -0.50, 0.44), m_plight, 12, rot=(math.pi*0.5, 0, 0))
mk_cyl("SpoutNozzle", 0.075, 0.24, (0.28, -0.62, 0.34), m_pink, 10, rot=(0.45, 0, 0))
mk_sphere("PulpDrop", 0.06, (0.28, -0.66, 0.16), m_pulp, 8, 6, scale=(0.9, 0.9, 1.35))

# Side crank wheel (rotates around X!)
crank = mk_empty("CrankWheel", (0.64, 0.0, 0.86))
mk_cyl("CrankAxle", 0.06, 0.22, (-0.04, 0.0, 0.0), m_steel, 10, rot=(0, math.pi*0.5, 0), parent=crank)
mk_torus("CrankRim", 0.30, 0.045, (0.08, 0.0, 0.0), m_plight, rot=(0, math.pi*0.5, 0), maj_seg=16, min_seg=7, parent=crank)
for i in range(4):
    ang = i * (math.pi * 0.5)
    mk_cyl(f"Spoke_{i}", 0.032, 0.56, (0.08, 0.0, 0.0), m_pink, 8, rot=(ang, 0, 0), parent=crank)
mk_cyl("CrankKnob", 0.048, 0.18, (0.18, 0.24, 0.0), m_pdark, 8, rot=(0, math.pi*0.5, 0), parent=crank)

# Flared hopper cup + plump strawberries inside
mk_cyl("HopperCollar", 0.30, 0.14, (0.0, 0.0, 1.32), m_steel, 14)
mk_cyl("HopperCup", 0.28, 0.42, (0.0, 0.0, 1.56), m_glass, 14, r2=0.48)
mk_torus("HopperRim", 0.48, 0.035, (0.0, 0.0, 1.77), m_steel, maj_seg=16, min_seg=6)

berries = mk_empty("HopperBerries", (0.0, 0.0, 1.62))
berry_spots = [
    (-0.18, -0.10, 0.04), (0.18, -0.08, 0.06), (0.0, 0.16, 0.05),
    (0.0, -0.02, 0.22), (-0.16, 0.12, 0.18), (0.17, 0.11, 0.16),
]
for idx, bp in enumerate(berry_spots):
    mk_sphere(f"Berry_{idx}", 0.12, bp, m_berry, 8, 6, scale=(0.95, 0.95, 1.18), parent=berries)
    mk_cyl(f"BerryCap_{idx}", 0.09, 0.05, (bp[0], bp[1], bp[2]+0.12), m_leaf, 6, r2=0.02, parent=berries)

export_glb(os.path.join(OUT_DIR, "strawberry_juicer.glb"))

# ---------------------------------------------------------
# 2. ROYAL CACAO ROASTER (Tostadora real de cacao)
# ---------------------------------------------------------
clear_scene()
m_navy   = make_mat("Mat_RoyalNavy", (0.13, 0.24, 0.50, 1.0), 0.60, 0.12)
m_ndark  = make_mat("Mat_NavyDark",  (0.08, 0.15, 0.34, 1.0), 0.68, 0.10)
m_gold   = make_mat("Mat_BrassGold", (0.95, 0.75, 0.22, 1.0), 0.30, 0.68)
m_copper = make_mat("Mat_Copper",    (0.80, 0.42, 0.20, 1.0), 0.34, 0.58)
m_steel  = make_mat("Mat_Steel",     (0.68, 0.72, 0.76, 1.0), 0.36, 0.50)
m_fire   = make_mat("Mat_FireGlow",  (1.0, 0.58, 0.14, 1.0), 0.40, 0.0, emission=(1.0, 0.48, 0.08, 1.0), emission_strength=2.2)
m_wood   = make_mat("Mat_TrayWood",  (0.46, 0.28, 0.16, 1.0), 0.80)
m_burlap = make_mat("Mat_Burlap",    (0.76, 0.62, 0.42, 1.0), 0.88)
m_bean   = make_mat("Mat_Roasted",   (0.28, 0.14, 0.07, 1.0), 0.55)
m_pod    = make_mat("Mat_CacaoPod",  (0.68, 0.28, 0.10, 1.0), 0.66)

# Stepped royal pedestal base
mk_box("BaseLower", (1.32, 1.12, 0.14), (0.0, 0.0, 0.07), m_copper, bevel=0.03)
mk_box("BaseUpper", (1.16, 0.96, 0.42), (0.0, 0.0, 0.34), m_navy, bevel=0.05)

# Front control console
mk_box("ConsoleBox", (0.56, 0.30, 0.32), (-0.24, -0.52, 0.32), m_navy, bevel=0.03)
mk_box("ConsoleFace", (0.36, 0.05, 0.16), (-0.24, -0.66, 0.34), m_gold, rot=(0.45, 0, 0), bevel=0.01)
mk_cyl("ConsoleBtn", 0.045, 0.05, (-0.06, -0.66, 0.30), m_copper, 8, rot=(math.pi*0.5, 0, 0))

# Horizontal cylindrical roasting drum (animated X rotation!)
drum = mk_empty("RoasterDrum", (0.0, 0.04, 0.98))
mk_cyl("DrumMain", 0.48, 1.12, (0.0, 0.0, 0.0), m_navy, 18, rot=(0, math.pi*0.5, 0), parent=drum)
for bx in (-0.42, 0.0, 0.42):
    mk_cyl(f"GoldBand_{bx:.1f}", 0.515, 0.11, (bx, 0.0, 0.0), m_gold, 18, rot=(0, math.pi*0.5, 0), parent=drum)

# Arched glowing furnace window facing front (-Y)
mk_box("WindowFrame", (0.52, 0.18, 0.48), (0.28, -0.46, 0.94), m_gold, bevel=0.04)
mk_box("FireGlow", (0.38, 0.12, 0.36), (0.28, -0.51, 0.92), m_fire, bevel=0.02)

# Copper chimney smokestack on top
mk_cyl("ChimneyBase", 0.19, 0.12, (0.0, 0.04, 1.48), m_gold, 14)
mk_cyl("ChimneyPipe", 0.13, 0.46, (0.0, 0.04, 1.72), m_copper, 14)
mk_cyl("ChimneyLip", 0.17, 0.08, (0.0, 0.04, 1.94), m_gold, 14)

# Left cacao input hopper chute with cacao pods
mk_cyl("HopperFunnel", 0.16, 0.30, (-0.82, 0.04, 0.94), m_gold, 8, r2=0.32)
mk_sphere("Pod_0", 0.13, (-0.86, 0.02, 1.12), m_pod, 8, 5, scale=(1.35, 0.72, 0.72), rot=(0, 0.5, 0.2))
mk_sphere("Pod_1", 0.11, (-0.74, 0.08, 1.16), m_gold, 8, 5, scale=(1.3, 0.7, 0.7), rot=(0.2, -0.4, 0.4))

# Right wooden & brass output tray with burlap bean sack
mk_box("OutTray", (0.58, 0.54, 0.09), (0.86, -0.10, 0.46), m_wood, bevel=0.02)
mk_box("OutRimF", (0.58, 0.05, 0.14), (0.86, -0.35, 0.51), m_gold)
mk_box("OutRimB", (0.58, 0.05, 0.14), (0.86,  0.15, 0.51), m_gold)
mk_sphere("BeanSack", 0.20, (0.88, -0.10, 0.68), m_burlap, 10, 7, scale=(0.95, 0.85, 1.15))
mk_sphere("RoastedPile", 0.14, (0.88, -0.10, 0.86), m_bean, 8, 5, scale=(1.0, 0.9, 0.48))

export_glb(os.path.join(OUT_DIR, "cacao_roaster.glb"))
