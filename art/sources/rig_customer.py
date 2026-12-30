import math
import os
import bpy
import json
from mathutils import Matrix, Vector

# --------------------------------------------------------------------------
# Rig + animaciones del cliente chibi.
# Actions: idle, walk, walk_carry, happy (30 fps, fake user).
# --------------------------------------------------------------------------

BLEND = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models/customer.blend"
GLB = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models/customer.glb"
PREVIEW_DIR = "/home/cesardev/.cache/fabrica_previews"


def get_mesh():
    mesh = bpy.data.objects.get("CustomerCharacter")
    if mesh is None:
        for o in bpy.data.objects:
            if o.type == 'MESH':
                mesh = o
                break
    return mesh


def enter_mode(obj, mode):
    """Cambia de modo con override de contexto (open_mainfile deja el contexto sucio)."""
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.context.view_layer.update()
    try:
        bpy.ops.object.mode_set(mode=mode)
        return
    except RuntimeError:
        pass
    with bpy.context.temp_override(object=obj, active_object=obj,
                                   selected_objects=[obj], selected_editable_objects=[obj]):
        bpy.ops.object.mode_set(mode=mode)


def build_rig(mesh):
    # Limpiar rigs previos
    for o in [o for o in bpy.data.objects if o.type == 'ARMATURE']:
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(mesh.modifiers):
        if m.type == 'ARMATURE':
            mesh.modifiers.remove(m)
    mesh.vertex_groups.clear()

    arm_data = bpy.data.armatures.new("CustomerRig")
    arm = bpy.data.objects.new("CustomerRig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    enter_mode(arm, 'EDIT')

    def B(name, head, tail, parent=None, connect=False):
        eb = arm_data.edit_bones.new(name)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        if parent is not None:
            eb.parent = arm_data.edit_bones[parent]
            eb.use_connect = connect
        return eb

    B('hips',  (0, 0, 0.500), (0, 0, 0.565))
    B('spine', (0, 0, 0.565), (0, 0, 0.675), 'hips', True)
    B('chest', (0, 0, 0.675), (0, 0, 0.830), 'spine', True)
    B('neck',  (0, 0, 0.830), (0, 0, 0.895), 'chest', True)
    B('head',  (0, 0, 0.895), (0, 0, 1.280), 'neck', True)
    for s, sx in (('L', 1), ('R', -1)):
        B('upper_arm.' + s, (sx * 0.205, 0, 0.828), (sx * 0.262, 0, 0.712), 'chest', False)
        B('forearm.' + s,   (sx * 0.262, 0, 0.712), (sx * 0.312, 0, 0.596), 'upper_arm.' + s, True)
        B('hand.' + s,      (sx * 0.312, 0, 0.596), (sx * 0.348, 0, 0.522), 'forearm.' + s, True)
        B('thigh.' + s,     (sx * 0.093, 0, 0.500), (sx * 0.093, 0, 0.305), 'hips', False)
        B('shin.' + s,      (sx * 0.093, 0, 0.305), (sx * 0.093, 0, 0.135), 'thigh.' + s, True)
        B('foot.' + s,      (sx * 0.093, 0, 0.135), (sx * 0.093, -0.180, 0.060), 'shin.' + s, True)
    enter_mode(arm, 'OBJECT')

    # ---------------- Pesos por islas ----------------
    me = mesh.data
    adj = [[] for _ in range(len(me.vertices))]
    for e in me.edges:
        a, b = e.vertices
        adj[a].append(b)
        adj[b].append(a)
    seen = [False] * len(me.vertices)
    islands = []
    for i in range(len(me.vertices)):
        if seen[i]:
            continue
        stack = [i]
        seen[i] = True
        comp = []
        while stack:
            v = stack.pop()
            comp.append(v)
            for n in adj[v]:
                if not seen[n]:
                    seen[n] = True
                    stack.append(n)
        islands.append(comp)

    def clamp01(x):
        return max(0.0, min(1.0, x))

    def classify(cen):
        x, y, z = cen
        ax = abs(x)
        side = 'L' if x >= 0 else 'R'
        if z >= 0.95:
            return ('head', side)
        if ax > 0.19 and 0.50 < z < 0.90:
            return ('arm', side)
        if z < 0.16:
            return ('foot', side)
        if z < 0.56 and ax > 0.035:
            return ('leg', side)
        return ('torso', side)

    def lerp2(a, b, t):
        return {a: 1.0 - t, b: t}

    def weights_for(kind, side, co):
        z = co.z
        if kind == 'head':
            return {'head': 1.0}
        if kind == 'arm':
            u, f, h = 'upper_arm.' + side, 'forearm.' + side, 'hand.' + side
            if z >= 0.860:
                return {'chest': 1.0}
            if z >= 0.790:
                return lerp2(u, 'chest', clamp01((z - 0.790) / 0.070))
            if z >= 0.665:
                return lerp2(f, u, clamp01((z - 0.665) / 0.125))
            if z >= 0.545:
                return lerp2(h, f, clamp01((z - 0.545) / 0.120))
            return {h: 1.0}
        if kind == 'foot':
            sh = 'shin.' + side
            t = clamp01((z - 0.100) / 0.060)
            return lerp2('foot.' + side, sh, t * 0.5)
        if kind == 'leg':
            th, sh, ft = 'thigh.' + side, 'shin.' + side, 'foot.' + side
            if z >= 0.520:
                return {'hips': 1.0}
            if z >= 0.420:
                return lerp2(th, 'hips', clamp01((z - 0.420) / 0.100))
            if z >= 0.240:
                return lerp2(sh, th, clamp01((z - 0.240) / 0.180))
            if z >= 0.100:
                return lerp2(ft, sh, clamp01((z - 0.100) / 0.140))
            return {ft: 1.0}
        # torso
        if z <= 0.520:
            return {'hips': 1.0}
        if z <= 0.620:
            return lerp2('hips', 'spine', (z - 0.520) / 0.100)
        if z <= 0.780:
            return lerp2('spine', 'chest', (z - 0.620) / 0.160)
        if z <= 0.885:
            return lerp2('chest', 'neck', (z - 0.780) / 0.105)
        return {'neck': 1.0}

    groups = {b.name: mesh.vertex_groups.new(name=b.name) for b in arm_data.bones}
    counts = {n: 0 for n in groups}
    for comp in islands:
        cos = [me.vertices[i].co for i in comp]
        cen = sum(cos, Vector()) / len(cos)
        kind, side = classify(cen)
        for i in comp:
            w = weights_for(kind, side, me.vertices[i].co)
            tot = sum(w.values())
            if tot <= 0:
                continue
            for n, val in w.items():
                if val > 1e-4:
                    groups[n].add([i], val / tot, 'REPLACE')
                    counts[n] += 1

    mod = mesh.modifiers.new('Armature', 'ARMATURE')
    mod.object = arm
    mesh.parent = arm
    mesh.matrix_parent_inverse = arm.matrix_world.inverted()
    arm.show_in_front = True
    for pb in arm.pose.bones:
        pb.rotation_mode = 'QUATERNION'

    print('ISLANDS:', len(islands))
    print('COUNTS:' + json.dumps(counts))
    return arm


# --------------------------------------------------------------------------
# Helpers de pose
# --------------------------------------------------------------------------

ARM = None


def set_rot(pb, x=0.0, y=0.0, z=0.0):
    R = (Matrix.Rotation(math.radians(z), 3, 'Z') @
         Matrix.Rotation(math.radians(y), 3, 'Y') @
         Matrix.Rotation(math.radians(x), 3, 'X'))
    Bm = pb.bone.matrix_local.to_3x3()
    L = Bm.inverted() @ R @ Bm
    pb.rotation_mode = 'QUATERNION'
    pb.rotation_quaternion = L.to_quaternion()


def set_loc(pb, v):
    Bm = pb.bone.matrix_local.to_3x3()
    pb.location = Bm.inverted() @ Vector(v)


def apply_pose(pose):
    for pb in ARM.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
        pb.scale = (1, 1, 1)
    for name, p in pose.items():
        pb = ARM.pose.bones[name]
        if 'r' in p:
            set_rot(pb, *p['r'])
        if 'l' in p:
            set_loc(pb, p['l'])
        if 's' in p:
            pb.scale = p['s']
    bpy.context.view_layer.update()


def P(hips_l=(0, 0, 0), hips_s=(1, 1, 1), hips_r=(0, 0, 0),
      spine=(0, 0, 0), chest=(0, 0, 0), chest_s=(1, 1, 1), neck=(0, 0, 0), head=(0, 0, 0),
      armL=(0, 0, 0), armR=(0, 0, 0), foreL=(0, 0, 0), foreR=(0, 0, 0),
      handL=(0, 0, 0), handR=(0, 0, 0),
      thighL=(0, 0, 0), shinL=(0, 0, 0), footL=(0, 0, 0),
      thighR=(0, 0, 0), shinR=(0, 0, 0), footR=(0, 0, 0)):
    return {
        'hips': {'l': hips_l, 's': hips_s, 'r': hips_r},
        'spine': {'r': spine},
        'chest': {'r': chest, 's': chest_s},
        'neck': {'r': neck},
        'head': {'r': head},
        'upper_arm.L': {'r': armL}, 'upper_arm.R': {'r': armR},
        'forearm.L': {'r': foreL}, 'forearm.R': {'r': foreR},
        'hand.L': {'r': handL}, 'hand.R': {'r': handR},
        'thigh.L': {'r': thighL}, 'shin.L': {'r': shinL}, 'foot.L': {'r': footL},
        'thigh.R': {'r': thighR}, 'shin.R': {'r': shinR}, 'foot.R': {'r': footR},
    }


_FIRST = {}
_LAST = {}


def key_pose(frame, pose):
    apply_pose(pose)
    for bone in pose:
        pb = ARM.pose.bones[bone]
        if bone not in _FIRST:
            _FIRST[bone] = (tuple(pb.rotation_quaternion), tuple(pb.location), tuple(pb.scale))
        _LAST[bone] = frame
        pb.keyframe_insert('rotation_quaternion', frame=frame, group=bone)
        pb.keyframe_insert('location', frame=frame, group=bone)
        pb.keyframe_insert('scale', frame=frame, group=bone)


def iter_fcurves(act):
    if hasattr(act, 'layers') and len(act.layers) > 0:
        for layer in act.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for fc in bag.fcurves:
                        yield fc
    else:
        for fc in act.fcurves:
            yield fc


def new_action(name):
    ad = ARM.animation_data_create()
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    ad.action = act
    try:
        if len(act.slots) == 0:
            act.slots.new(id_type='OBJECT', name=ARM.name)
        ad.action_slot = act.slots[0]
    except Exception:
        pass
    return act


def finish_action(act, end, loop):
    for bone, last in _LAST.items():
        if loop and last != end:
            pb = ARM.pose.bones[bone]
            q, l, s = _FIRST[bone]
            pb.rotation_quaternion = q
            pb.location = l
            pb.scale = s
            pb.keyframe_insert('rotation_quaternion', frame=end, group=bone)
            pb.keyframe_insert('location', frame=end, group=bone)
            pb.keyframe_insert('scale', frame=end, group=bone)
    act.use_frame_range = True
    act.frame_start = 1
    act.frame_end = end
    act.use_cyclic = loop
    for fc in iter_fcurves(act):
        for kp in fc.keyframe_points:
            kp.interpolation = 'BEZIER'
            kp.handle_left_type = 'AUTO_CLAMPED'
            kp.handle_right_type = 'AUTO_CLAMPED'


def start_anim():
    _FIRST.clear()
    _LAST.clear()


# --------------------------------------------------------------------------
# Animaciones
# --------------------------------------------------------------------------

def build_animations():
    for name in ['idle', 'walk', 'walk_carry', 'happy']:
        if name in bpy.data.actions:
            bpy.data.actions.remove(bpy.data.actions[name])

    log = []

    # ---------------- IDLE (2 s, 61 f, bucle) ----------------
    start_anim()
    act = new_action('idle')
    key_pose(1, P())
    key_pose(16, P(hips_l=(0, 0, 0.008), spine=(1.5, 0, 0), chest=(2, 0, 0), chest_s=(1.02, 1.02, 1.02),
                   head=(-1.5, 0, 0), armL=(-2, 0, -2), armR=(-2, 0, 2),
                   foreL=(-4, 0, 0), foreR=(-4, 0, 0)))
    key_pose(31, P(hips_l=(0, 0, -0.004), spine=(-0.5, 0, 0), chest=(-1, 0, 0), chest_s=(0.99, 0.99, 0.99),
                   head=(1.5, 0, 3), armL=(1, 0, 1), armR=(1, 0, -1)))
    key_pose(46, P(hips_l=(0, 0, 0.005), spine=(1, 0, 1), chest=(1, 0, 1), chest_s=(1.015, 1.015, 1.015),
                   head=(-1, 0, -11), armL=(-1, 0, -1), armR=(-1, 0, 1),
                   foreL=(-2, 0, 0), foreR=(-2, 0, 0)))
    finish_action(act, 61, True)
    log.append(('idle', 61))

    # ---------------- WALK (0.8 s, 25 f, bucle) ----------------
    def walk_pose(hz, hs, tL, sL, fL, tR, sR, fR, aL, aR, twist, nod=0):
        return P(
            hips_l=(0, 0, hz), hips_s=hs, hips_r=(0, 0, twist),
            spine=(5, 0, -twist * 0.5), chest=(3, 0, -twist * 0.5),
            head=(-5 + nod, 0, twist * 0.35),
            armL=(aL, 0, 0), armR=(aR, 0, 0),
            foreL=(-6 - max(0.0, -aL) * 0.6, 0, 0), foreR=(-6 - max(0.0, -aR) * 0.6, 0, 0),
            thighL=(tL, 0, 0), shinL=(sL, 0, 0), footL=(fL, 0, 0),
            thighR=(tR, 0, 0), shinR=(sR, 0, 0), footR=(fR, 0, 0),
        )

    start_anim()
    act = new_action('walk')
    key_pose(1,  walk_pose(0.000,  (1.00, 1.00, 1.00), -26, 6, 6, 22, 14, -9, 18, -18, -5, 0))
    key_pose(4,  walk_pose(-0.028, (1.04, 0.95, 1.04), -18, 14, 0, 27, 32, -15, 13, -13, -3, -2))
    key_pose(7,  walk_pose(0.010,  (0.99, 1.02, 0.99), -3, 5, -5, -6, 38, 5, 4, -4, 0, 0))
    key_pose(10, walk_pose(0.035,  (0.98, 1.05, 0.98), 13, 6, -11, -19, 24, 11, -9, 9, 3, 2))
    key_pose(13, walk_pose(0.000,  (1.00, 1.00, 1.00), 22, 14, -9, -26, 6, 6, -18, 18, 5, 0))
    key_pose(16, walk_pose(-0.028, (1.04, 0.95, 1.04), 27, 32, -15, -18, 14, 0, -13, 13, 3, -2))
    key_pose(19, walk_pose(0.010,  (0.99, 1.02, 0.99), -6, 38, 5, -3, 5, -5, -4, 4, 0, 0))
    key_pose(22, walk_pose(0.035,  (0.98, 1.05, 0.98), -19, 24, 11, 13, 6, -11, 9, -9, -3, 2))
    finish_action(act, 25, True)
    log.append(('walk', 25))

    # ---------------- WALK_CARRY (0.9 s, 28 f, bucle) ----------------
    def carry_arms(extra=0.0, spread=0.0):
        return dict(
            armL=(-20 - extra, 0, -50), armR=(-20 - extra, 0, 50),
            foreL=(-55, 0, 0), foreR=(-55, 0, 0),
            handL=(-6, 0, 0), handR=(-6, 0, 0),
        )

    def carry_pose(hz, hs, tL, sL, fL, tR, sR, fR, bob, twist):
        kw = carry_arms(extra=bob)
        kw.update(dict(
            hips_l=(0, 0, hz), hips_s=hs, hips_r=(0, 0, twist),
            spine=(-5, 0, -twist * 0.5), chest=(-3, 0, -twist * 0.5),
            head=(7 + bob, 0, twist * 0.3),
            thighL=(tL, 0, 0), shinL=(sL, 0, 0), footL=(fL, 0, 0),
            thighR=(tR, 0, 0), shinR=(sR, 0, 0), footR=(fR, 0, 0),
        ))
        return P(**kw)

    start_anim()
    act = new_action('walk_carry')
    key_pose(1,  carry_pose(0.000,  (1.00, 1.00, 1.00), -14, 5, 4, 12, 10, -6, 0, -3))
    key_pose(5,  carry_pose(-0.032, (1.05, 0.93, 1.05), -9, 10, 0, 16, 24, -11, 2, -1))
    key_pose(10, carry_pose(0.008,  (0.99, 1.02, 0.99), -2, 4, -3, -3, 27, 3, -1, 0))
    key_pose(14, carry_pose(0.024,  (0.98, 1.03, 0.98), 8, 5, -7, -11, 17, 7, 1, 2))
    key_pose(15, carry_pose(0.000,  (1.00, 1.00, 1.00), 12, 10, -6, -14, 5, 4, 0, 3))
    key_pose(19, carry_pose(-0.032, (1.05, 0.93, 1.05), 16, 24, -11, -9, 10, 0, 2, 1))
    key_pose(24, carry_pose(0.008,  (0.99, 1.02, 0.99), -3, 27, 3, -2, 4, -3, -1, 0))
    key_pose(27, carry_pose(0.024,  (0.98, 1.03, 0.98), -11, 17, 7, 8, 5, -7, 1, -3))
    finish_action(act, 28, True)
    log.append(('walk_carry', 28))

    # ---------------- HAPPY (1 s, 31 f, una vez) ----------------
    start_anim()
    act = new_action('happy')
    key_pose(1, P())
    key_pose(5, P(hips_l=(0, 0, -0.055), hips_s=(1.06, 0.93, 1.06), spine=(8, 0, 0), chest=(6, 0, 0),
                  head=(0, 0, 0), armL=(12, 0, 0), armR=(12, 0, 0),
                  foreL=(-8, 0, 0), foreR=(-8, 0, 0),
                  thighL=(-18, 0, 0), shinL=(26, 0, 0), footL=(-6, 0, 0),
                  thighR=(-18, 0, 0), shinR=(26, 0, 0), footR=(-6, 0, 0)))
    key_pose(10, P(hips_l=(0, 0, 0.155), hips_s=(0.94, 1.08, 0.94), spine=(-3, 0, 0), chest=(-2, 0, 0),
                   head=(-6, 0, 0), armL=(-12, -108, 0), armR=(-12, 108, 0),
                   foreL=(-12, 0, 0), foreR=(-12, 0, 0),
                   thighL=(-20, 0, 0), shinL=(38, 0, 0), footL=(12, 0, 0),
                   thighR=(-20, 0, 0), shinR=(38, 0, 0), footR=(12, 0, 0)))
    key_pose(14, P(hips_l=(0, 0, 0.195), hips_s=(0.96, 1.05, 0.96), head=(-4, 0, 0),
                   armL=(-8, -116, 0), armR=(-8, 116, 0),
                   thighL=(-28, 0, 0), shinL=(46, 0, 0), footL=(14, 0, 0),
                   thighR=(-28, 0, 0), shinR=(46, 0, 0), footR=(14, 0, 0)))
    key_pose(18, P(hips_l=(0, 0, -0.060), hips_s=(1.09, 0.90, 1.09), spine=(6, 0, 0), chest=(4, 0, 0),
                   head=(-5, 0, 0), armL=(10, 0, -16), armR=(10, 0, 16),
                   foreL=(-14, 0, 0), foreR=(-14, 0, 0),
                   thighL=(-30, 0, 0), shinL=(40, 0, 0), footL=(-8, 0, 0),
                   thighR=(-30, 0, 0), shinR=(40, 0, 0), footR=(-8, 0, 0)))
    key_pose(22, P(hips_l=(0, 0, 0.020), hips_s=(0.99, 1.02, 0.99), spine=(-1, 0, 0),
                   head=(-2, 0, 0), armL=(4, -8, 0), armR=(4, 8, 0),
                   thighL=(-4, 0, 0), shinL=(6, 0, 0),
                   thighR=(-4, 0, 0), shinR=(6, 0, 0)))
    key_pose(26, P(hips_l=(0, 0, -0.006), hips_s=(1.01, 0.99, 1.01), chest=(1, 0, 0)))
    key_pose(31, P())
    finish_action(act, 31, False)
    log.append(('happy', 31))

    return log


def verify_loops():
    loops = ['idle', 'walk', 'walk_carry']
    res = {}
    for name in loops:
        act = bpy.data.actions[name]
        fs, fe = act.frame_range
        worst = 0.0
        for fc in iter_fcurves(act):
            worst = max(worst, abs(fc.evaluate(fs) - fc.evaluate(fe)))
        res[name] = round(worst, 6)
    return res


# --------------------------------------------------------------------------
# Export + previews
# --------------------------------------------------------------------------

def export_all(arm, mesh):
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    if arm.animation_data:
        arm.animation_data.action = None
    bpy.context.scene.render.fps = 30
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    bpy.ops.export_scene.gltf(
        filepath=GLB, export_format='GLB', use_selection=True,
        export_animations=True, export_animation_mode='ACTIONS',
        export_force_sampling=True, export_anim_slide_to_zero=True,
        export_frame_range=False, export_apply=False)


def setup_preview():
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    sc = bpy.context.scene
    ids = [i.identifier for i in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
    eevee = [i for i in ids if 'EEVEE' in i]
    if eevee:
        sc.render.engine = eevee[0]
    elif 'BLENDER_WORKBENCH' in ids:
        sc.render.engine = 'BLENDER_WORKBENCH'
    sc.render.resolution_x = 320
    sc.render.resolution_y = 480
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    try:
        sc.eevee.taa_render_samples = 16
    except Exception:
        pass
    cam = bpy.data.objects.get('TurnCam')
    if cam is None:
        cd = bpy.data.cameras.new('TurnCam')
        cam = bpy.data.objects.new('TurnCam', cd)
        sc.collection.objects.link(cam)
        cd.type = 'ORTHO'
        cd.ortho_scale = 1.72
    sc.camera = cam
    cam.location = (2.6, -2.8, 2.0)
    d = Vector((0, 0, 0.73)) - cam.location
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    cam.data.ortho_scale = 1.72
    return cam


def render_previews(arm):
    setup_preview()
    sc = bpy.context.scene
    ad = arm.animation_data or arm.animation_data_create()
    jobs = [('idle', [1, 16, 31, 46]), ('walk', [1, 7, 13, 19]),
            ('walk_carry', [1, 10, 15, 24]), ('happy', [5, 10, 18, 26])]
    for name, frames in jobs:
        act = bpy.data.actions[name]
        ad.action = act
        try:
            ad.action_slot = act.slots[0]
        except Exception:
            pass
        for f in frames:
            sc.frame_set(f)
            sc.render.filepath = os.path.join(PREVIEW_DIR, f"cust_{name}_{f:03d}.png")
            bpy.ops.render.render(write_still=True)
    print('PREVIEWS_OK')


if __name__ == "__main__":
    # Reconstruir la malla desde su script (evita open_mainfile, que rompe el
    # contexto del MCP y hace fallar operadores como el exportador glTF).
    build_src = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/models/build_customer.py"
    ns = {'__name__': 'customer_builder', '__file__': build_src}
    exec(compile(open(build_src).read(), build_src, 'exec'), ns)
    mesh = ns['build_customer']()

    ARM = build_rig(mesh)
    log = build_animations()
    loops = verify_loops()
    export_all(ARM, mesh)
    print('ANIMS:' + json.dumps(log))
    print('LOOP_DIFF:' + json.dumps(loops))
    print('FAKE_USERS:' + json.dumps({a.name: a.use_fake_user for a in bpy.data.actions}))
    render_previews(ARM)
