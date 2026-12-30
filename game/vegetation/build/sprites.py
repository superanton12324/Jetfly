# Blender: models small twigs, fronds and grass tufts and renders them to flat sprites (albedo, normal, alpha).
# tools/gd blender -P vegetation/build/sprites.py -- <out dir> [names]
import bpy, sys, os, math, random
from mathutils import Matrix, Vector
argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]; ONLY = argv[1:]
os.makedirs(OUT, exist_ok=True)
SIZE = 512
V, F, C = [], [], []
R = random.Random(1)

def vary(c, a=.25, hue=.08):
    k = 1 + R.uniform(-a, a)
    return tuple(max(0, x * k * (1 + R.uniform(-hue, hue))) for x in c)
def poly(pts, col):
    n = len(V); V.extend(pts); C.extend([col] * len(pts) if not isinstance(col, list) else col); F.append(tuple(range(n, n + len(pts))))
def strip(a, b, w0, w1, col, up=Vector((0, 0, 1))):
    d = (b - a); s = d.cross(up)
    s = s.normalized() if s.length > 1e-6 else Vector((1, 0, 0))
    poly([a - s * w0, a + s * w0, b + s * w1, b - s * w1], col)
def twig(a, b, w0, w1, col=(.045, .032, .022)):
    strip(a, b, w0, w1, vary(col, .15))
OUTLINES = {
    "oval": [(0, 0), (.15, .28), (.4, .5), (.65, .42), (.88, .18), (1, 0)],
    "oak": [(0, 0), (.12, .16), (.24, .36), (.32, .24), (.46, .5), (.56, .32), (.7, .46), (.8, .26), (.92, .26), (1, 0)],
    "maple": [(0, 0), (.08, .3), (.0, .55), (.28, .42), (.4, .72), (.5, .32), (.68, .38), (.72, .18), (1, 0)],
    "birch": [(0, 0), (.1, .3), (.28, .5), (.5, .36), (.75, .16), (1, 0)],
    "long": [(0, 0), (.2, .32), (.5, .5), (.8, .3), (1, 0)],
}
def leaf(kind, p, yaw, ln, wd, col, pitch=0., roll=0., fold=.35, curl=.2):
    m = Matrix.Translation(p) @ Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Rotation(pitch, 4, 'Y') @ Matrix.Rotation(roll, 4, 'X')
    pts = OUTLINES[kind]; dark = tuple(x * .8 for x in col); lite = tuple(x * 1.12 for x in col)
    mid = [m @ Vector((t * ln, 0, -curl * t * t * ln)) for t, _ in pts]
    for s, c in ((1, lite), (-1, dark)):
        edge = [m @ Vector((t * ln, s * w * wd, -curl * t * t * ln + abs(w) * wd * fold)) for t, w in pts]
        for i in range(len(pts) - 1):
            q = [mid[i], mid[i + 1], edge[i + 1], edge[i]]
            poly(q if s > 0 else q[::-1], c)

def cluster(kind, col, n, ln, wd, alt=None, p_alt=0., spread=.98, droop=0.):
    # Several twigs fan out from the lower middle, leaves along them.
    root = Vector((0, -.95, -.25)); left = n
    tw = []
    for i in range(13):
        a = math.pi / 2 + (i - 6) / 6 * 1.75 + R.uniform(-.12, .12)
        r = R.uniform(.75, 1.) * spread
        e = Vector((math.cos(a) * r * .95, -.12 + math.sin(a) * r * .95, R.uniform(-.25, .25)))
        twig(root * .75, e, .012, .004); tw.append(e)
    while left > 0:
        e = tw[left % len(tw)]; t = 1 - R.random() ** 1.5 * .85
        p = (root * .75).lerp(e, t) + Vector((R.gauss(0, .09), R.gauss(0, .09) - droop * R.random(), R.uniform(-.2, .3)))
        if max(abs(p.x), abs(p.y)) > .97 - ln * .55:
            f = (.97 - ln * .55) / max(abs(p.x), abs(p.y)); p.x *= f; p.y *= f
        yaw = math.atan2(e.y + .7, e.x) + R.gauss(0, .9)
        c = vary(alt if alt and R.random() < p_alt else col)
        k = .75 + .45 * (p.z + .2) / .5
        c = tuple(x * k for x in c)
        s = R.uniform(.75, 1.15)
        p = p - Vector((math.cos(yaw), math.sin(yaw), 0)) * ln * s * .5
        leaf(kind, p, yaw, ln * s, wd * s, c, R.uniform(-.5, .5), R.uniform(-.6, .6))
        left -= 1

