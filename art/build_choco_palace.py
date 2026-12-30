import bpy, math, os

OUT_DIR = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/world"
os.makedirs(OUT_DIR, exist_ok=True)

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def hex_lin(r, g, b, a=1.0):
    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), a)

def make_mat(name, rgba, rough=0.68, metallic=0.0, emission=None, emission_strength=0.0):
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

# Convert Godot (X, Y-up, Z-south) -> Blender (X, -Z, Y-up)
def gp(x, y, z):
    return (x, -z, y)

def mk_box(name, gsize, gpos, mat, rot=(0,0,0), bevel=0.0):
    sx, sy, sz = gsize
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=gp(*gpos), rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = (sx, sz, sy)
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0.0:
        mod = o.modifiers.new("Bevel", 'BEVEL')
        mod.width = bevel; mod.segments = 2
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=mod.name)
    o.data.materials.append(mat)
    return o

def mk_cyl(name, r, h, gpos, mat, segs=16, rot=(0,0,0), r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=gp(*gpos), rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r, radius2=r2, depth=h, location=gp(*gpos), rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    return o

def mk_sphere(name, r, gpos, mat, segs=10, rings=6, scale=(1,1,1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=gp(*gpos))
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(mat)
    return o

def export_glb(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, export_apply=True)
    print("EXPORTED:", path)

clear_scene()

# True sRGB-to-Linear royal palette (no washed-out pink or baby blue in Vulkan!)
m_navy = make_mat("mat_royal_navy", hex_lin(0.11, 0.21, 0.44), 0.58)
m_navy_dk = make_mat("mat_royal_navy_dk", hex_lin(0.07, 0.13, 0.29), 0.66)
m_gold = make_mat("mat_royal_gold", hex_lin(0.92, 0.70, 0.16), 0.30, 0.68)
m_marble_c = make_mat("mat_marble_cream", hex_lin(0.94, 0.89, 0.79), 0.54)
m_marble_b = make_mat("mat_marble_beige", hex_lin(0.84, 0.76, 0.62), 0.58)
m_crimson = make_mat("mat_royal_crimson", hex_lin(0.54, 0.06, 0.12), 0.86)
m_win = make_mat("mat_warm_window", hex_lin(1.0, 0.90, 0.62), 0.25, 0.0, hex_lin(1.0, 0.82, 0.44), 0.92)
m_lamp = make_mat("mat_lamp_glow", hex_lin(1.0, 0.92, 0.58), 0.20, 0.0, hex_lin(1.0, 0.80, 0.34), 1.35)
m_stone = make_mat("mat_stone_warm", hex_lin(0.76, 0.69, 0.58), 0.84)
m_rock_dk = make_mat("mat_cocoa_rock", hex_lin(0.32, 0.22, 0.16), 0.90)
m_rock_md = make_mat("mat_cocoa_rock_md", hex_lin(0.45, 0.32, 0.22), 0.86)
m_wood = make_mat("mat_bridge_wood", hex_lin(0.44, 0.24, 0.11), 0.76)
m_bush = make_mat("mat_topiary", hex_lin(0.20, 0.48, 0.22), 0.86)
m_bush_lt = make_mat("mat_topiary_lt", hex_lin(0.32, 0.64, 0.28), 0.82)

# 1. GRAND PALACE MARBLE FLOOR (X: -12.0..+12.8, Z: -10.0..+8.4)
mk_box("PalaceFoundation", (25.4, 0.26, 19.0), (0.4, -0.08, -0.8), m_marble_b)
tile_w = 3.1
tile_d = 3.05
for ix in range(8):
    for iz in range(6):
        cx = -10.45 + ix * tile_w
        cz = -8.42 + iz * tile_d
        mat = m_marble_c if (ix + iz) % 2 == 0 else m_marble_b
        mk_box(f"Tile_{ix}_{iz}", (tile_w - 0.02, 0.06, tile_d - 0.02), (cx, 0.03, cz), mat)

# Grand Deep Velvet Crimson & Burnished Gold Carpet leading north into the Octagonal Apse
mk_box("CarpetGold", (3.0, 0.02, 14.2), (0.0, 0.098, -3.1), m_gold)
mk_box("CarpetCrimson", (2.48, 0.022, 13.9), (0.0, 0.105, -3.1), m_crimson)

# 2. RECESSED OCTAGONAL NORTH APSE (center (0, 0, -9.6), radius 4.2 — distinct heights to prevent Z-fighting!)
apse_cx, apse_cz, apse_r = 0.0, -9.6, 4.2
mk_cyl("ApseBorder", apse_r + 0.16, 0.07, (apse_cx, 0.035, apse_cz), m_gold, 8)
mk_cyl("ApseFloor", apse_r, 0.07, (apse_cx, 0.049, apse_cz), m_marble_c, 8)
for ai in range(5):
    ang = math.radians(180 + ai * 36 + 18)  # North half-ring (-Z)
    ax = apse_cx + math.cos(ang) * apse_r
    az = apse_cz + math.sin(ang) * apse_r
    rot_z = -ang + math.pi * 0.5
    mk_box(f"ApseWall_{ai}", (3.05, 3.6, 0.48), (ax, 1.8, az), m_navy, rot=(0, 0, rot_z))
    mk_box(f"ApseCornice_{ai}", (3.20, 0.30, 0.62), (ax, 3.70, az), m_gold, rot=(0, 0, rot_z))
    mk_cyl(f"ApsePilaster_{ai}", 0.24, 3.75, (apse_cx + math.cos(ang - 0.32) * (apse_r - 0.18), 1.88, apse_cz + math.sin(ang - 0.32) * (apse_r - 0.18)), m_gold, 10)
    if ai in (1, 3):
        wx = apse_cx + math.cos(ang) * (apse_r - 0.26)
        wz = apse_cz + math.sin(ang) * (apse_r - 0.26)
        mk_box(f"ApseWin_{ai}", (1.35, 1.85, 0.12), (wx, 2.05, wz), m_win, rot=(0, 0, rot_z))

# 3. PALACE OUTER WALLS (North flanking apse, East wall, West colonnade wall w/ river arch)
for side, cx in (("L", -8.0), ("R", 8.3)):
    mk_box(f"WallN_{side}", (8.6, 3.45, 0.52), (cx, 1.72, -10.0), m_navy)
    mk_box(f"WallNBase_{side}", (8.8, 0.55, 0.64), (cx, 0.28, -10.0), m_navy_dk)
    mk_box(f"WallNCornice_{side}", (8.9, 0.32, 0.68), (cx, 3.56, -10.0), m_gold)
    mk_box(f"WinNFrame_{side}", (2.4, 2.1, 0.18), (cx, 1.95, -9.68), m_gold, bevel=0.03)
    mk_box(f"WinNGlass_{side}", (2.0, 1.75, 0.20), (cx, 1.95, -9.66), m_win)
    mk_box(f"WinNMullV_{side}", (0.12, 1.78, 0.23), (cx, 1.95, -9.65), m_gold)
    mk_box(f"WinNMullH_{side}", (2.02, 0.12, 0.23), (cx, 1.95, -9.65), m_gold)

mk_box("WallE", (0.52, 3.45, 18.8), (12.6, 1.72, -0.8), m_navy)
mk_box("WallECornice", (0.68, 0.32, 19.0), (12.6, 3.56, -0.8), m_gold)
for wz in (-6.0, -1.0, 4.0):
    mk_cyl(f"PilE_{wz:.0f}", 0.24, 3.65, (12.35, 1.82, wz), m_gold, 10)

# West Colonnade Wall (-12.0) — OPEN triumphal arch for bridge (Z: -4.1..-0.1)
mk_box("WallW_N", (0.52, 3.30, 6.2), (-12.0, 1.65, -7.1), m_navy)
mk_box("WallW_NCornice", (0.68, 0.30, 6.4), (-12.0, 3.42, -7.1), m_gold)
mk_box("WallW_S", (0.52, 1.20, 7.6), (-12.0, 0.60, 4.4), m_navy)
mk_box("WallW_SCap", (0.68, 0.18, 7.8), (-12.0, 1.26, 4.4), m_gold)
for az in (-4.1, -0.1):
    mk_cyl(f"BridgeArchCol_{az:.1f}", 0.34, 3.4, (-12.0, 1.7, az), m_gold, 12)
mk_box("BridgeArchBeam", (0.72, 0.44, 4.8), (-12.0, 3.52, -2.1), m_gold, bevel=0.05)

# Low South Trim & Royal Entrance Pillars
mk_box("WallS_LowL", (14.4, 0.52, 0.48), (-5.0, 0.26, 8.4), m_navy)
mk_box("WallS_LowLCap", (14.6, 0.14, 0.60), (-5.0, 0.56, 8.4), m_gold)
for ex in (2.2, 10.6):
    mk_cyl(f"EntryPillar_{ex:.1f}", 0.28, 1.65, (ex, 0.82, 8.4), m_gold, 12)

for px, pz in ((-12.0, -10.0), (12.6, -10.0), (-12.0, 8.4), (12.6, 8.4)):
    mk_cyl(f"CornerPil_{px:.0f}_{pz:.0f}", 0.36, 3.85, (px, 1.92, pz), m_gold, 12)

# 4. SALÓN REAL LOW ORNATE PLANTERS (NO tall beam obstructing Prensa cacao, clear of COBRAR!)
for px, pz in ((-10.55, 4.15), (-10.55, 7.05), (-1.15, 4.15), (-1.15, 7.05)):
    mk_box(f"Planter_{px:.1f}_{pz:.1f}", (0.78, 0.46, 0.78), (px, 0.26, pz), m_navy, bevel=0.03)
    mk_box(f"PlanterRim_{px:.1f}_{pz:.1f}", (0.86, 0.10, 0.86), (px, 0.52, pz), m_gold)
    mk_sphere(f"Topiary_{px:.1f}_{pz:.1f}", 0.36, (px, 0.90, pz), m_bush, 10, 6)
    mk_sphere(f"TopiaryTop_{px:.1f}_{pz:.1f}", 0.22, (px, 1.24, pz), m_bush_lt, 8, 5)

# 5. ARCHED GOLDEN BRIDGE OVER THE CHOCOLATE RIVER (X: -20.2..-11.8, Z: -2.0)
# Center span elevated to y=1.42 (underside y=1.32) so ImperialBarge sails CLEANLY underneath!
deck_y = 1.42
mk_box("BridgeDeckCenter", (2.8, 0.20, 3.7), (-16.0, deck_y, -2.0), m_wood, bevel=0.03)
# Gentle 25-degree ramps on West (-20.2..-17.35) & East (-14.65..-11.8)
ramp_len = 3.16
ramp_ang = 0.445  # ~25.5 deg
# In Blender Euler Y controls Godot X-Z slope (after gp/export_yup)
mk_box("BridgeRampW", (ramp_len, 0.20, 3.7), (-18.78, 0.68, -2.0), m_wood, rot=(0, -ramp_ang, 0))
mk_box("BridgeRampE", (ramp_len, 0.20, 3.7), (-13.22, 0.68, -2.0), m_wood, rot=(0, ramp_ang, 0))

# Curved gold side trim, posts & glowing lanterns along elevated bridge deck
for bz in (-3.80, -0.20):
    mk_box(f"BridgeTrimC_{bz:.1f}", (2.9, 0.16, 0.22), (-16.0, deck_y + 0.16, bz), m_gold)
    mk_box(f"BridgeRailC_{bz:.1f}", (2.8, 0.09, 0.09), (-16.0, deck_y + 0.72, bz), m_gold)
    mk_box(f"BridgeRailW_{bz:.1f}", (ramp_len, 0.09, 0.09), (-18.78, 0.68 + 0.72, bz), m_gold, rot=(0, -ramp_ang, 0))
    mk_box(f"BridgeRailE_{bz:.1f}", (ramp_len, 0.09, 0.09), (-13.22, 0.68 + 0.72, bz), m_gold, rot=(0, ramp_ang, 0))
    for bx, py in ((-20.1, 0.50), (-17.4, deck_y + 0.42), (-14.6, deck_y + 0.42), (-11.9, 0.50)):
        mk_cyl(f"BrPost_{bx:.0f}_{bz:.1f}", 0.13, 1.05, (bx, py, bz), m_gold, 10)
        mk_cyl(f"BrLamp_{bx:.0f}_{bz:.1f}", 0.15, 0.22, (bx, py + 0.62, bz), m_lamp, 10)

# Twin support piers tucked cleanly beneath flat center deck (-17.4..-14.6), leaving 2.30 m channel for 1.92 m barge!
for px in (-17.35, -14.65):
    for pz in (-3.65, -0.35):
        mk_cyl(f"BrPier_{px:.1f}_{pz:.1f}", 0.20, deck_y - 0.10, (px, (deck_y - 0.10) * 0.5, pz), m_stone, 10)
# Grounded west stone abutment step where the ramp meets the cacao orchard path
mk_box("BridgeAbutmentW", (0.75, 0.26, 4.0), (-20.22, 0.08, -2.0), m_stone)

# 6. RIVER EMBANKMENT WALLS — cleanly OPEN at the bridge (Z: -3.9..-0.1) and barge dock (West Z: 1.3..4.3)!
# East bank: north (-13.8..-4.0) and south (0.0..+8.6)
mk_box("BankEastN", (0.55, 0.60, 9.8), (-13.7, 0.08, -8.9), m_stone)
mk_box("BankEastNCap", (0.72, 0.14, 9.9), (-13.7, 0.40, -8.9), m_gold)
mk_box("BankEastS", (0.55, 0.60, 8.6), (-13.7, 0.08, 4.3), m_stone)
mk_box("BankEastSCap", (0.72, 0.14, 8.7), (-13.7, 0.40, 4.3), m_gold)
# West bank: north (-13.8..-4.0), mid (0.0..1.35), south (4.25..8.6)
mk_box("BankWestN", (0.55, 0.60, 9.8), (-18.3, 0.08, -8.9), m_stone)
mk_box("BankWestNCap", (0.72, 0.14, 9.9), (-18.3, 0.40, -8.9), m_gold)
mk_box("BankWestM", (0.55, 0.60, 1.35), (-18.3, 0.08, 0.68), m_stone)
mk_box("BankWestMCap", (0.72, 0.14, 1.45), (-18.3, 0.40, 0.68), m_gold)
mk_box("BankWestS", (0.55, 0.60, 4.35), (-18.3, 0.08, 6.42), m_stone)
mk_box("BankWestSCap", (0.72, 0.14, 4.45), (-18.3, 0.40, 6.42), m_gold)

# Sculpted Dark Cocoa-Rock Cliff backing the Chocolate Waterfall
mk_box("CliffBase", (6.2, 2.7, 1.8), (-16.0, 1.32, -14.0), m_rock_dk, bevel=0.14)
mk_box("CliffLedgeL", (1.6, 3.2, 2.0), (-18.3, 1.55, -13.6), m_rock_md, bevel=0.16)
mk_box("CliffLedgeR", (1.6, 3.0, 2.0), (-13.7, 1.45, -13.6), m_rock_md, bevel=0.16)
mk_box("CliffCap", (6.6, 0.34, 2.1), (-16.0, 2.82, -14.0), m_bush)
mk_box("CliffTrimGold", (4.4, 0.16, 0.44), (-16.0, 2.74, -13.05), m_gold)

# 7. EXTERIOR SOUTH SIDEWALK & PARKING BORDER
mk_box("PalaceSidewalk", (29.0, 0.08, 3.0), (0.0, 0.03, 9.8), m_marble_c)
mk_box("PalaceCurb", (29.0, 0.16, 0.26), (0.0, 0.08, 11.35), m_gold)

export_glb(os.path.join(OUT_DIR, "choco_palace.glb"))
