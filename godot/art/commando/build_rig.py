"""Build the rigged, low-poly commando from "Body Sketch 02" by westerly (CC BY 4.0,
https://sketchfab.com/3d-models/body-sketch-02-eb00c5f1bb9a4384886a12a18a1daceb). See CREDITS.md.

usage (from the repo root):
  blender -b --factory-startup -P godot/art/commando/build_rig.py -- art-source/body_sketch_02/body_sketch_02.glb godot/art/commando [preview_dir]

What it does to the sculpt:
  * stands it up facing +Y (exports to Godot -Z), scales it to HEIGHT metres, feet on the floor
  * voxel remesh then symmetric collapse decimation to about BODY_TRIS triangles, flat shaded
    (the angular low-poly look of commando-lowpoly-pass01, about the same triangle budget)
  * paints vertex colours: skin, olive fatigues over the shorts and legs, belt, boots, short
    brown hair; adds a low-poly red headband with tails
  * builds a 19-bone humanoid skeleton from landmarks measured on the mesh and skins it
    (bone-heat weights, with a distance-weight fallback)
  * writes 5 juice stages: legs and head identical, shoulders grow into the "shelf" shape,
    traps, chest, lats and arms swell; joints move with the same deformation field so the
    rig stays inside the mesh
Outputs commando_rig_stage{0..4}.glb and commando_rig_meta.json (Godot space: x right,
y up, -z forward).
"""
import bpy, bmesh, sys, os, json, math
import numpy as np
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index('--') + 1:]
SRC, OUT = argv[0], argv[1]
PREVIEW = argv[2] if len(argv) > 2 else None
os.makedirs(OUT, exist_ok=True)

HEIGHT = 1.92        # metres, top of head
BODY_TRIS = 1900     # body budget after decimation (headband adds ~100)
VOXEL = 0.011
STAGES = [0.0, 0.25, 0.5, 0.75, 1.0]

PAL = dict(skin=(0.62, 0.40, 0.28), pants=(0.27, 0.30, 0.20), belt=(0.25, 0.17, 0.10),
           boots=(0.075, 0.065, 0.06), hair=(0.30, 0.13, 0.06), band=(0.72, 0.07, 0.05),
           lips=(0.50, 0.27, 0.20), brow=(0.22, 0.10, 0.05))
FLUSH = (0.72, 0.34, 0.22)   # skin flushes redder as the juice rises


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ import + normalise
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.join()
body = bpy.context.active_object
body.name = 'Commando'
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in list(bpy.data.objects):
    if o != body:
        bpy.data.objects.remove(o)


def verts(o):
    a = np.zeros(len(o.data.vertices) * 3)
    o.data.vertices.foreach_get('co', a)
    return a.reshape(-1, 3)


def set_verts(o, a):
    o.data.vertices.foreach_set('co', a.ravel())
    o.data.update()


P = verts(body)
# source: Z up, faces -Y. Turn to face +Y (glTF/Godot -Z), feet on z=0, scaled to HEIGHT.
P = P * np.array([-1.0, -1.0, 1.0])
h = P[:, 2].max() - P[:, 2].min()
P = (P - np.array([0.0, 0.0, P[:, 2].min()])) * (HEIGHT / h)
pel = P[(P[:, 2] > 0.45 * HEIGHT) & (P[:, 2] < 0.6 * HEIGHT) & (np.abs(P[:, 0]) < 0.15 * HEIGHT)]
P[:, 0] -= P[:, 0].mean() * 0.0 + (P[:, 0].max() + P[:, 0].min()) * 0.5
P[:, 1] -= pel[:, 1].mean()
set_verts(body, P)
H = HEIGHT

# ------------------------------------------------------------------ landmarks (on the full-res sculpt)
def slice_centroid(sel):
    q = P[sel]
    return q.mean(0) if len(q) else None


def torso_c(z):
    return slice_centroid((np.abs(P[:, 2] - z) < 0.01) & (np.abs(P[:, 0]) < 0.12 * H))


