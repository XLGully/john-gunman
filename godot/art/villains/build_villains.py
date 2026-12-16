"""Build the rigged low-poly villains (pass 01 board, approved 2026-12-15).

usage (from the repo root):
  blender -b --factory-startup -P godot/art/villains/build_villains.py -- art-source godot/art/villains [preview_dir]

Bodies:
  * henchmen (side cap / steel helmet / ushanka + greatcoat) and the captain: "Body Sketch 02"
    by westerly (CC BY 4.0), the same sculpt as the hero, deflated to an ordinary build
  * the General and the mutant boss: "Bulky Male Bodybuilder Basemesh" by BIGE (CC BY 4.0,
    https://sketchfab.com/3d-models/bulky-male-bodybuilder-basemesh-da0fcff6b54147a4a13105090709a33a), the General deflated
    into a barrel-chested officer at 1.08x hero height, the boss inflated at 1.4x
Same pipeline as godot/art/commando/build_rig.py: voxel remesh, symmetric decimation to about
BODY_TRIS triangles, flat facets, painted vertex colours (alpha 0 = glowing facet), the same
19-bone skeleton so CommandoRig / VillainRig drive every character, plus low-poly hats and
shoulder boards bound rigidly to their bones. Also writes the AK-style rifle and the pistol.
Outputs <name>.glb per character, ak.glb, pistol.glb and villains_meta.json (Godot axes:
x right, y up, -z forward).
"""
import bpy, bmesh, sys, os, json, math
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:]
SRC_DIR, OUT = argv[0], argv[1]
PREVIEW = argv[2] if len(argv) > 2 else None
os.makedirs(OUT, exist_ok=True)
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)

HERO_H = 1.92
BODY_TRIS = 1900
VOXEL = 0.011

# Landmark heights as a share of height (measured on each sculpt), shoulder x share too.
SOURCES = {
    'sketch': dict(path='body_sketch_02/body_sketch_02.glb',
                   hips=.535, spine=.62, chest=.71, neck=.835, head=.872, hip=.49, knee=.275, ankle=.05,
                   sh_x=.185, sh_z=.7526, eyes=.935, mouth=.897, belt=(.565, .6), crotch=.47, chin=.86,
                   arm_min_x=.16),
    'bulky': dict(path='bulky_male_bodybuilder/bulky_male_bodybuilder_basemesh.glb',
                  hips=.49, spine=.58, chest=.68, neck=.83, head=.862, hip=.45, knee=.235, ankle=.045,
                  sh_x=.19, sh_z=.765, eyes=.932, mouth=.887, belt=(.55, .585), crotch=.40, chin=.862,
                  arm_min_x=.165),
}

S = lambda *c: tuple(c)
C = dict(
    skin=S(0.66, 0.47, 0.36), hair=S(0.14, 0.09, 0.06), brow=S(0.12, 0.08, 0.05), lips=S(0.48, 0.27, 0.22),
    eye=S(0.05, 0.04, 0.04), boots=S(0.035, 0.032, 0.03), belt=S(0.36, 0.21, 0.09), gold=S(0.86, 0.66, 0.18),
    red=S(0.78, 0.07, 0.05), black=S(0.07, 0.07, 0.08), black2=S(0.1, 0.1, 0.12), olive=S(0.38, 0.39, 0.2),
    blue=S(0.14, 0.2, 0.46), teal=S(0.06, 0.27, 0.3), teal2=S(0.05, 0.21, 0.24), mous=S(0.12, 0.07, 0.04),
    steel=S(0.17, 0.18, 0.17), fur=S(0.27, 0.24, 0.21), mutant=S(0.5, 0.57, 0.43), glow=S(0.95, 1.0, 0.45),
    visor=S(0.03, 0.03, 0.03),
)

# Each villain: source sculpt, height, build (-1 skinny .. +1 ripped), belly, paint scheme, hat.
CHARS = {
    'henchman_cap': dict(src='sketch', H=1.86, build=-1.0, belly=0.1, scheme='goon', hat='sidecap'),
    'henchman_helmet': dict(src='sketch', H=1.86, build=-1.0, belly=0.1, scheme='goon', hat='helmet'),
    'henchman_ushanka': dict(src='sketch', H=1.86, build=-0.9, belly=0.2, scheme='goon_coat', hat='ushanka'),
    'captain': dict(src='sketch', H=1.88, build=-0.8, belly=0.35, scheme='captain', hat='peaked'),
    'general': dict(src='bulky', H=HERO_H * 1.08, build=-0.45, belly=0.6, scheme='general', hat='peaked_big'),
    'boss': dict(src='bulky', H=HERO_H * 1.4, build=0.55, belly=0.0, scheme='boss', hat='peaked_tiny'),
}


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def verts(o):
    a = np.zeros(len(o.data.vertices) * 3)
    o.data.vertices.foreach_get('co', a)
    return a.reshape(-1, 3)


def set_verts(o, a):
    o.data.vertices.foreach_set('co', np.asarray(a, float).ravel())
    o.data.update()


def link(ob):
    bpy.context.scene.collection.objects.link(ob)
    return ob


