"""Builds the two crates: augment_container.glb (the corporation's end-of-level strongbox) and
steroid_crate.glb (the small green one found inside levels).

usage (from the repo root):
  blender -b --factory-startup -P godot/art/crates/build_crates.py -- godot/art/crates [preview_dir]

All original geometry. Blender axes: x right, z up, front = -y (Godot: front = +z).
The crate's paint is src/paint.png: run paint_crate.py first to change it.
Moving parts are separate nodes with their origin on the hinge: DoorL, DoorR, Core / Lid, Doses.
"""
import bpy, sys, os, math
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index('--') + 1:]
OUT = os.path.abspath(argv[0])
PREVIEW = os.path.abspath(argv[1]) if len(argv) > 1 else None
FONT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../ui/hud_art/Audiowide-Regular.ttf'))
COMPANY = 'OBERGELD HOLDINGS AG'  # placeholder name, change here and rebuild

MATS = {}


def mat(name, color, metal=0.0, rough=0.5, emit=None, strength=0.0, alpha=1.0, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1)
    b.inputs['Metallic'].default_value = metal
    b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = coat
    b.inputs['Coat Roughness'].default_value = 0.08
    if emit:
        b.inputs['Emission Color'].default_value = (*emit, 1)
        b.inputs['Emission Strength'].default_value = strength
    if alpha < 1.0:
        b.inputs['Alpha'].default_value = alpha
        m.surface_render_method = 'BLENDED'
    MATS[name] = m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    mat('lacquer', (0.012, 0.012, 0.016), 0.25, 0.2, coat=1.0)
    mat('lacquer2', (0.03, 0.03, 0.038), 0.3, 0.32, coat=0.6)
    mat('gold', (0.95, 0.62, 0.2), 0.85, 0.24, (0.5, 0.27, 0.05), 0.12)
    mat('steel', (0.62, 0.64, 0.68), 0.85, 0.3)
    mat('crimson', (0.3, 0.008, 0.014), 0.0, 0.85)
    mat('ruby', (0.8, 0.01, 0.03), 0.2, 0.1, (1.0, 0.03, 0.04), 1.6)
    mat('velvet', (0.16, 0.006, 0.014), 0.0, 0.9)
    mat('strip', (1, 0.9, 0.7), 0.0, 0.5, (1.0, 0.8, 0.5), 3.0)
    mat('core', (0.1, 0.6, 1.0), 0.0, 0.3, (0.04, 0.5, 1.0), 1.5)
    mat('glass', (0.75, 0.95, 1.0), 0.0, 0.05, alpha=0.22)
    mat('green', (0.07, 0.4, 0.1), 0.15, 0.42, coat=0.3)
    mat('foam', (0.02, 0.022, 0.02), 0.0, 0.95)
    mat('juice', (0.3, 1.0, 0.25), 0.0, 0.2, (0.2, 1.0, 0.15), 2.5)