lm = {}
for nm, f in (('hips', 0.535), ('spine', 0.62), ('chest', 0.71), ('neck', 0.835), ('head', 0.872)):
    c = torso_c(f * H)
    lm[nm] = Vector((0.0, float(c[1]), f * H))
lm['head_top'] = Vector((0.0, lm['head'].y, H))

# arms (A-pose): centroid line along +x, mirrored
span = P[:, 0].max()
cs = []
for x in np.linspace(0.33 * span, 0.78 * span, 14):
    c = slice_centroid((np.abs(P[:, 0] - x) < 0.008) & (P[:, 2] > 0.45 * H))
    if c is not None:
        cs.append(c)
cs = np.array(cs)
c0 = cs.mean(0)
_, _, vt = np.linalg.svd(cs - c0)
adir = vt[0] if vt[0][0] > 0 else -vt[0]
tip_i = np.argmax(P[:, 0])
tip = P[tip_i]
x_sh = 0.185 * H


def on_arm(x):
    return c0 + adir * ((x - c0[0]) / adir[0])


sh = on_arm(x_sh)
sh[2] += 0.015
t_tip = (tip - c0) @ adir
wrist = c0 + adir * (t_tip - 0.10 * H)
elbow = sh + (wrist - sh) * 0.555
lm['shoulder'] = Vector(sh)
lm['elbow'] = Vector(elbow)
lm['wrist'] = Vector(wrist)
lm['hand_tip'] = Vector(c0 + adir * (t_tip - 0.015))

# legs (+x side, mirrored)
def leg_c(z):
    return slice_centroid((np.abs(P[:, 2] - z) < 0.008) & (P[:, 0] > 0.01) & (P[:, 0] < 0.2 * H))


hip = leg_c(0.43 * H)
hip_up = leg_c(0.38 * H)
d = hip - hip_up
hipj = hip + d * ((0.49 * H - hip[2]) / d[2])
lm['hip'] = Vector(hipj)
lm['knee'] = Vector(leg_c(0.275 * H)); lm['knee'].y += 0.012
ank = leg_c(0.05 * H)
lm['ankle'] = Vector(ank)
fv = P[(P[:, 2] < 0.04 * H) & (P[:, 0] > 0.0)]
toe = fv[np.argmax(fv[:, 1])]
lm['toe'] = Vector((float(ank[0]), float(toe[1]), 0.02))
lm['ball'] = lm['ankle'].lerp(lm['toe'], 0.72); lm['ball'].z = 0.03

# face (front surface on the midline)
def front_y(z, x=0.0, w=0.012):
    q = P[(np.abs(P[:, 2] - z) < 0.006) & (np.abs(P[:, 0] - x) < w)]
    return float(q[:, 1].max())


z_eye = 0.935 * H
z_mouth = 0.897 * H
head_q = P[(np.abs(P[:, 2] - z_eye) < 0.01)]
head_w = float(head_q[:, 0].max() - head_q[:, 0].min())
lm['eyes'] = Vector((0.0, front_y(z_eye, 0.0, 0.03) - 0.012, z_eye))
lm['mouth'] = Vector((0.0, front_y(z_mouth), z_mouth))
print('LANDMARKS', {k: tuple(round(x, 3) for x in v) for k, v in lm.items()}, 'head_w', head_w, flush=True)

