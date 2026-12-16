"""Build the 5 juice-stage commando meshes as GLB (vertex-coloured, Godot axes).
usage: python build_glb.py SRC_DIR OUT_DIR
Legs locked to stage-0 (director: keep legs the same); red headband."""
import sys, os, json, struct
import numpy as np
SRC, OUT = sys.argv[1], sys.argv[2]
sys.path.insert(0, SRC)
import juice as J
os.makedirs(OUT, exist_ok=True)
# director: legs stay the same across stages
J.KEYS['LM'] = (J.KEYS['LM'][0],) * 2
J.KEYS['L'] = (J.KEYS['L'][0],) * 2
PAL = dict(skin=(0.78, 0.50, 0.36), pants=(0.32, 0.40, 0.30), belt=(0.33, 0.22, 0.12),
           boots=(0.07, 0.06, 0.06), hair=(0.62, 0.25, 0.08), band=(0.85, 0.07, 0.06))
STEP = dict(skin=0.014, pants=0.016, belt=0.01, boots=0.016, hair=0.011, band=0.007)
FLUSH = (0.86, 0.42, 0.30)  # skin flushes redder as juice rises
meta = {}

def to_godot(v):  # src: faces -Y, Z up, right=-X  ->  godot: faces -Z, Y up, right=+X (proper rotation)
    return np.stack([-v[:, 0], v[:, 2], v[:, 1]], 1).astype(np.float32)

def normals(v, f):
    n = np.zeros_like(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3): np.add.at(n, f[:, i], fn)
    l = np.linalg.norm(n, axis=1, keepdims=True); l[l == 0] = 1
    return (n / l).astype(np.float32)

def write_glb(path, prims):
    bin_ = bytearray(); views = []; accs = []; gprims = []
    def add(arr, target, comp, typ, minmax=False):
        nonlocal bin_
        while len(bin_) % 4: bin_ += b'\0'
        off = len(bin_); b = arr.tobytes(); bin_ += b
        views.append(dict(buffer=0, byteOffset=off, byteLength=len(b), target=target))
        a = dict(bufferView=len(views) - 1, componentType=comp, count=int(arr.shape[0]), type=typ)
        if minmax: a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
        accs.append(a); return len(accs) - 1
    for v, f, col in prims:
        n = normals(v, f)
        lin = tuple(float(x) ** 2.2 for x in col)  # glTF vertex colours are linear
        c = np.tile(np.array(lin + (1.0,), np.float32), (len(v), 1))
        attrs = dict(POSITION=add(v, 34962, 5126, 'VEC3', True), NORMAL=add(n, 34962, 5126, 'VEC3'),
                     COLOR_0=add(c, 34962, 5126, 'VEC4'))
        idx = add(f.astype(np.uint32).ravel(), 34963, 5125, 'SCALAR')
        gprims.append(dict(attributes=attrs, indices=idx, material=0))
    while len(bin_) % 4: bin_ += b'\0'
    gl = dict(asset=dict(version='2.0', generator='juice build_glb'), scene=0, scenes=[dict(nodes=[0])],
              nodes=[dict(mesh=0, name='Commando')], meshes=[dict(name='Commando', primitives=gprims)],
              materials=[dict(name='vcol', pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=0.0, roughnessFactor=0.75))],
              buffers=[dict(byteLength=len(bin_))], bufferViews=views, accessors=accs)
    js = json.dumps(gl).encode()
    while len(js) % 4: js += b' '
    with open(path, 'wb') as fh:
        fh.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_)))
        fh.write(struct.pack('<II', len(js), 0x4E4F534A)); fh.write(js)
        fh.write(struct.pack('<II', len(bin_), 0x004E4942)); fh.write(bin_)

for i, j in enumerate([0.0, 0.25, 0.5, 0.75, 1.0]):
    d = J.Body(juice=j, pose='hip', head_yaw=0.0)
    prims = []; tris = 0
    for name, fn in J.REGIONS.items():
        lo, hi = J.bounds(d, name)
        v, f = J.polygonize(fn(d), lo, hi, step=STEP[name])
        if v is None: continue
        col = PAL[name]
        if name == 'skin': col = tuple(a + (b - a) * j * 0.6 for a, b in zip(col, FLUSH))
        prims.append((to_godot(v), f, col)); tris += len(f)
    z = J.landmarks(d); P = J.pose(d)
    g = P['gun']
    meta[i] = dict(juice=j, tris=tris, head_z=float(z['head']), neck_z=float(z['neck']),
                   grip=to_godot(g['grip'][None])[0].tolist(), muzzle=to_godot(g['muzzle'][None])[0].tolist())
    write_glb(os.path.join(OUT, f'commando_stage{i}.glb'), prims)
    print(i, j, tris, flush=True)
json.dump(meta, open(os.path.join(OUT, 'commando_meta.json'), 'w'), indent=1)