def spruce():
    col = (.030, .056, .024); tip = (.055, .092, .034)
    twig(Vector((-1, 0, 0)), Vector((.95, 0, 0)), .022, .006)
    x = -.93
    while x < .93:
        for s in (-1, 1):
            l = min(.93, (1.02 - x) * .62 + .06) * R.uniform(.82, 1.05) * min(1, (x + 1.25) * 1.6)
            a = s * R.uniform(.72, .95)
            o = Vector((x, 0, 0)); d = Vector((math.cos(a), math.sin(a), R.uniform(-.12, .06)))
            l = min(l, (.985 - x) / max(d.x, .1), .97 / abs(d.y))
            twig(o, o + d * l, .008, .004)
            t = .02
            while t < l:
                for k in (-1, 1):
                    aa = a + k * R.uniform(.55, .95); nl = R.uniform(.045, .07)
                    p = o + d * t; q = p + Vector((math.cos(aa), math.sin(aa), R.uniform(-.2, .7))) * nl
                    m = (t / l) ** 2; c = vary(tuple(u * (1 - m) + v * m for u, v in zip(col, tip)), .3)
                    strip(p, q, .0085, .004, c)
                t += .0135
        x += .062

def pine():
    col = (.040, .066, .030)
    for i in range(30):
        a = R.uniform(0, 6.283); r = math.sqrt(R.random()) * .74
        o = Vector((math.cos(a) * r, math.sin(a) * r, R.uniform(-.2, .3)))
        twig(Vector((0, -.6, -.3)), o, .012, .006)
        for j in range(85):
            b = R.uniform(0, 6.283); up = R.uniform(-.2, 1.)
            l = R.uniform(.17, .27); q = o + Vector((math.cos(b), math.sin(b), up)) .normalized() * l
            strip(o, q, .0065, .003, vary(tuple(c * (.75 + .5 * (o.z + .2)) for c in col), .3))

def palm():
    col = (.062, .098, .026)
    twig(Vector((-1, 0, .02)), Vector((.93, 0, .02)), .035, .006, (.12, .11, .05))
    n = 58
    for i in range(n):
        x = -.86 + 1.78 * i / (n - 1)
        prof = math.sin(min(1, (x + 1.02) / 1.0) * 1.5) * (1 - max(0, (x - .1) / .95) ** 2.2)
        for s in (-1, 1):
            l = .96 * max(.12, prof) * R.uniform(.9, 1.02); a = s * R.uniform(1.0, 1.2) * (1 - .35 * max(0, x))
            leaf("long", Vector((x, 0, R.uniform(0, .05))), a, l, .062, vary(col, .22), R.uniform(-.1, .15), s * .4, .3, .12)