# ------------------------------------------------------------------ source prep (once per sculpt)
def prepare(key):
    """Imports, stands up, measures landmarks and reduces one sculpt. Returns (object, lm, H)."""
    cfg = SOURCES[key]
    for o in list(bpy.data.objects):
        o.hide_set(False)
    bpy.ops.object.select_all(action='DESELECT')
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC_DIR, cfg['path']))
    meshes = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    body = bpy.context.active_object
    body.name = 'src_' + key
    bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    keep = body.name
    for nm in [o.name for o in bpy.data.objects if o.name != keep and not o.name.startswith('src_')]:
        bpy.data.objects.remove(bpy.data.objects[nm])
    H = 1.0
    P = verts(body) * np.array([-1.0, -1.0, 1.0])  # face +Y (Godot -Z)
    P = (P - np.array([0.0, 0.0, P[:, 2].min()])) / (P[:, 2].max() - P[:, 2].min())
    P[:, 0] -= (P[:, 0].max() + P[:, 0].min()) * 0.5
    pel = P[(P[:, 2] > cfg['hips'] - 0.05) & (P[:, 2] < cfg['hips'] + 0.05) & (np.abs(P[:, 0]) < 0.12)]
    P[:, 1] -= pel[:, 1].mean()
    set_verts(body, P)
    lm = landmarks(P, cfg)
    # reduce
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    m = body.modifiers.new('rm', 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = VOXEL / HERO_H; m.adaptivity = 0.0
    bpy.ops.object.modifier_apply(modifier='rm')
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.object.mode_set(mode='OBJECT')
    for _ in range(3):
        n = len(body.data.polygons)
        if n <= BODY_TRIS * 1.02:
            break
        m = body.modifiers.new('dec', 'DECIMATE'); m.ratio = BODY_TRIS / n
        m.use_symmetry = True; m.symmetry_axis = 'X'
        bpy.ops.object.modifier_apply(modifier='dec')
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.mesh.delete_loose()
    bpy.ops.object.mode_set(mode='OBJECT')
    print(key, 'body tris', len(body.data.polygons), flush=True)
    body.hide_set(True)
    return body, lm


def landmarks(P, cfg):
    """Joint positions on a unit-height sculpt (Z up, facing +Y, right = +X)."""
    def cen(sel):
        q = P[sel]
        return q.mean(0) if len(q) else None

    def torso_c(z):
        return cen((np.abs(P[:, 2] - z) < 0.01) & (np.abs(P[:, 0]) < 0.11))

    lm = {}
    for nm in ('hips', 'spine', 'chest', 'neck', 'head'):
        c = torso_c(cfg[nm])
        lm[nm] = np.array([0.0, c[1], cfg[nm]])
    lm['head_top'] = np.array([0.0, lm['head'][1], 1.0])
    # arm: medial curve by distance bins from the shoulder joint, along the arm surface
    sh = cen((np.abs(P[:, 0] - cfg['sh_x']) < 0.012) & (np.abs(P[:, 2] - cfg['sh_z']) < 0.05))
    sh = np.array([cfg['sh_x'], sh[1], cfg['sh_z']])
    arm = P[(P[:, 0] > cfg['arm_min_x']) & (P[:, 2] < cfg['sh_z'] + 0.06) & (P[:, 2] > 0.3)]
    d = np.linalg.norm(arm - sh, axis=1)
    dmax = np.percentile(d, 99.7)
    pts = []
    for lo in np.arange(0.0, dmax, 0.012):
        q = arm[(d >= lo) & (d < lo + 0.012)]
        if len(q) > 3:
            pts.append(q.mean(0))
    pts = np.array([sh] + pts[2:])
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    arc = np.concatenate([[0], np.cumsum(seg)])

    def at(frac):
        s = arc[-1] * frac
        i = min(np.searchsorted(arc, s), len(arc) - 1)
        if i == 0:
            return pts[0]
        t = (s - arc[i - 1]) / max(arc[i] - arc[i - 1], 1e-9)
        return pts[i - 1] + (pts[i] - pts[i - 1]) * t

    lm['shoulder'] = sh
    lm['elbow'] = at(0.43)
    lm['wrist'] = at(0.79)
    lm['hand_tip'] = at(0.97)

    def leg_c(z):
        return cen((np.abs(P[:, 2] - z) < 0.008) & (P[:, 0] > 0.01) & (P[:, 0] < 0.2))

    hp = leg_c(cfg['crotch'] - 0.04)
    lm['hip'] = np.array([hp[0] * 0.85, hp[1], cfg['hip']])
    lm['knee'] = leg_c(cfg['knee']); lm['knee'][1] += 0.006
    lm['ankle'] = leg_c(cfg['ankle'] + 0.005)
    fv = P[(P[:, 2] < 0.04) & (P[:, 0] > 0.0)]
    toe = fv[np.argmax(fv[:, 1])]
    lm['toe'] = np.array([lm['ankle'][0], toe[1], 0.01])
    lm['ball'] = lm['ankle'] + (lm['toe'] - lm['ankle']) * 0.72; lm['ball'][2] = 0.015

    def front_y(z, w=0.006):
        q = P[(np.abs(P[:, 2] - z) < 0.004) & (np.abs(P[:, 0]) < w)]
        return float(q[:, 1].max())

    lm['eyes'] = np.array([0.0, front_y(cfg['eyes'], 0.015) - 0.006, cfg['eyes']])
    lm['mouth'] = np.array([0.0, front_y(cfg['mouth']), cfg['mouth']])
    hq = P[np.abs(P[:, 2] - (cfg['eyes'] + 0.02)) < 0.006]
    lm['head_c'] = np.array([0.0, float((hq[:, 1].max() + hq[:, 1].min()) * 0.5), cfg['eyes'] + 0.02])
    lm['head_rx'] = float(hq[:, 0].max())
    lm['head_ry'] = float((hq[:, 1].max() - hq[:, 1].min()) * 0.5)
    print('LANDMARKS', {k: (np.round(v, 3).tolist() if isinstance(v, np.ndarray) else round(v, 3)) for k, v in lm.items()}, flush=True)
    return lm


# ------------------------------------------------------------------ build shaping
def seg_closest(Q, a, b):
    ab = b - a
    t = np.clip(((Q - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
    return a + t[:, None] * ab, t


def shape(Q, lm, cfg, build, belly):
    """Deflate (build < 0) or inflate (build > 0) the sculpt; joints stay put."""
    Q = Q.copy()
    x, y, z = Q[:, 0], Q[:, 1], Q[:, 2]
    ax = np.abs(x)
    sg = np.where(x >= 0, 1.0, -1.0)
    arm_w = smooth(cfg['sh_x'] - 0.03, cfg['sh_x'] + 0.03, ax) * smooth(cfg['hips'] - 0.05, cfg['hips'] + 0.03, z)
    torso = smooth(cfg['crotch'], cfg['belt'][1], z) * (1 - smooth(cfg['neck'] - 0.01, cfg['neck'] + 0.02, z)) * (1 - arm_w)
    # chest / lats / back
    k_t = 0.13 if build < 0 else 0.10
    Q[:, 0] += x * k_t * build * torso
    Q[:, 1] += (y - lm['chest'][1]) * 0.08 * build * torso
    # arms thicken / thin around the bone line
    out = Q.copy()
    for side in (-1, 1):
        f = lambda v: v * np.array([side, 1, 1])
        Sp, E, W = f(lm['shoulder']), f(lm['elbow']), f(lm['wrist'])
        for a, b, k in ((Sp, E, 0.42), (E, W, 0.3)):
            c, t = seg_closest(Q, a, b)
            v = Q - c
            dist = np.linalg.norm(v, axis=1)
            inside = (dist < 0.06) & (sg == side) & (arm_w > 0.4)
            out += v * (k * build * inside)[:, None]
        # deltoid ball
        q = Q - Sp
        r = np.linalg.norm(q, axis=1)
        fall = np.exp(-(r / 0.07) ** 2) * (sg == side)
        out += q * (0.35 * build * fall)[:, None]
    Q = out
    # traps / neck
    tr = np.exp(-((ax - 0.045) / 0.025) ** 2) * np.exp(-((z - (cfg['neck'] - 0.01)) / 0.02) ** 2)
    Q[:, 2] += 0.025 * build * tr
    # belly / barrel chest: push the front of the waist forward and out
    if belly:
        bz = np.exp(-((z - (cfg['belt'][1] + 0.04)) / 0.06) ** 2) * (1 - arm_w) * (ax < 0.12)
        front = np.clip((y - lm['hips'][1]) / 0.08, 0, 1)
        Q[:, 1] += 0.035 * belly * bz * front
        Q[:, 0] += x * 0.12 * belly * bz
    return Q


# ------------------------------------------------------------------ accessories (bmesh in unit-height space)
ACC_PAL = []


def new_obj(name, bm, cols):
    """Stores each face's colour as a palette index (survives triangulation), then meshes."""
    lay = bm.faces.layers.int.new('pal')
    for f in bm.faces:
        c = tuple(cols.get(f, C['black']))
        if c not in ACC_PAL:
            ACC_PAL.append(c)
        f[lay] = ACC_PAL.index(c)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return link(bpy.data.objects.new(name, me))


def acc_colours(ob):
    a = ob.data.attributes.get('pal')
    idx = [0] * len(ob.data.polygons)
    if a is not None:
        a.data.foreach_get('value', idx)
    return [(ACC_PAL[i], False) for i in idx]


def ring(bm, c, rx, ry, z, n, ang0=0.0, yaw_tilt=None):
    out = []
    for i in range(n):
        a = ang0 + 2 * math.pi * i / n
        px, py = c[0] + math.sin(a) * rx, c[1] + math.cos(a) * ry
        zz = z(px, py) if callable(z) else z
        out.append(bm.verts.new((px, py, zz)))
    return out


def bridge(bm, a, b, cols, col):
    n = len(a)
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((a[i], a[j], b[j], b[i]))
        cols[f] = col


def cap(bm, r, cols, col, center=None):
    v = bm.verts.new(center) if center is not None else None
    n = len(r)
    if v is None:
        f = bm.faces.new(r); cols[f] = col
        return
    for i in range(n):
        f = bm.faces.new((r[i], r[(i + 1) % n], v)); cols[f] = col


def box(bm, cols, col, c, size, rz=0.0, rx=0.0, ry=0.0):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    from mathutils import Matrix, Euler
    R = Euler((rx, ry, rz), 'XYZ').to_matrix()
    vs = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                vs.append(bm.verts.new(Vector(c) + R @ Vector((sx * hx, sy * hy, sz * hz))))
    idx = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    for q in idx:
        f = bm.faces.new([vs[i] for i in q]); cols[f] = col


def hat(kind, lm, scheme_cols):
    """Low-poly hat sitting on the head (unit-height space). Returns (object, face colours)."""
    bm = bmesh.new(); cols = {}
    hc = lm['head_c']; rx = lm['head_rx'] * 1.06; ry = lm['head_ry'] * 1.06
    top = 1.0
    if kind == 'sidecap':  # pilotka: boat-shaped wedge, cocked to his right
        zb = top - 0.035
        L, W, Hh = ry * 1.05, rx * 0.95, 0.03
        lo = [bm.verts.new((hc[0] + sx * W, hc[1] + sy * L, zb)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        hi = [bm.verts.new((hc[0], hc[1] + sy * L * 1.02, zb + Hh)) for sy in (-1, 1)]
        col = scheme_cols['hat']
        for f in ((lo[0], lo[1], hi[0]), (lo[1], lo[2], hi[1], hi[0]), (lo[2], lo[3], hi[1]), (lo[3], lo[0], hi[0], hi[1])):
            cols[bm.faces.new(f)] = col
        cols[bm.faces.new((lo[3], lo[2], lo[1], lo[0]))] = col
        box(bm, cols, C['red'], (hc[0] + W * 0.55, hc[1] + L * 0.55, zb + 0.008), (0.003, 0.012, 0.012), rz=0.0)
        bmesh.ops.rotate(bm, verts=bm.verts[:], cent=(hc[0], hc[1], zb),
                         matrix=__import__('mathutils').Matrix.Rotation(math.radians(12), 3, 'Y'))
        return new_obj('hat', bm, cols), cols
    if kind == 'helmet':
        n = 10
        zr = top - 0.06
        r0 = ring(bm, hc, rx * 1.28, ry * 1.25, zr - 0.006, n)
        r1 = ring(bm, hc, rx * 1.12, ry * 1.1, zr, n)
        r2 = ring(bm, hc, rx * 1.05, ry * 1.03, zr + 0.035, n)
        r3 = ring(bm, hc, rx * 0.72, ry * 0.7, zr + 0.065, n)
        col = scheme_cols['hat']
        bridge(bm, r0, r1, cols, col); bridge(bm, r1, r2, cols, col); bridge(bm, r2, r3, cols, col)
        cap(bm, r3, cols, col, (hc[0], hc[1], zr + 0.074))
        cap(bm, list(reversed(r0)), cols, col)
        return new_obj('hat', bm, cols), cols
    if kind == 'ushanka':
        n = 10
        zr = top - 0.055
        r0 = ring(bm, hc, rx * 1.3, ry * 1.28, zr - 0.004, n)
        r1 = ring(bm, hc, rx * 1.32, ry * 1.3, zr + 0.03, n)
        r2 = ring(bm, hc, rx * 1.18, ry * 1.15, zr + 0.06, n)
        r3 = ring(bm, hc, rx * 0.8, ry * 0.78, zr + 0.072, n)
        col = scheme_cols['hat']
        bridge(bm, r0, r1, cols, C['fur']); bridge(bm, r1, r2, cols, C['fur']); bridge(bm, r2, r3, cols, col)
        cap(bm, r3, cols, col, (hc[0], hc[1], zr + 0.078))
        cap(bm, list(reversed(r0)), cols, C['fur'])
        for s in (-1, 1):  # ear flaps
            box(bm, cols, C['fur'], (hc[0] + s * rx * 1.18, hc[1] - ry * 0.1, zr - 0.035), (0.016, ry * 1.1, 0.06))
        box(bm, cols, C['red'], (hc[0], hc[1] + ry * 1.3, zr + 0.025), (0.012, 0.004, 0.012))
        return new_obj('hat', bm, cols), cols
    # peaked caps: crown flaring up and out, band, visor, badge
    big = {'peaked': 1.0, 'peaked_big': 1.22, 'peaked_tiny': 0.62}[kind]
    n = 12
    zb = top - 0.05 * big
    crown_rx, crown_ry = rx * 1.05 * max(big, 1.0), ry * 1.05 * max(big, 1.0)
    if big < 1.0:
        crown_rx, crown_ry = rx * big * 1.25, ry * big * 1.3
        zb = top - 0.012
    bz = 0.022 * big
    r0 = ring(bm, hc, crown_rx * 0.98, crown_ry * 0.98, zb, n)
    r1 = ring(bm, hc, crown_rx, crown_ry, zb + bz, n)
    # crown top: wider, raised in front
    r2 = ring(bm, hc, crown_rx * 1.32, crown_ry * 1.3, lambda px, py: zb + bz + 0.03 * big + 0.018 * big * max(0.0, (py - hc[1]) / crown_ry), n)
    r3 = ring(bm, hc, crown_rx * 1.1, crown_ry * 1.08, lambda px, py: zb + bz + 0.04 * big + 0.02 * big * max(0.0, (py - hc[1]) / crown_ry), n)
    bridge(bm, r0, r1, cols, scheme_cols['band'])
    bridge(bm, r1, r2, cols, scheme_cols['hat'])
    bridge(bm, r2, r3, cols, scheme_cols['hat'])
    cap(bm, r3, cols, scheme_cols['hat'], (hc[0], hc[1] + crown_ry * 0.1, zb + bz + 0.046 * big))
    cap(bm, list(reversed(r0)), cols, scheme_cols['hat'])
    # visor: half disc in front, angled down
    vis = []
    for i in range(7):
        a = -math.pi * 0.5 + math.pi * i / 6
        vis.append(bm.verts.new((hc[0] + math.sin(a) * crown_rx * 1.02, hc[1] + math.cos(a) * crown_ry * 1.02, zb + 0.002)))
    tip = []
    for i in range(7):
        a = -math.pi * 0.5 + math.pi * i / 6
        tip.append(bm.verts.new((hc[0] + math.sin(a) * crown_rx * 1.02, hc[1] + math.cos(a) * crown_ry * 1.02 + 0.03 * big * math.cos(a), zb - 0.012 * big)))
    for i in range(6):
        cols[bm.faces.new((vis[i], tip[i], tip[i + 1], vis[i + 1]))] = C['visor']
    box(bm, cols, C['gold'], (hc[0], hc[1] + crown_ry * 1.0, zb + bz * 0.5), (0.014 * big, 0.004, 0.014 * big), rz=0.0, ry=math.radians(45))
    return new_obj('hat', bm, cols), cols


def boards(lm, col, scale=1.0, epaulettes=False):
    """Shoulder boards on top of both shoulders (gold fringed epaulettes for the boss)."""
    bm = bmesh.new(); cols = {}
    for s in (-1, 1):
        sh = lm['shoulder'] * np.array([s, 1, 1])
        top = lm['shoulder_top'] * np.array([s, 1, 1])
        c = (sh[0] * 0.8, sh[1], top[2] - 0.002)
        if epaulettes:
            box(bm, cols, col, (top[0] * 1.05, top[1], top[2] - 0.004), (0.05, 0.036, 0.008), ry=s * math.radians(-20))
            for k in range(4):
                box(bm, cols, col, (top[0] * 1.05 + s * 0.026, top[1] - 0.014 + k * 0.009, top[2] - 0.016), (0.005, 0.005, 0.02), ry=s * math.radians(-30))
        else:
            box(bm, cols, col, c, (0.06 * scale, 0.03 * scale, 0.012), ry=s * math.radians(-14))
    return new_obj('boards', bm, cols), cols


def buckle(lm, cfg, col):
    bm = bmesh.new(); cols = {}
    box(bm, cols, col, (0, lm['belt_front_y'] + 0.003, (cfg['belt'][0] + cfg['belt'][1]) * 0.5), (0.03, 0.006, 0.024))
    return new_obj('buckle', bm, cols), cols


# ------------------------------------------------------------------ paint schemes
SCHEMES = {
    'goon': dict(tunic=C['black'], sleeve=C['black'], trousers=C['black2'], belt=C['belt'], boards=C['red'], hat=C['black'],
                 band=C['red'], hair=C['hair'], coat=False, stripe=None, buckle=C['gold']),
    'goon_coat': dict(tunic=C['black'], sleeve=C['black'], trousers=C['black2'], belt=C['belt'], boards=C['red'], hat=C['black'],
                      band=C['red'], hair=C['hair'], coat=True, stripe=None, buckle=C['gold']),
    'captain': dict(tunic=C['olive'], sleeve=C['olive'], trousers=C['blue'], belt=C['belt'], boards=C['gold'], hat=C['olive'],
                    band=C['red'], hair=C['hair'], coat=False, stripe=None, strap=C['belt'], tunic_skirt=True, buckle=C['gold']),
    'general': dict(tunic=C['teal'], sleeve=C['teal'], trousers=C['teal2'], belt=C['gold'], boards=C['gold'], hat=C['teal'],
                    band=C['red'], hair=C['hair'], coat=False, stripe=C['red'], moustache=True, tunic_skirt=True, buckle=C['gold']),
    'boss': dict(tunic=None, sleeve=None, trousers=C['teal2'], belt=C['gold'], boards=C['gold'], hat=C['teal'], band=C['red'],
                 hair=C['mutant'], coat=False, stripe=C['red'], moustache=True, skin=C['mutant'], strap=C['belt'],
                 panel=C['teal'], tatters=C['teal'], glow_eyes=True, buckle=C['gold']),
}


def paint_regions(ob, lm, cfg, sc, rng):
    """Per-face colour (sRGB) and glow flag."""
    out = []
    skin = sc.get('skin', C['skin'])
    b_lo, b_hi = cfg['belt']
    hc = lm['head_c']
    for p in ob.data.polygons:
        x, y, z = p.center
        ax = abs(x)
        n = p.normal
        col, glow = None, False
        # arm or hand? distance along the arm past the wrist
        side = 1 if x >= 0 else -1
        W = lm['wrist'] * np.array([side, 1, 1]); E = lm['elbow'] * np.array([side, 1, 1])
        q = np.array([x, y, z])
        fa = W - E
        past_wrist = ((q - W) @ fa) / (fa @ fa) > -0.08 and np.linalg.norm(q - W) < 0.12 and ax > cfg['sh_x']
        on_arm = ax > cfg['sh_x'] - 0.01 and z < cfg['sh_z'] + 0.03 and z > cfg['hips'] - 0.1 and ax > abs(x) * 0 and \
            ax > (0.13 if z < cfg['chest'] else cfg['sh_x'] - 0.01)
        collar = sc['tunic'] is not None and z < cfg['chin'] + 0.012 and not (y > hc[1] + lm['head_ry'] * 0.7 and z > cfg['chin'])
        if z > cfg['chin'] - 0.005 and ax < lm['head_rx'] * 1.6 and not collar:
            # head
            front = y > hc[1] + lm['head_ry'] * 0.55
            col = skin
            if z > cfg['eyes'] + 0.035 or (z > cfg['eyes'] - 0.01 and not front and y < hc[1] - lm['head_ry'] * 0.1) or \
                    (z > cfg['eyes'] + 0.005 and ax > lm['head_rx'] * 0.8 and y < hc[1] + lm['head_ry'] * 0.2):
                col = sc['hair']
            elif front and abs(z - (cfg['eyes'] + 0.017)) < 0.005 and 0.006 < ax < lm['head_rx'] * 0.7:
                col = C['brow'] if not sc.get('glow_eyes') else C['brow']
            elif front and abs(z - cfg['eyes']) < 0.0045 and 0.011 < ax < lm['head_rx'] * 0.55:
                col = C['glow'] if sc.get('glow_eyes') else C['eye']
                glow = bool(sc.get('glow_eyes'))
            elif sc.get('moustache') and front and abs(z - (cfg['mouth'] + 0.012)) < 0.007 and ax < lm['head_rx'] * 0.55:
                col = C['mous']
            elif front and abs(z - cfg['mouth']) < 0.004 and ax < lm['head_rx'] * 0.35:
                col = C['lips'] if not sc.get('glow_eyes') else (0.2, 0.08, 0.06)
        elif past_wrist:
            col = skin
        elif z < cfg['ankle'] + 0.07 + (0.07 if sc is not SCHEMES['goon_coat'] else 0.05) * (1 if sc.get('tunic_skirt') else 0.6):
            col = C['boots']
        elif on_arm:
            col = sc['sleeve'] if sc['sleeve'] is not None else skin
            # cuff
            if sc['sleeve'] is not None and np.linalg.norm(q - W) < 0.05:
                col = tuple(v * 0.75 for v in sc['sleeve'])
        elif z > b_hi:
            if sc['tunic'] is None:  # bare-chested mutant
                col = skin
                # torn jacket panel on his left pec (+... his left = -X) holding the medal rack
                if x < -0.015 and x > -0.13 and cfg['chest'] - 0.06 < z < cfg['chest'] + 0.06 and y > lm['chest'][1]:
                    jag = 0.012 * math.sin(z * 900) + 0.01 * math.sin(x * 700)
                    if x > -0.12 + jag:
                        col = sc['panel']
                if b_hi < z < b_hi + 0.035 + 0.015 * math.sin(x * 260) * math.sin(y * 300):
                    col = sc['tatters']
            else:
                col = sc['tunic']
                if z > cfg['neck'] - 0.012:
                    col = sc['tunic']  # collar
        elif z > b_lo:
            col = sc['belt']
        else:
            col = sc['trousers']
            if sc.get('tunic_skirt') and z > b_lo - 0.07 and ax < 0.16:
                col = sc['tunic']
            if sc['coat'] and z > cfg['knee'] - 0.03:
                col = sc['tunic']
            if sc.get('stripe') is not None and z < b_lo - 0.01 and z > cfg['ankle'] + 0.12:
                # outer seam of each leg
                lc = lm['knee'] if z < cfg['knee'] else lm['hip']
                if ax > abs(lc[0]) + 0.035 and abs(y - lc[1]) < 0.02:
                    col = sc['stripe']
        # cross strap: right shoulder to left hip, over chest and back
        if sc.get('strap') is not None and b_hi < z < cfg['sh_z'] + 0.02 and not on_arm and not past_wrist:
            a = np.array([cfg['sh_x'] * 0.8, cfg['sh_z']]); bb = np.array([-0.11, b_hi])
            ab = bb - a; t = np.clip(((np.array([x, z]) - a) @ ab) / (ab @ ab), 0, 1)
            if np.linalg.norm(np.array([x, z]) - (a + t * ab)) < 0.016:
                col = sc['strap']
        out.append((col if col is not None else skin, glow))
    return out


# ------------------------------------------------------------------ skeleton + skin
def bone_layout(L):
    m = lambda v: Vector((-v[0], v[1], v[2]))
    p = lambda v: Vector(tuple(v))
    b = {}
    b['Hips'] = (p(L['hips']), p(L['spine']), None)
    b['Spine'] = (p(L['spine']), p(L['chest']), 'Hips')
    b['Chest'] = (p(L['chest']), p(L['neck']), 'Spine')
    b['Neck'] = (p(L['neck']), p(L['head']), 'Chest')
    b['Head'] = (p(L['head']), p(L['head_top']), 'Neck')
    for s, f in (('R', p), ('L', m)):
        b['UpperArm_' + s] = (f(L['shoulder']), f(L['elbow']), 'Chest')
        b['LowerArm_' + s] = (f(L['elbow']), f(L['wrist']), 'UpperArm_' + s)
        b['Hand_' + s] = (f(L['wrist']), f(L['hand_tip']), 'LowerArm_' + s)
        b['UpperLeg_' + s] = (f(L['hip']), f(L['knee']), 'Hips')
        b['LowerLeg_' + s] = (f(L['knee']), f(L['ankle']), 'UpperLeg_' + s)
        b['Foot_' + s] = (f(L['ankle']), f(L['ball']), 'LowerLeg_' + s)
    return b


def make_armature(L, name):
    ad = bpy.data.armatures.new(name)
    ao = link(bpy.data.objects.new(name, ad))
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = ao
    bpy.ops.object.mode_set(mode='EDIT')
    lay = bone_layout(L)
    for n, (hd, tl, par) in lay.items():
        eb = ad.edit_bones.new(n)
        eb.head = hd; eb.tail = tl; eb.roll = 0.0
    for n, (hd, tl, par) in lay.items():
        if par:
            ad.edit_bones[n].parent = ad.edit_bones[par]
            ad.edit_bones[n].use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    return ao


def skin(body, arm, L):
    bpy.ops.object.select_all(action='DESELECT')
    body.select_set(True); arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    try:
        bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    except RuntimeError as e:
        print('auto weights failed:', e)
    Q = verts(body)
    lay = bone_layout(L)
    names = list(lay.keys())
    for n in names:
        if n not in body.vertex_groups:
            body.vertex_groups.new(name=n)
    wsum = np.zeros(len(Q))
    for v in body.data.vertices:
        wsum[v.index] = sum(g.weight for g in v.groups)
    bad = np.where(wsum < 0.05)[0]
    print('  unweighted verts', len(bad), 'of', len(Q), flush=True)
    if len(bad):
        def segd(Qs, a, b):
            c, _ = seg_closest(Qs, np.array(a), np.array(b))
            return np.linalg.norm(Qs - c, axis=1)
        Dm = np.stack([segd(Q[bad], lay[n][0], lay[n][1]) for n in names], 1)
        for row, vi in enumerate(bad):
            order = np.argsort(Dm[row])[:2]
            w = 1.0 / np.maximum(Dm[row][order], 0.01) ** 3
            w /= w.sum()
            for k, bi in enumerate(order):
                body.vertex_groups[names[bi]].add([int(vi)], float(w[k]), 'REPLACE')
    if not body.find_armature():
        md = body.modifiers.new('Armature', 'ARMATURE'); md.object = arm
        body.parent = arm
    hip_z = L['hips'][2]
    for v in body.data.vertices:
        if v.co.z < hip_z:
            wrong = 'L' if v.co.x > 0 else 'R'
            for g in list(v.groups):
                gn = body.vertex_groups[g.group].name
                if gn.endswith('_' + wrong) and ('Leg' in gn or 'Foot' in gn):
                    g.weight = 0.0


def rigid(ob, bone):
    vg = ob.vertex_groups.new(name=bone)
    vg.add(list(range(len(ob.data.vertices))), 1.0, 'REPLACE')


def per_side_rigid(ob, bone_r, bone_l):
    vr = ob.vertex_groups.new(name=bone_r); vl = ob.vertex_groups.new(name=bone_l)
    for v in ob.data.vertices:
        (vr if v.co.x >= 0 else vl).add([v.index], 1.0, 'REPLACE')


def write_colors(ob, face_cols, jit):
    me = ob.data
    for p in me.polygons:
        p.use_smooth = False
    attr = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    cols = np.zeros((len(me.loops), 4), np.float32)
    for p, (col, glow), j in zip(me.polygons, face_cols, jit):
        c = p.center
        blot = 0.5 + 0.5 * math.sin(c.x * 23.0 + c.z * 9.0) * math.sin(c.y * 19.0 - c.z * 13.0)
        k = 1.0 + 0.07 * j - 0.12 * max(0.0, blot - 0.55)
        lin = np.clip(np.array(col) * (1.0 if glow else k), 0, 1) ** 2.2
        for li in p.loop_indices:
            cols[li, :3] = lin; cols[li, 3] = 0.0 if glow else 1.0
    attr.data.foreach_set('color', cols.ravel())
    me.color_attributes.active_color = attr
    mat = bpy.data.materials.get('vcol') or bpy.data.materials.new('vcol')
    me.materials.clear(); me.materials.append(mat)


def to_godot(v):
    return [float(v[0]), float(v[2]), float(-v[1])]


# ------------------------------------------------------------------ main build
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = np.random.default_rng(11)
meta = {'credits': {'sketch': 'Body Sketch 02 by westerly, CC BY 4.0',
                    'bulky': 'Bulky Male Bodybuilder Basemesh by BIGE, CC BY 4.0'}, 'hero_height': HERO_H, 'chars': {}}
prepared = {}
for key in ('sketch', 'bulky'):
    prepared[key] = prepare(key)

for name, ch in CHARS.items():
    cfg = SOURCES[ch['src']]
    src, lm0 = prepared[ch['src']]
    sc = SCHEMES[ch['scheme']]
    Hc = ch['H']
    ob = src.copy(); ob.data = src.data.copy(); link(ob); ob.hide_set(False)
    ob.name = name
    Q = shape(verts(ob), lm0, cfg, ch['build'], ch['belly'])
    set_verts(ob, Q)
    lm = {k: (v.copy() if isinstance(v, np.ndarray) else v) for k, v in lm0.items()}
    # shoulder top and belt front, measured on the shaped body
    near = Q[(np.abs(Q[:, 0] - lm['shoulder'][0] * 0.85) < 0.02) & (np.abs(Q[:, 1] - lm['shoulder'][1]) < 0.03)]
    lm['shoulder_top'] = np.array([lm['shoulder'][0] * 0.85, lm['shoulder'][1], float(near[:, 2].max()) if len(near) else lm['shoulder'][2] + 0.03])
    bq = Q[(np.abs(Q[:, 2] - sum(cfg['belt']) * 0.5) < 0.025) & (np.abs(Q[:, 0]) < 0.04)]
    lm['belt_front_y'] = float(bq[:, 1].max())
    cq = Q[(np.abs(Q[:, 2] - cfg['chest']) < 0.03) & (np.abs(Q[:, 0] + 0.06) < 0.03)]
    lm['medal_l'] = np.array([-0.06, float(cq[:, 1].max()), cfg['chest']])  # his left pec front
    regions = paint_regions(ob, lm, cfg, sc, rng)
    jit = rng.uniform(-1, 1, len(ob.data.polygons))
    write_colors(ob, regions, jit)
    parts = [ob]
    # accessories
    hob, hcols = hat(ch['hat'], lm, sc)
    bpy.ops.object.select_all(action='DESELECT')
    hob.select_set(True); bpy.context.view_layer.objects.active = hob
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bob, bcols = boards(lm, sc['boards'], 1.0 if ch['src'] == 'sketch' else 1.25, epaulettes=ch['scheme'] == 'boss')
    kob, kcols = buckle(lm, cfg, sc['buckle'])
    for acc in (hob, bob, kob):
        write_colors(acc, acc_colours(acc), rng.uniform(-0.5, 0.5, len(acc.data.polygons)))
    parts += [hob, bob, kob]
    meta_c = dict(src=ch['src'], height=Hc, scheme=ch['scheme'], hat=ch['hat'])
    # scale everything from unit height to Hc
    for o in parts:
        set_verts(o, verts(o) * Hc)
    L = {k: (v * Hc if isinstance(v, np.ndarray) else v * Hc) for k, v in lm.items()}
    arm = make_armature(L, 'Rig')
    skin(ob, arm, L)
    rigid(hob, 'Head'); rigid(kob, 'Hips'); rigid(bob, 'Chest')
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    for md in list(ob.modifiers):
        ob.modifiers.remove(md)
    ob.parent = None
    md = ob.modifiers.new('Armature', 'ARMATURE'); md.object = arm
    ob.parent = arm
    tris = len(ob.data.polygons)
    path = os.path.join(OUT, f'{name}.glb')
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True); arm.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
                              export_skins=True, export_animations=False, export_apply=False,
                              export_vertex_color='ACTIVE', export_normals=True,
                              export_yup=True, export_materials='EXPORT')
    meta_c.update(tris=tris, eyes=to_godot(L['eyes']), mouth=to_godot(L['mouth']), head_top=to_godot(L['head_top']),
                  shoulder_r=to_godot(L['shoulder']), wrist_r=to_godot(L['wrist']), medal_l=to_godot(L['medal_l']),
                  chest=to_godot(L['chest']), head_r=float(L['head_rx']))
    meta['chars'][name] = meta_c
    print('built', name, 'tris', tris, flush=True)
    if PREVIEW:
        sc_ = bpy.context.scene
        for o in sc_.objects:
            o.hide_render = o not in (ob,)
        cam = bpy.data.objects.get('pcam')
        if cam is None:
            cd = bpy.data.cameras.new('pcam'); cd.type = 'ORTHO'
            cam = link(bpy.data.objects.new('pcam', cd))
        cam.data.ortho_scale = Hc * 1.25
        sc_.camera = cam
        sc_.render.engine = 'BLENDER_WORKBENCH'
        sc_.display.shading.color_type = 'VERTEX'
        sc_.display.shading.light = 'STUDIO'
        sc_.render.resolution_x, sc_.render.resolution_y = 520, 640
        for vn, yaw, zc, os_ in (('front', 0, 0.55, 1.25), ('q34', -35, 0.55, 1.25), ('back', 180, 0.55, 1.25), ('head', -25, 0.82, 0.5)):
            a = math.radians(yaw)
            cam.data.ortho_scale = Hc * os_
            cam.location = (math.sin(a) * 6, math.cos(a) * 6, Hc * zc)
            cam.rotation_euler = (math.radians(90), 0, math.radians(180) - a)
            sc_.render.filepath = os.path.join(PREVIEW, f'{name}_{vn}.png')
            bpy.ops.render.render(write_still=True)
    ob.hide_set(True); ob.hide_render = True

# ------------------------------------------------------------------ weapons (origin = right-hand grip, barrel +Y)
WOOD = (0.45, 0.24, 0.11); GUNMETAL = (0.13, 0.13, 0.14)


def export_static(ob, path):
    write_colors(ob, acc_colours(ob), np.zeros(len(ob.data.polygons)))
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_skins=False,
                              export_animations=False, export_vertex_color='ACTIVE', export_normals=True,
                              export_yup=True, export_materials='EXPORT')


bm = bmesh.new(); cols = {}
box(bm, cols, GUNMETAL, (0, 0.10, 0.06), (0.045, 0.30, 0.07))            # receiver
box(bm, cols, GUNMETAL, (0, 0.10, 0.10), (0.035, 0.26, 0.018))           # top cover
box(bm, cols, WOOD, (0, 0.33, 0.055), (0.05, 0.17, 0.05))                 # handguard
box(bm, cols, WOOD, (0, 0.33, 0.095), (0.035, 0.14, 0.022))               # gas tube cover
box(bm, cols, GUNMETAL, (0, 0.50, 0.07), (0.018, 0.17, 0.018))            # barrel
box(bm, cols, GUNMETAL, (0, 0.57, 0.072), (0.024, 0.035, 0.024))         # muzzle brake
box(bm, cols, GUNMETAL, (0, 0.43, 0.105), (0.008, 0.012, 0.04))           # front sight
box(bm, cols, WOOD, (0, -0.17, 0.035), (0.04, 0.26, 0.07), rx=math.radians(-8))   # stock
box(bm, cols, WOOD, (0, -0.005, -0.04), (0.035, 0.04, 0.1), rx=math.radians(-18))  # pistol grip
for k in range(3):                                                          # curved magazine
    box(bm, cols, GUNMETAL if k else (0.2, 0.12, 0.06), (0, 0.15 + 0.035 * k, -0.02 - 0.06 * k), (0.032, 0.05, 0.07), rx=math.radians(10 + 14 * k))
ak = new_obj('ak', bm, cols)
export_static(ak, os.path.join(OUT, 'ak.glb'))
bm = bmesh.new(); cols = {}
box(bm, cols, GUNMETAL, (0, 0.06, 0.055), (0.03, 0.17, 0.04))            # slide
box(bm, cols, GUNMETAL, (0, 0.0, -0.025), (0.028, 0.045, 0.1), rx=math.radians(-14))  # grip
box(bm, cols, (0.2, 0.12, 0.06), (0, -0.002, -0.025), (0.031, 0.03, 0.07), rx=math.radians(-14))  # grip panels
box(bm, cols, (0.6, 0.06, 0.05), (0, 0.0, 0.03), (0.012, 0.012, 0.012))   # red star
pistol = new_obj('pistol', bm, cols)
export_static(pistol, os.path.join(OUT, 'pistol.glb'))
meta['weapons'] = {'ak': {'muzzle': to_godot((0, 0.59, 0.072)), 'support': to_godot((0, 0.33, 0.03))},
                   'pistol': {'muzzle': to_godot((0, 0.15, 0.058)), 'support': None}}

json.dump(meta, open(os.path.join(OUT, 'villains_meta.json'), 'w'), indent=1)
print('DONE', flush=True)