class Part:
    """Collects bevelled pieces, then joins them into one object per moving part."""
    def __init__(self, name, origin=(0, 0, 0)):
        self.name, self.origin, self.objs = name, Vector(origin), []

    def _take(self, o, m, bevel, segs=2):
        if bevel > 0:
            b = o.modifiers.new('b', 'BEVEL')
            b.width, b.segments, b.limit_method = bevel, segs, 'ANGLE'
            b.angle_limit = math.radians(40)
            b.harden_normals = False
        o.data.materials.clear()
        o.data.materials.append(MATS[m])
        self.objs.append(o)
        return o

    def box(self, c, s, m, bevel=0.02, rot=(0, 0, 0)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot)
        o = bpy.context.object
        o.scale = s
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        return self._take(o, m, min(bevel, min(s) * 0.45))

    def cyl(self, c, r, h, m, axis='z', bevel=0.01, n=24, r2=None):
        rot = {'z': (0, 0, 0), 'x': (0, math.pi / 2, 0), 'y': (math.pi / 2, 0, 0)}[axis]
        bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=h, location=c, rotation=rot)
        return self._take(bpy.context.object, m, bevel)

    def ball(self, c, r, m, n=16):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=n, ring_count=n // 2, radius=r, location=c)
        return self._take(bpy.context.object, m, 0)

    def prism(self, pts, y0, y1, m, bevel=0.008):
        """Outline in the x-z plane pushed from y0 (front) to y1."""
        n = len(pts)
        v = [(x, y0, z) for x, z in pts] + [(x, y1, z) for x, z in pts]
        area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
        f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
        if area < 0:
            f = [tuple(reversed(q)) for q in f]
        me = bpy.data.meshes.new('p')
        me.from_pydata(v, [], f)
        me.update()
        o = bpy.data.objects.new('p', me)
        bpy.context.collection.objects.link(o)
        return self._take(o, m, bevel, 1)

    def tube(self, pts, r, m, n=8):
        cu = bpy.data.curves.new('t', 'CURVE')
        cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.use_fill_caps = '3D', r, n // 4, True
        s = cu.splines.new('POLY')
        s.points.add(len(pts) - 1)
        for i, p in enumerate(pts):
            s.points[i].co = (*p, 1)
        return self._curve(cu, m)

    def text(self, body, c, size, m, depth=0.012, width=None):
        cu = bpy.data.curves.new('txt', 'FONT')
        cu.body, cu.size, cu.extrude, cu.bevel_depth = body, size, depth, 0.003
        cu.align_x, cu.align_y, cu.resolution_u = 'CENTER', 'CENTER', 3
        cu.font = bpy.data.fonts.load(FONT, check_existing=True)
        o = self._curve(cu, m, False)
        if width:
            k = width / o.dimensions.x
            o.data.transform(Matrix.Scale(k, 4))
        o.data.transform(Matrix.Rotation(math.pi / 2, 4, 'X'))
        o.location = c
        return o

    def _curve(self, cu, m, _keep=True):
        o = bpy.data.objects.new('c', cu)
        bpy.context.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o
        for q in bpy.context.selected_objects:
            q.select_set(False)
        o.select_set(True)
        bpy.ops.object.convert(target='MESH')
        return self._take(bpy.context.object, m, 0)

    def done(self, parent=None):
        for q in bpy.context.selected_objects:
            q.select_set(False)
        for o in self.objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = self.objs[0]
        bpy.ops.object.convert(target='MESH')  # applies the bevels
        bpy.ops.object.join()
        o = bpy.context.object
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        o.data.transform(Matrix.Translation(-self.origin))
        o.location = self.origin
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
        o.name = o.data.name = self.name
        if parent:
            o.parent = parent
        return o