def tuft(n, col, ln, w, spread, seedheads=None, flowers=None, bend=.35):
    for i in range(n):
        x = R.uniform(-.6, .6) * spread; h = ln * R.uniform(.55, 1.); lean = (x * .55 + R.gauss(0, .22)) * bend * 2
        pts = []; z = R.uniform(-.2, .2)
        for k in range(6):
            t = k / 5; pts.append(Vector((max(-.98, min(.98, x + lean * t * t * h * .9)), -1 + h * t * (1 - .12 * abs(lean) * t), z)))
        c = vary(col, .3)
        for k in range(5):
            t0 = k / 5; t1 = (k + 1) / 5
            strip(pts[k], pts[k + 1], w * (1 - t0 ** 2) + .001, w * (1 - t1 ** 2) + .001, tuple(u * (.5 + .7 * t0) for u in c))
        if seedheads and R.random() < seedheads[1]:
            for k in range(9):
                p = pts[5].lerp(pts[4], k / 8 * .9); leaf("long", p, math.pi / 2 + R.uniform(-.7, .7), .08, .035, vary(seedheads[0]))
        if flowers and R.random() < flowers[1]:
            c = vary(R.choice(flowers[0]), .15); p = pts[5]
            for k in range(9):
                leaf("oval", p, k * .698 + R.random() * .2, flowers[2], flowers[2] * .5, c, -.15, 0, .1)
            for k in range(3): leaf("oval", p + Vector((0, 0, .02)), k * 2.1, .02, .03, (.35, .2, .02))

def yucca():
    for i in range(150):
        a = R.uniform(-.35, math.pi + .35) if i % 5 else R.uniform(0, 6.283)
        l = R.uniform(.7, .98) if math.sin(a) > -.1 else .6
        o = Vector((0, -.12, 0)); e = o + Vector((math.cos(a) * l, math.sin(a) * l * .98, R.uniform(-.4, .4)))
        e.x = max(-.98, min(.98, e.x)); e.y = min(.98, e.y)
        strip(o, e, .03, .003, vary((.095, .118, .055), .3))

def fern():
    for i in range(9):
        a = math.pi / 2 + (i - 4) * .36; L = R.uniform(.85, 1.05)
        for k in range(26):
            t = (k + 2) / 28; p = Vector((math.cos(a) * L * t, -.97 + math.sin(a) * L * t * 1.7 - .5 * t * t * abs(math.cos(a)), i * .03))
            for s in (-1, 1):
                leaf("long", p, a + s * 1.15, .24 * (1 - t) ** .7 + .02, .055, vary((.055, .105, .022), .2), 0, 0, .2)

def willow():
    # Hanging whips with narrow leaves; the sprite is used with its base at the top.
    for i in range(15):
        x0 = R.uniform(-.75, .75); p = Vector((x0 * .75, .97, R.uniform(-.2, .2))); dx = x0 * .02; L = R.uniform(1.1, 1.9); n = int(L / .034)
        for k in range(n):
            q = p + Vector((dx + R.gauss(0, .006), -L / n, 0)); twig(p, q, .006, .005, (.09, .085, .035))
            for s in (-1, 1):
                if abs(q.x) < .9: leaf("long", q, -math.pi / 2 + s * R.uniform(.25, .75), R.uniform(.10, .15), .032, vary((.092, .118, .048), .28), R.uniform(-.3, .3), R.uniform(-.8, .8))
            p = q
def larch():
    twig(Vector((-1, 0, 0)), Vector((.95, 0, 0)), .02, .006); x = -.93
    while x < .93:
        for s in (-1, 1):
            a = s * R.uniform(.7, 1.); d = Vector((math.cos(a), math.sin(a), 0)); l = min(.93, (1.02 - x) * .6 + .08) * R.uniform(.7, 1.05) * min(1, (x + 1.25) * 1.6)
            l = min(l, (.95 - x) / max(d.x, .1), .93 / abs(d.y)); o = Vector((x, 0, 0)); twig(o, o + d * l, .007, .004); t = .03
            while t < l:
                p = o + d * t
                for k in range(11):
                    b = R.uniform(0, 6.283); strip(p, p + Vector((math.cos(b), math.sin(b), R.uniform(-.2, 1.))).normalized() * R.uniform(.035, .06), .006, .003, vary((.165, .150, .034), .3))
                t += .034
        x += .085
