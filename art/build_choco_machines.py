import bpy, math, os

OUT_DIR = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models"
os.makedirs(OUT_DIR, exist_ok=True)

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def hex_lin(r, g, b, a=1.0):
    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), a)

def make_mat(name, rgba, rough=0.55, metallic=0.0, emission=None, emission_strength=0.0):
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

def add_bevel(obj, width=0.035, segs=2):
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
    if parent is not None:
        o.parent = parent
    return o

def mk_cyl(name, r, h, loc, mat, segs=16, rot=(0,0,0), r2=None, parent=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r, radius2=r2, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    if parent is not None:
        o.parent = parent
    return o

def mk_torus(name, R, r, loc, mat, rot=(0,0,0), maj=20, min_s=8, parent=None):
    bpy.ops.mesh.primitive_torus_add(major_segments=maj, minor_segments=min_s, major_radius=R, minor_radius=r, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    if parent is not None:
        o.parent = parent
    return o

def mk_sphere(name, r, loc, mat, segs=12, rings=8, scale=(1,1,1), rot=(0,0,0), parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(mat)
    if parent is not None:
        o.parent = parent
    return o

def mk_empty(name, loc=(0,0,0), parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    e.location = loc
    if parent is not None:
        e.parent = parent
    return e

def export_glb(path):
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        export_yup=True,
        export_apply=True,
    )
    print("EXPORTED:", path)

# ===========================================================================
# 1. choco_bar_press.glb  (Walnut & Brass Chocolate Bar Press — replaces oven)
# ===========================================================================
clear_scene()
m_walnut = make_mat("walnut", hex_lin(0.36, 0.20, 0.10), 0.72)
m_walnut_dk = make_mat("walnut_dk", hex_lin(0.22, 0.11, 0.06), 0.78)
m_gold = make_mat("royal_gold", hex_lin(0.92, 0.70, 0.16), 0.28, 0.72)
m_steel = make_mat("steel", hex_lin(0.76, 0.80, 0.84), 0.30, 0.65)
m_choc = make_mat("choc", hex_lin(0.28, 0.13, 0.06), 0.30)
m_cream = make_mat("cream", hex_lin(0.96, 0.92, 0.84), 0.65)
m_dial = make_mat("dial", hex_lin(0.98, 0.88, 0.62), 0.40, 0.1, hex_lin(1.0, 0.82, 0.36), 0.35)

# Plinth & walnut frame
mk_box("BasePlinth", (1.68, 1.32, 0.22), (0, 0, 0.11), m_walnut_dk, bevel=0.04)
mk_box("BaseGoldTrim", (1.74, 1.38, 0.06), (0, 0, 0.22), m_gold, bevel=0.015)
mk_box("MoldBed", (1.04, 0.82, 0.26), (0, 0, 0.37), m_steel, bevel=0.02)
for sx in (-0.30, -0.10, 0.10, 0.30):
    for sy in (-0.18, 0.18):
        mk_box(f"BarCav_{sx:.2f}_{sy:.2f}", (0.17, 0.28, 0.07), (sx, sy, 0.51), m_choc)

# Twin side walnut columns & top beam
for sx in (-0.64, 0.64):
    mk_box(f"Pillar_{sx:.1f}", (0.24, 0.44, 1.30), (sx, 0, 0.86), m_walnut, bevel=0.03)
    mk_box(f"PillarFoot_{sx:.1f}", (0.34, 0.52, 0.20), (sx, 0, 0.34), m_gold, bevel=0.02)
    mk_cyl(f"TopNut_{sx:.1f}", 0.14, 0.14, (sx, 0, 1.68), m_gold, 6)
mk_box("TopBeam", (1.72, 0.48, 0.24), (0, 0, 1.50), m_walnut, bevel=0.035)
mk_box("BeamTrim", (1.76, 0.50, 0.06), (0, 0, 1.38), m_gold)

# Animated vertical press head + central brass screw
press_head = mk_empty("PressHead", (0, 0, 0.96))
mk_box("PressPlate", (0.96, 0.72, 0.16), (0, 0, 0), m_gold, bevel=0.025, parent=press_head)
mk_cyl("PressPiston", 0.13, 0.58, (0, 0, 0.34), m_gold, 14, parent=press_head)
screw = mk_empty("ScrewSpin", (0, 0, 1.62))
mk_cyl("ScrewShaft", 0.14, 0.46, (0, 0, 0.16), m_walnut, 12, parent=screw)
for sz in (0.04, 0.16, 0.28):
    mk_torus(f"ScrewRing_{sz:.2f}", 0.15, 0.03, (0, 0, sz), m_gold, parent=screw)

# Pressure gauge mounted on right pillar
mk_cyl("GaugeStem", 0.05, 0.26, (0.82, -0.04, 1.02), m_gold, 10, rot=(0, math.pi*0.5, 0))
mk_cyl("GaugeBody", 0.20, 0.10, (0.96, -0.04, 1.02), m_gold, 16, rot=(math.pi*0.5, 0, 0))
mk_cyl("GaugeFace", 0.16, 0.12, (0.96, -0.04, 1.02), m_dial, 16, rot=(math.pi*0.5, 0, 0))

# Input chute (left) & output tray w/ foil-wrapped bar (right)
mk_box("InChute", (0.48, 0.58, 0.08), (-0.98, 0, 0.56), m_steel, rot=(0, 0.36, 0))
mk_box("OutTray", (0.58, 0.54, 0.08), (0.98, 0, 0.38), m_gold, bevel=0.02)
mk_box("OutBar", (0.38, 0.24, 0.09), (1.02, 0, 0.47), m_choc, bevel=0.015)
mk_box("OutFoil", (0.16, 0.26, 0.10), (0.92, 0, 0.47), m_steel)

export_glb(os.path.join(OUT_DIR, "choco_bar_press.glb"))

# ===========================================================================
# 2. choco_truffle_wheel.glb  (Cream & Gold Truffle Wheel — replaces glazer)
# ===========================================================================
clear_scene()
m_cream = make_mat("cream", hex_lin(0.95, 0.91, 0.82), 0.56)
m_gold = make_mat("royal_gold", hex_lin(0.93, 0.72, 0.18), 0.26, 0.72)
m_choc = make_mat("choc", hex_lin(0.24, 0.10, 0.04), 0.22)
m_choc_lt = make_mat("choc_lt", hex_lin(0.45, 0.22, 0.09), 0.28)
m_steel = make_mat("steel", hex_lin(0.76, 0.80, 0.84), 0.32, 0.62)
m_glow = make_mat("amber_btn", hex_lin(1.0, 0.72, 0.18), 0.25, 0.1, hex_lin(1.0, 0.65, 0.12), 1.4)

# Round ornate cream & gold basin
mk_cyl("BasinFoot", 0.88, 0.14, (0, 0, 0.07), m_gold, 24)
mk_cyl("BasinBody", 0.84, 0.66, (0, 0, 0.46), m_cream, 24)
mk_torus("BasinRim", 0.84, 0.075, (0, 0, 0.78), m_gold, maj=24, min_s=8)
mk_cyl("ChocoPool", 0.77, 0.08, (0, 0, 0.74), m_choc, 24)

# Front control box with glowing amber button
mk_box("CtrlBox", (0.64, 0.28, 0.42), (0, -0.82, 0.36), m_cream, bevel=0.03)
mk_box("CtrlTrim", (0.68, 0.30, 0.06), (0, -0.82, 0.57), m_gold)
mk_sphere("AmberBtn", 0.09, (0, -0.94, 0.44), m_glow, 10, 6)

# Rear gold wheel bracket
mk_box("WheelSupport", (0.28, 0.42, 0.82), (0, 0.52, 1.02), m_gold, bevel=0.03)

# Animated spoked truffle wheel dipping into molten chocolate!
twheel = mk_empty("TruffleWheel", (0, 0.08, 1.18))
mk_torus("WheelRim", 0.58, 0.075, (0, 0, 0), m_gold, rot=(0, math.pi*0.5, 0), maj=22, min_s=8, parent=twheel)
mk_torus("WheelChoco", 0.58, 0.045, (0, 0, 0), m_choc_lt, rot=(0, math.pi*0.5, 0), maj=20, min_s=6, parent=twheel)
mk_cyl("WheelHub", 0.14, 0.22, (0, 0, 0), m_gold, 14, rot=(0, math.pi*0.5, 0), parent=twheel)
for si in range(6):
    ang = si * (math.pi / 3.0)
    mk_box(f"Spoke_{si}", (0.06, 0.08, 1.12), (0, 0, 0), m_gold, rot=(ang, 0, 0), parent=twheel)

# Glossy falling chocolate stream from wheel hub into pool
mk_cyl("ChocoPour", 0.075, 0.52, (0, -0.14, 0.96), m_choc, 10)
for tx, ty in ((-0.32, -0.22), (0.36, -0.16), (-0.18, 0.26), (0.28, 0.28)):
    mk_sphere(f"PoolTruf_{tx:.2f}", 0.11, (tx, ty, 0.78), m_choc_lt, 10, 6)

# Side trays w/ finished golden foil truffles
mk_box("InTray", (0.48, 0.52, 0.08), (-1.02, 0, 0.62), m_steel)
mk_box("OutTray", (0.56, 0.52, 0.08), (1.02, 0, 0.38), m_steel)
for bx, by in ((0.94, -0.12), (1.12, -0.10), (0.98, 0.10), (1.16, 0.12)):
    mk_sphere(f"GoldTruf_{bx:.2f}_{by:.2f}", 0.095, (bx, by, 0.49), m_gold, 10, 6)

export_glb(os.path.join(OUT_DIR, "choco_truffle_wheel.glb"))

# ===========================================================================
# 3. choco_gift_atelier.glb (Navy & Gold Arch Gantry — replaces decorator)
# ===========================================================================
clear_scene()
m_navy = make_mat("navy", hex_lin(0.11, 0.22, 0.48), 0.50)
m_gold = make_mat("royal_gold", hex_lin(0.94, 0.73, 0.18), 0.26, 0.72)
m_velvet = make_mat("velvet", hex_lin(0.54, 0.06, 0.12), 0.84)
m_steel = make_mat("steel", hex_lin(0.76, 0.80, 0.84), 0.30, 0.65)
m_belt = make_mat("belt", hex_lin(0.16, 0.16, 0.20), 0.85)

# Navy & gold stepped plinth with red velvet packing pillow
mk_box("BasePlinth", (1.68, 1.24, 0.24), (0, 0, 0.12), m_navy, bevel=0.04)
mk_box("BaseTrim", (1.76, 1.32, 0.07), (0, 0, 0.25), m_gold, bevel=0.015)
mk_box("PillowBase", (0.86, 0.72, 0.14), (0, 0, 0.35), m_gold, bevel=0.02)
mk_sphere("VelvetPillow", 0.44, (0, 0, 0.44), m_velvet, 14, 8, scale=(1.05, 0.86, 0.36))

# Grand royal arch gantry framing the pillow
for sx in (-0.64, 0.64):
    mk_box(f"ArchLeg_{sx:.1f}", (0.28, 0.46, 1.18), (sx, 0, 0.84), m_navy, bevel=0.04)
    mk_box(f"ArchTrim_{sx:.1f}", (0.34, 0.50, 0.08), (sx, 0, 0.84), m_gold)
mk_box("ArchTop", (1.58, 0.48, 0.26), (0, 0, 1.48), m_navy, bevel=0.05)
mk_box("ArchCrown", (1.66, 0.52, 0.08), (0, 0, 1.62), m_gold, bevel=0.02)

# Animated golden ribbon spool perched on top of the arch
rspool = mk_empty("RibbonSpool", (0, 0, 1.88))
mk_cyl("SpoolCore", 0.22, 0.38, (0, 0, 0), m_gold, 16, rot=(math.pi*0.5, 0, 0), parent=rspool)
for sy in (-0.21, 0.21):
    mk_cyl(f"SpoolFlange_{sy:.2f}", 0.29, 0.05, (0, sy, 0), m_gold, 16, rot=(math.pi*0.5, 0, 0), parent=rspool)

# Animated articulated brass claw arm dipping toward velvet pillow
claw = mk_empty("ClawArm", (0, 0, 1.32))
mk_cyl("ClawMount", 0.14, 0.18, (0, 0, -0.06), m_gold, 12, parent=claw)
for sx in (-0.22, 0.22):
    mk_box(f"ArmUpper_{sx:.2f}", (0.09, 0.09, 0.34), (sx, 0, -0.22), m_gold, rot=(0, sx*1.1, 0), parent=claw)
    mk_box(f"ArmLower_{sx:.2f}", (0.07, 0.08, 0.28), (sx*0.7, 0, -0.46), m_steel, rot=(0, -sx*1.3, 0), parent=claw)

# Input & output mini belts + finished royal gift box
mk_box("InBelt", (0.56, 0.50, 0.08), (-1.04, 0, 0.42), m_belt)
mk_box("OutBelt", (0.64, 0.50, 0.08), (1.04, 0, 0.36), m_belt)
mk_box("OutBeltTrim", (0.64, 0.56, 0.04), (1.04, 0, 0.32), m_gold)
mk_box("SampleBox", (0.34, 0.30, 0.22), (1.08, 0, 0.51), m_navy, bevel=0.02)
mk_box("SampleRib1", (0.36, 0.07, 0.24), (1.08, 0, 0.51), m_gold)
mk_box("SampleRib2", (0.07, 0.32, 0.24), (1.08, 0, 0.51), m_gold)

export_glb(os.path.join(OUT_DIR, "choco_gift_atelier.glb"))