def arc(r0, r1, a0, a1, n=14, cx=0.0, cz=0.0):
    a = [math.radians(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
    return [(cx + r1 * math.cos(t), cz + r1 * math.sin(t)) for t in a] + [(cx + r0 * math.cos(t), cz + r0 * math.sin(t)) for t in reversed(a)]


# ------------------------------------------------------------------ the corporation's container
W, D, H, BASE = 4.4, 2.4, 2.95, 0.2


def emblem(p, s, y, cx, cz, k=1.0):
    """One half (s = -1 left, +1 right) of the company crest: a ring, three claws, a ruby eye."""
    a0, a1 = (-90, 90) if s > 0 else (90, 270)
    g = 0.012
    sh = lambda pts: [(max(x, cx + g) if s > 0 else min(x, cx - g), z) for x, z in pts]
    p.prism(sh(arc(0, 0.62 * k, a0, a1, 20, cx, cz)), y - 0.03, y, 'lacquer', 0.006)
    p.prism(sh(arc(0.53 * k, 0.62 * k, a0, a1, 20, cx, cz)), y - 0.075, y - 0.02, 'gold', 0.01)
    p.prism(sh(arc(0.46 * k, 0.485 * k, a0, a1, 20, cx, cz)), y - 0.05, y - 0.02, 'gold', 0.004)
    # claws sweep down from the crown to a point
    for x0, x1, top, tip in [(0.0, 0.085, 0.4, -0.42), (0.13, 0.22, 0.31, -0.28), (0.265, 0.345, 0.2, -0.12)]:
        pts = [(x0, top), (x1, top - 0.07), (x1 * 0.92, tip * 0.3), (x0 if x0 == 0 else x0 * 0.85, tip)]
        if x0 == 0:
            pts = [(0, top), (x1, top - 0.1), (x1, -0.2), (0, tip)]
        p.prism(sh([(cx + s * x * k, cz + z * k) for x, z in pts]), y - 0.07, y - 0.02, 'gold', 0.008)
    eye = [(0, 0.125), (0.06, 0.06), (0.06, -0.0), (0, -0.065)]
    p.prism(sh([(cx + s * x * k, cz + z * k) for x, z in eye]), y - 0.1, y - 0.02, 'ruby', 0.01)


def build_container():
    reset()
    b = Part('Body')
    x, y = W / 2, D / 2
    z0, z1 = BASE, BASE + H
    # plinth: black slab, gold band
    b.box((0, 0, 0.1), (W + 0.6, D + 0.6, 0.2), 'lacquer', 0.03)
    b.box((0, 0, 0.14), (W + 0.63, D + 0.63, 0.025), 'gold', 0.006)
    # shell, hollow inside
    t = 0.12
    b.box((0, y - t / 2, (z0 + z1) / 2), (W - 0.1, t, H - 0.05), 'lacquer')
    for s in (-1, 1):
        b.box((s * (x - t / 2), 0, (z0 + z1) / 2), (t, D - 0.1, H - 0.05), 'lacquer')
        # fluted flanks, like a shipping container that went to finishing school
        for i in range(9):
            b.box((s * x, -y + 0.32 + i * (D - 0.64) / 8, (z0 + z1) / 2), (0.07, 0.11, H - 0.6), 'lacquer2', 0.025)
        b.box((s * (x + 0.03), 0, z0 + H * 0.5), (0.045, D - 0.5, 0.05), 'gold', 0.012)
    b.box((0, 0, z1 - t / 2), (W - 0.1, D - 0.1, t), 'lacquer')
    for i in range(7):
        b.box((-x + 0.5 + i * (W - 1.0) / 6, 0, z1), (0.2, D - 0.5, 0.07), 'lacquer2', 0.025)
    b.box((0, 0, z0 + 0.04), (W - 0.1, D - 0.1, 0.08), 'lacquer')
    # frame: posts and beams edged in gold, steel corner castings
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((sx * (x - 0.07), sy * (y - 0.07), (z0 + z1) / 2), (0.2, 0.2, H), 'lacquer2', 0.04)
            b.box((sx * (x + 0.035), sy * (y + 0.035), (z0 + z1) / 2), (0.035, 0.035, H - 0.5), 'gold', 0.01)
            for zz in (z0 + 0.12, z1 - 0.1):
                b.box((sx * (x - 0.06), sy * (y - 0.06), zz), (0.3, 0.3, 0.26), 'gold', 0.035)
                b.box((sx * (x - 0.06), sy * (y + 0.085), zz), (0.1, 0.03, 0.15), 'lacquer', 0.014)
                b.box((sx * (x + 0.085), sy * (y - 0.06), zz), (0.03, 0.1, 0.15), 'lacquer', 0.014)
        b.box((sx * (x - 0.07), 0, z1 - 0.08), (0.18, D - 0.3, 0.18), 'lacquer2', 0.03)
    for sy in (-1, 1):
        b.box((0, sy * (y - 0.07), z1 - 0.1), (W - 0.3, 0.2, 0.3), 'lacquer2', 0.03)
        b.box((0, sy * (y + 0.03), z1 - 0.235), (W - 0.6, 0.04, 0.03), 'gold', 0.008)
        b.box((0, sy * (y + 0.03), z1 + 0.035), (W - 0.6, 0.04, 0.03), 'gold', 0.008)
    b.box((0, -y + 0.06, z0 + 0.08), (W - 0.3, 0.2, 0.12), 'lacquer2', 0.02)
    b.text(COMPANY, (0, -y - 0.04, z1 - 0.1), 0.2, 'gold', 0.01, 2.7)
    # inside: lit velvet niche with gold fillets
    iy, ih = y - t - 0.08, z1 - 0.3
    b.box((0, iy, (z0 + ih) / 2 + 0.05), (W - 0.36, 0.05, ih - z0 - 0.1), 'velvet', 0.01)
    for s in (-1, 1):
        b.box((s * (x - 0.2), 0.1, (z0 + ih) / 2 + 0.05), (0.05, D - 0.5, ih - z0 - 0.1), 'velvet', 0.01)
        for k in (0.75, 1.5):
            b.box((s * k, iy - 0.035, (z0 + ih) / 2 + 0.05), (0.05, 0.03, ih - z0 - 0.15), 'strip', 0.008)
            b.box((s * (k + 0.06), iy - 0.035, (z0 + ih) / 2 + 0.05), (0.03, 0.045, ih - z0 - 0.15), 'gold', 0.008)
    b.box((0, 0.1, z0 + 0.1), (W - 0.4, D - 0.5, 0.04), 'crimson', 0.01)
    b.box((0, 0.1, ih + 0.02), (W - 0.36, D - 0.45, 0.05), 'lacquer', 0.01)
    b.box((0, -0.15, ih - 0.02), (W - 0.6, 0.08, 0.04), 'strip', 0.01)
    # pedestal
    b.cyl((0, 0.1, z0 + 0.2), 0.5, 0.18, 'lacquer', n=8, bevel=0.03)
    b.cyl((0, 0.1, z0 + 0.5), 0.27, 0.5, 'lacquer2', n=8, bevel=0.02)
    for i in range(8):
        a = math.radians(22.5 + i * 45)
        b.cyl((0.275 * math.cos(a), 0.1 + 0.275 * math.sin(a), z0 + 0.5), 0.022, 0.46, 'gold', n=8, bevel=0)
    b.cyl((0, 0.1, z0 + 0.8), 0.28, 0.14, 'gold', r2=0.42, n=8, bevel=0.015)
    b.cyl((0, 0.1, z0 + 0.89), 0.4, 0.05, 'lacquer', n=8, bevel=0.015)
    b.cyl((0, 0.1, z0 + 0.925), 0.3, 0.02, 'strip', n=24, bevel=0)
    # red carpet and rope posts: this is a delivery for somebody important
    b.box((0, -y - 1.65, 0.015), (1.9, 2.7, 0.03), 'crimson', 0.008)
    for s in (-1, 1):
        b.box((s * 0.87, -y - 1.65, 0.018), (0.06, 2.7, 0.032), 'gold', 0.006)
        posts = [-y - 0.75, -y - 2.75]
        for py in posts:
            b.cyl((s * 1.3, py, 0.03), 0.19, 0.06, 'gold', bevel=0.02)
            b.cyl((s * 1.3, py, 0.5), 0.032, 0.9, 'gold', n=12, bevel=0)
            b.cyl((s * 1.3, py, 0.95), 0.06, 0.07, 'gold', n=16, bevel=0.012)
            b.ball((s * 1.3, py, 1.04), 0.07, 'gold')
        rope = []
        for i in range(13):
            f = i / 12
            rope.append((s * 1.3, posts[0] + (posts[1] - posts[0]) * f, 0.9 - 0.32 * (1 - (2 * f - 1) ** 2)))
        b.tube(rope, 0.038, 'crimson')
    root = b.done()

    # doors: hinged at the outer edge, crest split down the middle
    dw, dh, dz = x - 0.19, H - 0.46, z0 + 0.15
    for s, name in ((-1, 'DoorL'), (1, 'DoorR')):
        hx, yf = s * (x - 0.18), -y - 0.0
        d = Part(name, (hx, yf + 0.05, dz))
        mx, mz = s * dw / 2, dz + dh / 2
        d.box((mx, yf + 0.05, mz), (dw - 0.012, 0.09, dh), 'lacquer', 0.015)
        for i in range(7):
            d.box((s * (0.2 + i * (dw - 0.4) / 6), yf - 0.005, mz), (0.12, 0.06, dh - 0.3), 'lacquer2', 0.022)
        for zz in (dz + 0.07, dz + dh - 0.07):
            d.box((mx, yf - 0.01, zz), (dw - 0.06, 0.05, 0.035), 'gold', 0.008)
        d.box((s * (dw - 0.05), yf - 0.01, mz), (0.035, 0.05, dh - 0.14), 'gold', 0.008)
        # locking rods with cams and a handle
        for rx in (0.82, 1.62):
            d.cyl((s * rx, yf - 0.085, mz), 0.03, dh - 0.06, 'gold', n=14, bevel=0)
            for zz in (dz + 0.2, dz + dh - 0.2, mz - 0.62, mz + 0.62):
                d.box((s * rx, yf - 0.07, zz), (0.16, 0.08, 0.08), 'steel', 0.015)
            d.box((s * (rx - 0.17), yf - 0.12, mz - 0.45), (0.4, 0.03, 0.05), 'gold', 0.012)
        emblem(d, s, yf - 0.03, 0.0, mz + 0.1, 1.06)
        d.done(root)

    c = Part('Core', (0, 0.1, z0 + 1.38))
    cz = z0 + 1.38
    c.cyl((0, 0.1, cz), 0.085, 0.4, 'core', n=12, bevel=0.03)
    for zz, flip in ((cz - 0.3, 1), (cz + 0.3, -1)):
        c.cyl((0, 0.1, zz), 0.2, 0.09, 'gold', n=12, bevel=0.018)
        c.cyl((0, 0.1, zz + flip * 0.07), 0.14 if flip > 0 else 0.1, 0.06, 'gold', n=12, bevel=0.01, r2=0.1 if flip > 0 else 0.14)
        c.cyl((0, 0.1, zz - flip * 0.07), 0.1, 0.06, 'steel', n=12, bevel=0.012)
    for i in range(4):
        a = math.radians(45 + i * 90)
        c.cyl((0.175 * math.cos(a), 0.1 + 0.175 * math.sin(a), cz), 0.014, 0.56, 'gold', n=8, bevel=0)
    c.cyl((0, 0.1, cz), 0.155, 0.52, 'glass', n=20, bevel=0)
    c.done(root)
    return root


# ------------------------------------------------------------------ the little green one
# Regions of src/paint.png in metres (x, y from the top left): see paint_crate.py.
ATLAS = dict(front=(0.0, 0.0, 1.0, 0.56), side=(1.0, 0.0, 0.6, 0.56), top=(0.0, 0.56, 1.0, 0.6), inside=(1.0, 0.56, 0.6, 0.6))


def wrap_paint(o, half_w, half_d):
    """Project the paint job straight onto each face, so bands and stencils run over the ribs."""
    me = o.data
    uv = me.uv_layers.get('UVMap') or me.uv_layers.new(name='UVMap')
    for p in me.polygons:
        n, c = p.normal, p.center + Vector(o.location)
        ax = max(range(3), key=lambda i: abs(n[i]))
        inner = (ax == 0 and c.x * n.x < 0) or (ax == 1 and c.y * n.y < 0) or (ax == 2 and n.z < 0)
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co + Vector(o.location)
            if inner:
                r, a, b = ATLAS['inside'], abs(v.x) + 0.02, abs(v.y) + v.z * 0.5 if ax != 1 else v.z
            elif ax == 1:
                r, a, b = ATLAS['front'], 0.5 + v.x * (1 if n.y < 0 else -1), 0.555 - v.z
            elif ax == 0:
                r, a, b = ATLAS['side'], 0.3 + v.y * (1 if n.x > 0 else -1), 0.555 - v.z
            else:
                r, a, b = ATLAS['top'], 0.5 + v.x, 0.3 - v.y
            a, b = min(max(a, 0.004), r[2] - 0.004), min(max(b, 0.004), r[3] - 0.004)
            uv.data[li].uv = ((r[0] + a) / 1.6, 1.0 - (r[1] + b) / 1.16)


def build_crate():
    """A worn olive ammo crate: pressed ribs, yellow band, stencils and a syringe plate, with a
    thin hinged lid and four fat syringes lying in it like rockets."""
    reset()
    paint = MATS['green']
    paint.name = 'paint'
    nt = paint.node_tree
    tex = nt.nodes.new('ShaderNodeTexImage')
    tex.image = bpy.data.images.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'src/paint.png'))
    bsdf = nt.nodes['Principled BSDF']
    nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.72
    bsdf.inputs['Metallic'].default_value = 0.1
    bsdf.inputs['Coat Weight'].default_value = 0.0
    mat('iron', (0.09, 0.095, 0.075), 0.5, 0.5)
    b = Part('Body')
    w, d, h, t = 0.94, 0.54, 0.47, 0.03
    x, y, zm = w / 2, d / 2, h / 2 + 0.01
    for s in (-1, 1):
        b.box((s * (x - t / 2), 0, zm), (t, d, h), 'green', 0.006)
        b.box((0, s * (y - t / 2), zm), (w, t, h), 'green', 0.006)
        # raised frame and pressed ribs round the recessed panels
        for zz in (0.04, h - 0.02):
            b.box((0, s * (y + 0.004), zz), (w + 0.01, 0.022, 0.05), 'green', 0.005)
            b.box((s * (x + 0.004), 0, zz), (0.022, d + 0.01, 0.05), 'green', 0.005)
        for xx in (-x + 0.03, -0.155, 0.155, x - 0.03):
            b.box((xx, s * (y + 0.004), zm), (0.045, 0.022, h - 0.01), 'green', 0.007)
        for yy in (-y + 0.03, y - 0.03):
            b.box((s * (x + 0.004), yy, zm), (0.022, 0.045, h - 0.01), 'green', 0.007)
        # sunk carry handle
        b.box((s * (x + 0.005), 0.1, 0.38), (0.018, 0.2, 0.1), 'iron', 0.006)
        b.box((s * (x + 0.02), 0.1, 0.395), (0.022, 0.15, 0.024), 'green', 0.007)
    b.box((0, 0, 0.03), (w - 0.02, d - 0.02, 0.04), 'iron', 0.004)
    b.box((0, 0, 0.2), (w - 0.06, d - 0.06, 0.16), 'foam', 0.004)
    for s in (-1, 1):  # cradles the syringes lie in
        b.box((s * 0.22, 0, 0.3), (0.05, d - 0.07, 0.05), 'iron', 0.006)
    zl = h + 0.012
    for sx in (-0.3, 0.3):
        b.box((sx, -y - 0.014, zl - 0.07), (0.05, 0.02, 0.06), 'iron', 0.005)
        b.cyl((sx, y + 0.012, zl), 0.013, 0.11, 'iron', axis='x', n=10, bevel=0.003)
    root = b.done()
    wrap_paint(root, x, y)

    l = Part('Lid', (0, y + 0.004, zl))
    l.box((0, 0, zl + 0.022), (w + 0.03, d + 0.03, 0.03), 'green', 0.007)
    for s in (-1, 1):
        l.box((0, s * (y + 0.008), zl + 0.004), (w + 0.03, 0.016, 0.045), 'green', 0.004)
        l.box((s * (x + 0.008), 0, zl + 0.004), (0.016, d + 0.03, 0.045), 'green', 0.004)
        l.box((s * 0.19, 0, zl + 0.04), (0.05, d + 0.01, 0.014), 'green', 0.005)
    for sx in (-0.3, 0.3):
        l.box((sx, -y - 0.026, zl - 0.018), (0.034, 0.014, 0.085), 'steel', 0.005)
        l.cyl((sx, -y - 0.036, zl - 0.04), 0.009, 0.05, 'steel', axis='x', n=8, bevel=0)
    lid = l.done(root)
    wrap_paint(lid, x, y)

    v = Part('Doses', (0, 0, 0.36))
    for yy, zz, s in ((-0.17, 0.365, 1), (-0.055, 0.365, -1), (0.06, 0.365, 1), (0.175, 0.365, -1)):
        v.cyl((0, yy, zz), 0.046, 0.4, 'juice', axis='x', n=16, bevel=0.008)
        for k in (-0.2, -0.07, 0.07, 0.2):
            v.cyl((s * k, yy, zz), 0.05, 0.022, 'iron', axis='x', n=16, bevel=0.004)
        v.cyl((s * 0.24, yy, zz), 0.05, 0.07, 'steel', axis='x', n=16, r2=0.02, bevel=0) if s > 0 else \
            v.cyl((s * 0.24, yy, zz), 0.02, 0.07, 'steel', axis='x', n=16, r2=0.05, bevel=0)
        v.cyl((s * 0.33, yy, zz), 0.006, 0.13, 'steel', axis='x', n=6, bevel=0)
        v.cyl((s * -0.28, yy, zz), 0.014, 0.16, 'steel', axis='x', n=8, bevel=0)
        v.cyl((s * -0.36, yy, zz), 0.042, 0.018, 'iron', axis='x', n=16, bevel=0.004)
    v.done(root)
    return root