def heather():
    for i in range(210):
        x = R.uniform(-.8, .8); h = R.uniform(.5, 1.15) * (1 - .35 * x * x); z = R.uniform(-.3, .3); a = Vector((x * .75, -1, z)); b = a + Vector((x * .35 + R.gauss(0, .08), h, 0)); b.x = max(-.96, min(.96, b.x))
        twig(a, b, .008, .004, (.05, .036, .024))
        for k in range(16):
            t = .35 + .65 * k / 15; p = a.lerp(b, t); c = (.052, .066, .026) if t < .62 or i % 4 == 0 else R.choice([(.190, .060, .130), (.150, .050, .110), (.230, .100, .160)])
            leaf("oval", p, R.uniform(0, 6.283), .045, .035, vary(c, .3))
def maize():
    for i in range(5):
        x = -.72 + .36 * i + R.uniform(-.05, .05); h = R.uniform(1.7, 1.9); a = Vector((x, -1, R.uniform(-.1, .1))); b = a + Vector((R.gauss(0, .02), h, 0)); twig(a, b, .016, .008, (.10, .125, .045))
        for k in range(11):
            t = .08 + .8 * k / 10; p = a.lerp(b, t); s = 1 if k % 2 else -1; L = .5 * math.sin(.5 + 2.2 * t) * R.uniform(.8, 1.1); q = p
            for j in range(6):
                f = (j + 1) / 6; n = p + Vector((s * L * f, L * (.75 * f - 1.05 * f * f), .02 * j)); n.x = max(-.97, min(.97, n.x)); strip(q, n, .058 * (1.1 - j / 6), .058 * (1.1 - f), vary((.062, .104, .026), .2), Vector((0, .25, 1))); q = n
        for k in range(9): strip(b, b + Vector((R.uniform(-.09, .09), R.uniform(.05, .13), 0)), .006, .003, vary((.24, .19, .08)))
def sunflower():
    for i in range(5):
        x = -.72 + .36 * i + R.uniform(-.06, .06); h = R.uniform(1.5, 1.72); a = Vector((x, -1, R.uniform(-.2, .1))); b = a + Vector((R.gauss(0, .03), h, 0)); twig(a, b, .016, .010, (.09, .115, .045))
        for k in range(12):
            leaf("birch", a.lerp(b, .15 + .75 * k / 12), (0 if k % 2 else math.pi) + R.uniform(-.7, .4), R.uniform(.2, .3), .24, vary((.060, .095, .026), .2), R.uniform(-.2, .3), R.uniform(-.5, .5))
        c = b + Vector((0, .02, .3))
        for k in range(20): leaf("long", c, k * .314 + R.uniform(-.1, .1), .19, .055, vary((.62, .36, .015), .15), 0, 0, .1, .0)
        for k in range(14): leaf("oval", c + Vector((0, 0, .03)), k * .45, .085, .06, vary((.060, .032, .014), .3))
def wheat():
    for i in range(150):
        x = R.uniform(-.93, .93); h = R.uniform(1.45, 1.85); z = R.uniform(-.3, .3); a = Vector((x, -1, z)); b = a + Vector((R.gauss(0, .06), h, 0)); b.x = max(-.95, min(.95, b.x))
        c = vary((.230, .172, .072), .25); mid = a.lerp(b, .5); strip(a, mid, .008, .007, tuple(u * .62 for u in c)); strip(mid, b, .007, .005, c)
        if i % 3 == 0: strip(a.lerp(b, .5), a.lerp(b, .55) + Vector((R.uniform(-.14, .14), .1, 0)), .010, .002, tuple(u * .8 for u in c))
        for k in range(8):
            for s in (-1, 1): leaf("long", b - Vector((0, .022 * k, 0)), math.pi / 2 + s * .45, .055, .022, vary((.300, .222, .096), .2))