# ------------------------------------------------------------------ reduce
bpy.context.view_layer.objects.active = body
body.select_set(True)
m = body.modifiers.new('rm', 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = VOXEL; m.adaptivity = 0.0
bpy.ops.object.modifier_apply(modifier='rm')
print('remeshed tris', sum(len(p.vertices) - 2 for p in body.data.polygons), flush=True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.object.mode_set(mode='OBJECT')
for _ in range(2):
    n = len(body.data.polygons)
    if n <= BODY_TRIS * 1.02:
        break
    m = body.modifiers.new('dec', 'DECIMATE'); m.ratio = BODY_TRIS / n
    m.use_symmetry = True; m.symmetry_axis = 'X'
    bpy.ops.object.modifier_apply(modifier='dec')
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.mesh.delete_loose()
bpy.ops.object.mode_set(mode='OBJECT')
print('body tris', len(body.data.polygons), flush=True)

# ------------------------------------------------------------------ headband (separate piece, joined later)
def headband():
    zb = 0.968 * H
    Q = verts(body)
    ring = Q[np.abs(Q[:, 2] - zb) < 0.03]
    cx, cy = 0.0, float(ring[:, 1].mean())
    segs = 12
    pts = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        dv = np.array([math.sin(a), math.cos(a)])
        rel = ring[:, :2] - np.array([cx, cy])
        proj = rel @ dv
        sel = proj > 0
        ang = np.abs(rel[:, 0] * dv[1] - rel[:, 1] * dv[0])
        cand = proj[sel & (ang < 0.02)]
        r = float(cand.max()) if len(cand) else float(proj.max())
        pts.append((cx + dv[0] * (r + 0.007), cy + dv[1] * (r + 0.007)))
    bm = bmesh.new()
    lo = [bm.verts.new((x, y, zb - 0.014)) for x, y in pts]
    hi = [bm.verts.new((x, y, zb + 0.014)) for x, y in pts]
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    # knot at the back and two tails trailing down/back
    back = np.array(pts[segs // 2])
    for side, ln in ((-1, 0.20), (1, 0.15)):
        prev = None
        for k in range(4):
            t = k / 3
            x = back[0] + side * (0.02 + 0.04 * t)
            y = back[1] - 0.01 - 0.07 * t
            z = zb - ln * t
            a = bm.verts.new((x - 0.016, y, z)); b = bm.verts.new((x + 0.016, y, z))
            if prev:
                bm.faces.new((prev[0], prev[1], b, a))
            prev = (a, b)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new('band'); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new('band', me); bpy.context.scene.collection.objects.link(ob)
    return ob


band = headband()

# ------------------------------------------------------------------ vertex colour regions (per face)
def region_of(c, n):
    x, y, z = c
    ax = abs(x)
    if z > 0.80 * H and ax < 0.12 * H:
        if z > 0.958 * H or (z > 0.90 * H and n[1] < -0.2) or (z > 0.925 * H and ax > 0.055 * H and y < lm['head'].y + 0.02):
            return 'hair'
        if abs(z - (lm['mouth'].z - 0.004)) < 0.008 and ax < 0.025 and y > lm['head'].y + 0.06:
            return 'lips'
        if abs(z - (lm['eyes'].z + 0.022)) < 0.007 and 0.012 < ax < 0.05 and y > lm['head'].y + 0.05:
            return 'brow'
        return 'skin'
    if z < 0.075 * H:
        return 'boots'
    if ax < 0.17 * H:
        if 0.565 * H < z < 0.6 * H:
            return 'belt'
        if z <= 0.565 * H:
            return 'pants'
    return 'skin'


def face_regions(o):
    regs = []
    for p in o.data.polygons:
        regs.append(region_of(p.center, p.normal))
    return regs


regs = face_regions(body)
print('regions', {r: regs.count(r) for r in set(regs)}, flush=True)

# ------------------------------------------------------------------ skeleton
arm_ob = None


def mirror(v):
    return Vector((-v.x, v.y, v.z))


def bone_layout(L):
    b = {}
    b['Hips'] = (L['hips'], L['spine'], None)
    b['Spine'] = (L['spine'], L['chest'], 'Hips')
    b['Chest'] = (L['chest'], L['neck'], 'Spine')
    b['Neck'] = (L['neck'], L['head'], 'Chest')
    b['Head'] = (L['head'], L['head_top'], 'Neck')
    for s, f in (('R', lambda v: v), ('L', mirror)):
        b['UpperArm_' + s] = (f(L['shoulder']), f(L['elbow']), 'Chest')
        b['LowerArm_' + s] = (f(L['elbow']), f(L['wrist']), 'UpperArm_' + s)
        b['Hand_' + s] = (f(L['wrist']), f(L['hand_tip']), 'LowerArm_' + s)
        b['UpperLeg_' + s] = (f(L['hip']), f(L['knee']), 'Hips')
        b['LowerLeg_' + s] = (f(L['knee']), f(L['ankle']), 'UpperLeg_' + s)
        b['Foot_' + s] = (f(L['ankle']), f(L['ball']), 'LowerLeg_' + s)
    return b


def make_armature(L, name):
    ad = bpy.data.armatures.new(name)
    ao = bpy.data.objects.new(name, ad)
    bpy.context.scene.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao
    bpy.ops.object.mode_set(mode='EDIT')
    lay = bone_layout(L)
    for n, (hd, tl, par) in lay.items():
        eb = ad.edit_bones.new(n)
        eb.head = hd; eb.tail = tl
        eb.roll = 0.0
    for n, (hd, tl, par) in lay.items():
        if par:
            ad.edit_bones[n].parent = ad.edit_bones[par]
            ad.edit_bones[n].use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    return ao


# ------------------------------------------------------------------ juice deformation field
def shoulder_pt(side):
    s = np.array(lm['shoulder'])
    s[0] *= side
    return s


def deform(Q, s, is_joint=False):
    """Displacement for juice amount s in 0..1. Legs and head untouched."""
    Q = np.asarray(Q, float).reshape(-1, 3)
    D = np.zeros_like(Q)
    if s <= 0:
        return D
    x, y, z = Q[:, 0], Q[:, 1], Q[:, 2]
    ax = np.abs(x)
    sg = np.sign(x) + (x == 0)
    up = smooth(0.58 * H, 0.70 * H, z) * (1 - smooth(0.86 * H, 0.885 * H, z))
    arm_w = smooth(x_sh - 0.03, x_sh + 0.04, ax) * smooth(0.45 * H, 0.55 * H, z)
    torso = up * (1 - arm_w)
    # chest / lats / back: wider, a bit deeper
    D[:, 0] += x * 0.11 * s * torso
    D[:, 1] += (y - lm['chest'].y) * 0.07 * s * torso
    # shoulder shelf: deltoids push out and up (flat top), arms move out with them
    for side in (-1, 1):
        S = shoulder_pt(side)
        q = Q - S
        r = np.linalg.norm(q, axis=1)
        f = np.exp(-(r / 0.12) ** 2) * (np.sign(x) == side)
        out = np.array([side, 0.0, 0.0])
        shift = (out * 0.075 + np.array([0, 0, 0.022])) * s
        rig = np.maximum(f, arm_w * (np.sign(x) == side))[:, None]
        D += rig * shift
        if not is_joint:
            # deltoid bulk: radial push around the joint, stronger on top (shelf) and outside
            rad = q / np.maximum(r, 1e-6)[:, None]
            topk = 0.6 + 0.8 * np.clip(rad[:, 2], 0, 1) + 0.4 * np.clip(rad[:, 0] * side, 0, 1)
            D += (rad * (0.055 * s) * (f * topk)[:, None])
            # flatten the top into a shelf
            D[:, 2] += np.clip(S[2] + 0.07 - (z + D[:, 2]), -1, 0) * f * 0.5 * s
    if not is_joint:
        # arms swell around the bone line (upper arm most, forearm less, hand none)
        for side in (-1, 1):
            Sp = shoulder_pt(side); E = np.array(lm['elbow']); E[0] *= side
            W = np.array(lm['wrist']); W[0] *= side
            for a, b, k in ((Sp, E, 0.30), (E, W, 0.16)):
                ab = b - a
                t = np.clip(((Q - a) @ ab) / (ab @ ab), 0, 1)
                c = a + t[:, None] * ab
                v = Q - c
                dist = np.linalg.norm(v, axis=1)
                inside = (dist < 0.09) & (np.sign(x) == side) & (arm_w > 0.5)
                taper = np.where(k > 0.2, 1.0, 1.0 - 0.6 * t)
                D += v * (k * s * taper * inside)[:, None]
        # traps rise between neck and shoulders, neck thickens
        tr = np.exp(-((ax - 0.085 * H) / (0.045 * H)) ** 2) * np.exp(-((z - 0.82 * H) / (0.035 * H)) ** 2)
        D[:, 2] += 0.04 * s * tr
        neck = smooth(0.80 * H, 0.82 * H, z) * (1 - smooth(0.85 * H, 0.87 * H, z)) * (ax < 0.08 * H)
        D[:, 0] += x * 0.16 * s * neck
        D[:, 1] += (y - lm['neck'].y) * 0.10 * s * neck
    return D


def deform_lm(L, s):
    out = {}
    for k, v in L.items():
        a = np.array(v)
        if k in ('shoulder', 'elbow', 'wrist', 'hand_tip'):
            a = a + deform(a, s, True)[0]
        out[k] = Vector(a)
    return out


# ------------------------------------------------------------------ skin stage 0
body_regs = list(regs)
bpy.ops.object.select_all(action='DESELECT')
arm0 = make_armature(lm, 'Rig')
body.select_set(True); arm0.select_set(True)
bpy.context.view_layer.objects.active = arm0
try:
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
except RuntimeError as e:
    print('auto weights failed:', e)
# verify / fallback: any vertex without weights gets distance weights to the nearest bones
def seg_dist(Q, a, b):
    ab = b - a
    t = np.clip(((Q - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(Q - (a + t[:, None] * ab), axis=1)


Q = verts(body)
lay = bone_layout(lm)
names = list(lay.keys())
for n in names:
    if n not in body.vertex_groups:
        body.vertex_groups.new(name=n)
wsum = np.zeros(len(Q))
for v in body.data.vertices:
    wsum[v.index] = sum(g.weight for g in v.groups)
bad = np.where(wsum < 0.05)[0]
print('unweighted verts', len(bad), 'of', len(Q), flush=True)
if len(bad):
    Dm = np.stack([seg_dist(Q[bad], np.array(lay[n][0]), np.array(lay[n][1])) for n in names], 1)
    for row, vi in enumerate(bad):
        order = np.argsort(Dm[row])[:2]
        w = 1.0 / np.maximum(Dm[row][order], 0.01) ** 3
        w /= w.sum()
        for k, bi in enumerate(order):
            body.vertex_groups[names[bi]].add([int(vi)], float(w[k]), 'REPLACE')
if not body.find_armature():
    md = body.modifiers.new('Armature', 'ARMATURE'); md.object = arm0
    body.parent = arm0
# legs: keep left/right separate (heat weights can bleed across the crotch)
for v in body.data.vertices:
    co = v.co
    if co.z < 0.5 * H:
        wrong = 'L' if co.x > 0 else 'R'
        for g in list(v.groups):
            gn = body.vertex_groups[g.group].name
            if gn.endswith('_' + wrong) and ('Leg' in gn or 'Foot' in gn):
                g.weight = 0.0

# headband: rigid on the head
band_vg = band.vertex_groups.new(name='Head')
band_vg.add(list(range(len(band.data.vertices))), 1.0, 'REPLACE')

# ------------------------------------------------------------------ build each stage and export
meta = {'source': 'Body Sketch 02 by westerly, CC BY 4.0', 'height': H, 'stages': {}}


def to_godot(v):
    return [float(v[0]), float(v[2]), float(-v[1])]


rng = np.random.default_rng(7)
face_jit = rng.uniform(-1, 1, len(body.data.polygons))
band_jit = rng.uniform(-1, 1, len(band.data.polygons))


def paint(o, regions, jit, juice):
    me = o.data
    for p in me.polygons:
        p.use_smooth = False
    attr = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    cols = np.zeros((len(me.loops), 4), np.float32)
    for p, r, j in zip(me.polygons, regions, jit):
        base = np.array(PAL[r], np.float32)
        if r == 'skin':
            base = base + (np.array(FLUSH) - base) * juice * 0.6
        # painted-texture stand-in: per-facet value jitter plus a large-scale blotch
        c = p.center
        blot = 0.5 + 0.5 * math.sin(c.x * 23.0 + c.z * 9.0) * math.sin(c.y * 19.0 - c.z * 13.0)
        k = 1.0 + 0.07 * j - 0.12 * max(0.0, blot - 0.55)
        lin = np.clip(base * k, 0, 1) ** 2.2
        for li in p.loop_indices:
            cols[li, :3] = lin; cols[li, 3] = 1
    attr.data.foreach_set('color', cols.ravel())
    me.color_attributes.active_color = attr
    mat = bpy.data.materials.get('vcol') or bpy.data.materials.new('vcol')
    me.materials.clear(); me.materials.append(mat)


Q0 = verts(body)
B0 = verts(band)
for i, juice in enumerate(STAGES):
    bpy.ops.object.select_all(action='DESELECT')
    L = deform_lm(lm, juice)
    arm = make_armature(L, 'Rig')
    ob = body.copy(); ob.data = body.data.copy(); bpy.context.scene.collection.objects.link(ob)
    set_verts(ob, Q0 + deform(Q0, juice))
    bo = band.copy(); bo.data = band.data.copy(); bpy.context.scene.collection.objects.link(bo)
    set_verts(bo, B0)
    paint(ob, body_regs, face_jit, juice)
    paint(bo, ['band'] * len(bo.data.polygons), band_jit, juice)
    # join band into the body
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True); bo.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    ob.name = 'Commando'
    for md in list(ob.modifiers):
        ob.modifiers.remove(md)
    ob.parent = None
    md = ob.modifiers.new('Armature', 'ARMATURE'); md.object = arm
    ob.parent = arm
    tris = len(ob.data.polygons)
    path = os.path.join(OUT, f'commando_rig_stage{i}.glb')
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True); arm.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
                              export_skins=True, export_animations=False, export_apply=False,
                              export_vertex_color='ACTIVE', export_normals=True,
                              export_yup=True, export_materials='EXPORT')
    meta['stages'][str(i)] = dict(juice=juice, tris=tris, eyes=to_godot(lm['eyes']), mouth=to_godot(lm['mouth']),
                                  head_w=head_w, shoulder_r=to_godot(L['shoulder']), wrist_r=to_godot(L['wrist']))
    print('stage', i, juice, 'tris', tris, flush=True)
    if PREVIEW:
        sc = bpy.context.scene
        for o in sc.objects:
            o.hide_render = o not in (ob,)
        cam = bpy.data.objects.get('pcam')
        if cam is None:
            cd = bpy.data.cameras.new('pcam'); cd.type = 'ORTHO'; cd.ortho_scale = 2.3
            cam = bpy.data.objects.new('pcam', cd); sc.collection.objects.link(cam)
        sc.camera = cam
        sc.render.engine = 'BLENDER_WORKBENCH'
        sc.display.shading.color_type = 'VERTEX'
        sc.display.shading.light = 'STUDIO'
        sc.render.resolution_x, sc.render.resolution_y = 600, 760
        for vn, yaw in (('front', 0), ('q34', -35)):
            a = math.radians(yaw)
            cam.location = (math.sin(a) * 6, math.cos(a) * 6, 1.05)
            cam.rotation_euler = (math.radians(90), 0, math.radians(180) + a)
            sc.render.filepath = os.path.join(PREVIEW, f'stage{i}_{vn}.png')
            bpy.ops.render.render(write_still=True)
    # keep the scene clean for the next stage
    bpy.data.objects.remove(ob); bpy.data.objects.remove(arm)

json.dump(meta, open(os.path.join(OUT, 'commando_rig_meta.json'), 'w'), indent=1)
print('DONE', flush=True)