def export(root, name):
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == 'MESH' for p in o.data.polygons)
    print('CRATES: %s %d tris' % (name, tris))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + '.glb'), export_format='GLB', export_apply=True,
                              export_yup=True, export_animations=False, export_texcoords=name == 'steroid_crate')


def preview(name, cam, look, opened):
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x, sc.render.resolution_y = 1100, 760
    w = bpy.data.worlds.new('w')
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.1, 0.11, 0.13, 1)
    sc.world = w
    for loc, e, size in (((4, -6, 5), 500, 3), ((-5, -4, 3), 250, 2)):
        l = bpy.data.lights.new('l', 'AREA')
        l.energy, l.size = e, size
        o = bpy.data.objects.new('l', l)
        o.location = loc
        o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(o)
    c = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    c.location = cam
    c.rotation_euler = (Vector(look) - Vector(cam)).to_track_quat('-Z', 'Y').to_euler()
    sc.collection.objects.link(c)
    sc.camera = c
    for o, r in opened.items():
        bpy.data.objects[o].rotation_euler = r
    sc.render.filepath = os.path.join(PREVIEW, name + '.png')
    bpy.ops.render.render(write_still=True)


for build, name, cam, look, opened in (
        (build_container, 'augment_container', (3.2, -7.2, 2.6), (0, -0.6, 1.4), {'DoorL': (0, 0, math.radians(-115)), 'DoorR': (0, 0, math.radians(115))}),
        (build_crate, 'steroid_crate', (-1.0, -1.65, 1.15), (0, 0, 0.3), {'Lid': (math.radians(-105), 0, 0)})):
    r = build()
    export(r, name)
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
        preview(name + '_shut', cam, look, {})
        preview(name + '_open', cam, look, opened)