def shrub_y():
    # Grey-green dome covered with yellow heads: brittlebush of the desert.
    cluster("oval", (.120, .130, .078), 260, .10, .06)
    for i in range(120):
        a = R.uniform(-.2, math.pi + .2); r = R.uniform(.35, .93); c = Vector((math.cos(a) * r, -.12 + math.sin(a) * r * .98, .5))
        for k in range(7): leaf("oval", c, k * .9, .042, .028, vary((.62, .40, .02), .15), 0, 0, .1, 0)
def rush():
    tuft(170, (.052, .082, .030), 1.75, .009, 1.25, ((.10, .06, .03), .25), bend=.10)
def meadow():
    tuft(110, (.074, .108, .030), 1.35, .015, 1.45, None, ([(.55, .54, .50), (.60, .42, .03), (.16, .17, .42), (.50, .20, .30), (.55, .54, .50)], .55, .06))

def rape():
    for i in range(46):
        x = R.uniform(-.85, .85); h = R.uniform(1.35, 1.8); a = Vector((x, -1, R.uniform(-.3, .3))); b = a + Vector((R.gauss(0, .06), h, 0)); b.x = max(-.9, min(.9, b.x)); twig(a, b, .009, .005, (.10, .125, .05))
        for k in range(7): leaf("birch", a.lerp(b, .08 + .55 * k / 7), R.uniform(0, 6.283), R.uniform(.12, .2), .12, vary((.070, .105, .034), .2), R.uniform(-.3, .3), R.uniform(-.5, .5))
        for k in range(26):
            c = b + Vector((R.gauss(0, .055), R.uniform(-.22, .04), .3))
            if abs(c.x) < .95: leaf("oval", c, R.uniform(0, 6.283), .05, .042, vary((.66, .52, .02), .15), 0, 0, .1, 0)
def beet():
    for i in range(60):
        a = R.uniform(-.1, math.pi + .1); o = Vector((R.uniform(-.55, .55), -.98, R.uniform(-.2, .3))); L = R.uniform(.45, .85); twig(o, o + Vector((math.cos(a) * .12, .16, 0)), .014, .01, (.12, .15, .06))
        q = o + Vector((math.cos(a) * .12, .14, 0)); L = min(L, (.97 - abs(q.x)) / max(abs(math.cos(a)), .05)); leaf("birch", q, a, L * .8, .26, vary((.052, .098, .026), .25), R.uniform(-.3, .2), R.uniform(-.7, .7), .3, .3)
def herb():
    # Low broad leaves, nettles and dock with some grass between.
    tuft(60, (.070, .108, .030), 1.2, .013, 1.4, ((.17, .15, .07), .2))
    for i in range(24):
        x = R.uniform(-.8, .8); h = R.uniform(.45, 1.15); a = Vector((x, -1, R.uniform(-.2, .2))); b = a + Vector((R.gauss(0, .09), h, 0)); b.x = max(-.85, min(.85, b.x)); twig(a, b, .008, .004, (.08, .10, .04))
        for k in range(11): leaf("birch", a.lerp(b, .1 + .85 * k / 10), (0 if k % 2 else math.pi) + R.uniform(-.6, .8), min(R.uniform(.10, .19), .95 - abs(b.x) * .9), .10, vary((.062, .104, .030), .25), R.uniform(-.3, .3), R.uniform(-.6, .6))

G = {
 "rape": rape, "beet": beet, "herb": herb,
 "willow": willow, "larch": larch, "heather": heather, "maize": maize, "sunflower": sunflower, "wheat": wheat, "shrub_y": shrub_y, "rush": rush, "meadow": meadow,
 "spruce": spruce, "pine": pine,
 "oak": lambda: cluster("oak", (.056, .086, .023), 185, .23, .19),
 "beech": lambda: cluster("oval", (.060, .100, .027), 230, .19, .15),
 "birch": lambda: cluster("birch", (.085, .118, .032), 260, .15, .15, droop=.2),
 "maple_red": lambda: cluster("maple", (.200, .034, .014), 185, .21, .19, (.30, .090, .018), .3),
 "oak_orange": lambda: cluster("oak", (.270, .098, .018), 185, .23, .19, (.20, .13, .025), .3),
 "birch_gold": lambda: cluster("birch", (.330, .190, .026), 260, .15, .15, (.20, .17, .03), .25, droop=.2),
 "palm": palm,
 "jungle_a": lambda: cluster("long", (.036, .074, .020), 150, .32, .15),
 "jungle_b": lambda: cluster("oval", (.050, .092, .022), 130, .30, .2),
 "sage": lambda: cluster("oval", (.125, .135, .080), 300, .10, .05),
 "bush": lambda: cluster("oval", (.050, .080, .024), 270, .15, .10),
 "yucca": yucca,
 "reed": lambda: tuft(58, (.150, .155, .058), 1.9, .02, 1.3, ((.12, .07, .035), .35), bend=.18),
 "fern": fern,
 "grass": lambda: tuft(150, (.072, .112, .028), 1.5, .017, 1.45, ((.17, .16, .07), .12)),
 "grass_dry": lambda: tuft(130, (.230, .180, .080), 1.6, .014, 1.4, ((.26, .20, .10), .3)),
 "flower_a": lambda: tuft(95, (.072, .112, .028), 1.5, .015, 1.4, None, ([(.62, .60, .55), (.62, .44, .05)], .32, .075)),
 "flower_b": lambda: tuft(95, (.070, .100, .030), 1.5, .015, 1.4, None, ([(.26, .12, .34), (.40, .06, .035)], .32, .07)),
}

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.use_denoising = False
sc.render.resolution_x = sc.render.resolution_y = SIZE; sc.render.film_transparent = True
sc.view_settings.view_transform = 'Raw'
sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_mode = 'RGBA'
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2; cam.location = (0, 0, 5)
sc.collection.objects.link(cam); sc.camera = cam

def material(kind):
    m = bpy.data.materials.new(kind); m.use_nodes = True; t = m.node_tree; t.nodes.clear()
    o = t.nodes.new("ShaderNodeOutputMaterial"); e = t.nodes.new("ShaderNodeEmission"); t.links.new(e.outputs[0], o.inputs[0])
    if kind == "albedo":
        a = t.nodes.new("ShaderNodeAttribute"); a.attribute_name = "Col"
        ao = t.nodes.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = .3; ao.samples = 8
        r = t.nodes.new("ShaderNodeMapRange"); r.inputs["To Min"].default_value = .4; r.inputs["To Max"].default_value = 1.1
        t.links.new(ao.outputs["AO"], r.inputs["Value"])
        s = t.nodes.new("ShaderNodeVectorMath"); s.operation = 'SCALE'
        t.links.new(a.outputs["Color"], s.inputs[0]); t.links.new(r.outputs[0], s.inputs["Scale"]); t.links.new(s.outputs[0], e.inputs[0])
    else:
        g = t.nodes.new("ShaderNodeNewGeometry"); s = t.nodes.new("ShaderNodeVectorMath"); s.operation = 'MULTIPLY_ADD'
        s.inputs[1].default_value = (.5, .5, .5); s.inputs[2].default_value = (.5, .5, .5)
        t.links.new(g.outputs["Normal"], s.inputs[0]); t.links.new(s.outputs[0], e.inputs[0])
    return m
mats = {k: material(k) for k in ("albedo", "normal")}
for name, fn in G.items():
    if ONLY and name not in ONLY: continue
    V.clear(); F.clear(); C.clear(); R.seed(hash(name) if False else sum(map(ord, name)))
    fn()
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V], [], F)
    a = me.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT')
    a.data.foreach_set("color", [x for c in C for x in (*c, 1.)])
    ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob)
    for k, m in mats.items():
        me.materials.clear(); me.materials.append(m)
        sc.render.filepath = os.path.join(OUT, f"{name}_{k}.exr"); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(ob); print("SPRITE", name, len(F), flush=True)
