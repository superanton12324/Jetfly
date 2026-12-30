"""Paints the skin of an aircraft: every texel knows its place in space, its part and its place on the part.
Works on flat lists of texels (only the used ones), so all functions take and give arrays."""
import bpy, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..', '..', 'jet', 'build')); sys.dont_write_bytecode = True
import png
import airlib as A
f32 = np.float32
def sm(a, b, x): t = np.clip((x - a)/(b - a), 0, 1); return t*t*(3 - 2*t)
_rng = np.random.default_rng(7); LAT = _rng.random((64, 64, 64), np.float32)
def noise(p, s):
    q = p*np.asarray(s, f32); i = np.floor(q).astype(np.int32); f = q - i; f = f*f*(3 - 2*f); i &= 63; j = (i + 1) & 63; o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): o = o + (f[:, 0] if a else 1 - f[:, 0])*(f[:, 1] if b else 1 - f[:, 1])*(f[:, 2] if c else 1 - f[:, 2])*LAT[(j if a else i)[:, 0], (j if b else i)[:, 1], (j if c else i)[:, 2]]
    return o
def fbm(p, s, n=3): s = np.asarray(s, f32); return sum(noise(p + 7.3*k, s*2.03**k)*.5**k for k in range(n))/sum(.5**k for k in range(n))

FONTS = {'din': '/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf', 'round': '/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf', 'alt': '/System/Library/Fonts/Supplemental/DIN Alternate Bold.ttf'}
def text(s, font='din', h=192, space=1., shear=0.):
    """White letters on nothing: (alpha picture with row 0 at the bottom, width / height). Height = capital letters."""
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = s; cu.font = bpy.data.fonts.load(FONTS[font], check_existing=True); cu.space_character = space; cu.shear = shear; cu.resolution_u = 6; o = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.update()
    me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); me.calc_loop_triangles(); v = np.array([q.co[:2] for q in me.vertices]); t = np.array([q.vertices[:] for q in me.loop_triangles]); lo, hi = v.min(0), v.max(0); k = h/(hi[1] - lo[1]); v = (v - lo)*k*2; bpy.data.objects.remove(o)
    return fill(v, t, int((hi[0] - lo[0])*k) + 1, h)
def fill(v, t, w, h):
    """Triangles (points at twice the size) to a soft picture."""
    im = np.zeros((h*2, w*2), f32)
    for a, b, c in v[t]:
        x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int), 0); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 1; X, Y = np.meshgrid(np.arange(x0, min(x1, w*2)) + .5, np.arange(y0, min(y1, h*2)) + .5)
        d = (b[0]-a[0])*(c[1]-a[1]) - (c[0]-a[0])*(b[1]-a[1])
        if abs(d) < 1e-9 or not X.size: continue
        p = ((X-a[0])*(c[1]-a[1]) - (c[0]-a[0])*(Y-a[1]))/d; q = ((b[0]-a[0])*(Y-a[1]) - (X-a[0])*(b[1]-a[1]))/d; m = (p >= -1e-3) & (q >= -1e-3) & (p + q <= 1.001); im[y0:y0+m.shape[0], x0:x0+m.shape[1]][m] = 1
    im = (im[::2, ::2] + im[1::2, ::2] + im[::2, 1::2] + im[1::2, 1::2])/4; return im, w/h
def poly(points, w, h):
    """Closed outline in 0..1 to a soft picture."""
    from mathutils.geometry import tessellate_polygon
    from mathutils import Vector
    p = np.array(points)*(w*2, h*2); return fill(p, np.array(tessellate_polygon([[Vector((*q, 0)) for q in p]])), w, h)

class Skin:
    def __init__(s, pl, data):
        s.pl = pl; s.W, s.H = pl.size; s.idx, B, s.id = A.raster(data, s.W, s.H); s.P, s.N, s.st, s.ao = B[:, :3].copy(), B[:, 3:6].copy(), B[:, 6:8].copy(), B[:, 8].copy(); del B
        s.N /= np.maximum(np.linalg.norm(s.N, axis=1), 1e-6)[:, None]; s.S = s.P[:, 2] + pl.cg; n = len(s.idx); s.px = f32(pl.px)
        s.alb = np.zeros((n, 3), f32); s.rough = np.full(n, .45, f32); s.metal = np.zeros(n, f32); s.h = np.zeros(n, f32); s.line = np.zeros(n, f32); s.rng = np.random.default_rng(11); print('TEXELS', n)
    def part(s, *names):
        """Texels of all parts whose name starts with one of these."""
        k = [i for i, q in enumerate(s.pl.names) if any(q.startswith(n) for n in names)]; return np.isin(s.id, k)
    # ---- colours
    def color(s, m, c, rough=None, metal=None):
        """m = mask 0..1 or bool."""
        m = m.astype(f32); s.alb += (np.asarray(c, f32) - s.alb)*m[:, None]
        if rough is not None: s.rough += (rough - s.rough)*m
        if metal is not None: s.metal += (metal - s.metal)*m
    def soft(s, d): return np.clip(.5 - d/s.px, 0, 1)            # inside where d < 0
    # ---- lines
    def groove(s, d, w=.006, deep=.0012, dark=1., where=None):
        """Panel joint: d = distance to it in metres."""
        c = np.clip((w/2 + s.px*.5 - np.abs(d))/s.px, 0, 1)*np.minimum(1, w/s.px*1.6 + .15)
        if where is not None: c = c*where
        s.line = np.maximum(s.line, c*dark); s.h -= deep*c
    def near(s, x, at): at = np.sort(np.asarray(at, f32)); i = np.clip(np.searchsorted(at, x), 1, len(at) - 1) if len(at) > 1 else np.zeros(len(x), int); return np.where(np.abs(x - at[i]) < np.abs(x - at[i-1]), x - at[i], x - at[i-1]) if len(at) > 1 else x - at[0]
    def rivets(s, d, along, step=.045, r=.004, off=.02, where=1., strength=.5):
        """Rows of fasteners on both sides of a joint."""
        r = max(r, float(s.px)*.55); a = (along/step - np.floor(along/step) - .5)*step; q = np.sqrt(a*a + (np.abs(d) - off)**2); c = np.clip((r - q)/s.px + .5, 0, 1)*where*min(1., (.004/float(s.px))**1.2*1.6)*strength; s.line = np.maximum(s.line, c*.55); s.h -= .0004*c
    def panels(s, m, x, y, xs, ys, seed=0, drop=.25, tone=.05, w=.006, rivet=True, scale_y=1.):
        """Grid of joints on part m: x and y are metres on the surface (y may be turned from an angle by scale_y). Some cells are joined and each gets its own tone."""
        i = np.where(m)[0]; X, Y = x[i], y[i]; sy = scale_y[i] if isinstance(scale_y, np.ndarray) else scale_y; xs, ys = np.sort(xs), np.sort(ys); r = np.random.default_rng(seed); a = np.searchsorted(xs, X); b = np.searchsorted(ys, Y); nx, ny = len(xs) + 1, len(ys) + 1
        sub = _View(s, i); dropx = r.random((nx + 1, ny)) < drop; dropy = r.random((nx, ny + 1)) < drop
        dx = s.near(X, xs); kx = np.clip(np.searchsorted(xs, X - dx + 1e-4) - 1 + 1, 0, nx); sub.groove(dx, w, where=1. - dropx[kx, b]); dy = s.near(Y, ys); ky = np.clip(np.searchsorted(ys, Y - dy + 1e-6), 0, ny); sub.groove(dy*sy, w, where=1. - dropy[a, ky])
        if rivet: sub.rivets(dx, Y*sy, where=1. - dropx[kx, b]); sub.rivets(dy*sy, X, where=1. - dropy[a, ky])
        t = (1 + tone*(r.random((nx, ny)) - .5)*2).astype(f32); s.tone[i] *= t[a, b]
    def hatch(s, m, x, y, cx, cy, w, h, round_=.02, tone=1., deep=.0012, screws=True, scale_y=1., fill=None):
        """One access panel with round corners and screws."""
        i = np.where(m & (np.abs(x - cx) < w/2 + .05) & (np.abs(y - cy)*scale_y < h/2 + .05))[0]
        if not len(i): return
        sub = _View(s, i); sy = scale_y[i] if isinstance(scale_y, np.ndarray) else scale_y; X, Y = np.abs(x[i] - cx), np.abs((y[i] - cy)*sy); qx, qy = X - w/2 + round_, Y - h/2 + round_; d = np.sqrt(np.maximum(qx, 0)**2 + np.maximum(qy, 0)**2) + np.minimum(np.maximum(qx, qy), 0) - round_
        sub.groove(d, .006, deep); s.tone[i] *= 1 + (tone - 1)*(d < 0)
        if fill is not None: sub.color(s.soft(d)[...] if False else np.clip(.5 - d/s.px, 0, 1), fill)
        if screws:
            t = np.where(qx > qy, y[i]*sy, x[i]); sub.rivets(d + .018, t, .05, .0035, 0., 1., .8)
    def stamp(s, m, u, v, im, col, k=1., rough=None):
        """Picture on the skin; u and v run 0..1 over it."""
        i = np.where(m & (u > 0) & (u < 1) & (v > 0) & (v < 1))[0]
        if not len(i): return
        a, _ = im if isinstance(im, tuple) else (im, 1); h, w = a.shape; x, y = np.clip(u[i]*w - .5, 0, w - 1.001), np.clip(v[i]*h - .5, 0, h - 1.001); p, q = x.astype(int), y.astype(int); fx, fy = x - p, y - q
        c = (a[q, p]*(1-fx) + a[q, p+1]*fx)*(1-fy) + (a[q+1, p]*(1-fx) + a[q+1, p+1]*fx)*fy; _View(s, i).color(c*k, col, rough)
    def side_text(s, m, txt, st, y, h, col, font='din', k=1., space=1., shear=0., both=True, center=True):
        """Letters on both sides of a body, read from the side. st = station of the middle, y = lower edge."""
        im = text(txt, font, max(48, min(int(h/float(s.px)*1.5), 700)), space, shear); w = h*im[1]
        for side in ((1, -1) if both else (1,)):
            u = (s.S - st)/w*(-side) + .5; s.stamp(m & (s.N[:, 0]*side > .2), u if side < 0 or True else u, (s.P[:, 1] - y)/h, im, col, k)
    # ---- the finish
    def weather(s, body, flow=.10, belly=.16, aft=(9., 14.), aft_k=.10, tone=.06, edge=.0):
        """Dirt along the air stream, sun-bleached patches, dark joints, shade in the corners. body = where paint is."""
        P = s.P; b = body.astype(f32); wind = fbm(P, (9, 9, .55)); cloud = fbm(P, (1.1, 1.1, 1.1)); fine = fbm(P, (26, 26, 9), 2); under = sm(.2, .8, -s.N[:, 1]); a = sm(aft[0], aft[1], s.S)
        dirt = flow*sm(.45, .75, wind) + belly*under*sm(.46, .72, wind) + aft_k*a*sm(.35, .7, cloud*.5 + wind*.5); s.dirt = dirt*b
        s.alb *= (s.tone*(1 + tone*(cloud - .5)*2 + tone*(fine - .5)))[:, None]**b[:, None]; s.alb *= (1 - np.clip(s.dirt, 0, .7))[:, None]*np.array((1, .985, .955), f32)**(s.dirt*2)[:, None]
        occ = sm(.25, .85, s.ao); s.alb *= (1 - .32*(1 - occ)*b)[:, None]; s.rough = np.clip(s.rough + b*(.03 + .25*s.dirt), .04, 1); s.alb *= (1 - .74*s.line)[:, None]
        if edge: e = sm(.80, .97, -s.N[:, 2])*sm(.60, .74, fine)*edge*b; s.color(e, (.42, .42, .41), .45, .6)
        s.h += (fbm(P, (3.1, 3.1, 3.1), 2) - .5)*.0016*b                     # the skin is never quite flat between its ribs
    def begin(s): s.tone = np.ones(len(s.idx), f32)
    def save(s):
        W, H = s.W, s.H; near = A.spread(s.idx, W, H); ok = near >= 0; g = np.where(ok, near, 0); out = os.path.join(A.FLEET, 'textures', s.pl.name)
        def pic(a, blank): r = a[g.reshape(-1)].reshape(H, W, *a.shape[1:]); r[~ok] = blank; return r
        def half(a): return (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2])/4
        al = pic(s.alb, s.alb.mean(0)); wr = lambda k, a: png.write(f'{out}_{k}.png', (np.clip(a[::-1], 0, 1)*255 + .5).astype(np.uint8), 4)
        wr('albedo', png.srgb(np.clip(al, 0, 1))); orm = half(pic(np.stack([np.clip(s.ao, 0, 1), np.clip(s.rough, .04, 1), np.clip(s.metal, 0, 1)], -1), (1, .5, 0))); wr('orm', orm)
        h = pic(s.h, 0.); n = np.zeros((H, W, 3), f32); n[:, 1:-1, 0] = -(h[:, 2:] - h[:, :-2])/(2*s.px); n[1:-1, :, 1] = -(h[2:] - h[:-2])/(2*s.px); n[..., 2] = 1; inner = ok.copy()
        for ax in (0, 1):
            for d in (1, -1): inner &= np.roll(near, d, ax) >= 0
        e = np.zeros(W*H, bool); e[s.idx] = True; e = e.reshape(H, W); edge = e & np.roll(e, 1, 0) & np.roll(e, -1, 0) & np.roll(e, 1, 1) & np.roll(e, -1, 1); n[~edge] = (0, 0, 1); n /= np.linalg.norm(n, axis=-1, keepdims=True); wr('normal', n*.5 + .5)
        q = al; o = orm                                              # small ones for parked aircraft
        while q.shape[1] > 1024: q = half(q)
        while o.shape[1] > 1024: o = half(o)
        wr('small_albedo', png.srgb(np.clip(q, 0, 1))); wr('small_orm', o); print('SAVED', s.pl.name, 'mean paint', s.alb.mean(0).round(3))

class _View:
    """The same tools on a part of the texels."""
    def __init__(v, s, i): v.s, v.i, v.px = s, i, s.px
    def color(v, m, c, rough=None, metal=None):
        s, i = v.s, v.i; m = np.asarray(m, f32); s.alb[i] += (np.asarray(c, f32) - s.alb[i])*m[:, None]
        if rough is not None: s.rough[i] += (rough - s.rough[i])*m
        if metal is not None: s.metal[i] += (metal - s.metal[i])*m
    def groove(v, d, w=.006, deep=.0012, dark=1., where=1.):
        c = np.clip((w/2 + v.px*.5 - np.abs(d))/v.px, 0, 1)*min(1, w/float(v.px)*1.6 + .15)*where; v.s.line[v.i] = np.maximum(v.s.line[v.i], c*dark); v.s.h[v.i] -= deep*c
    def rivets(v, d, along, step=.045, r=.004, off=.02, where=1., strength=.5):
        r = max(r, float(v.px)*.55); a = (along/step - np.floor(along/step) - .5)*step; q = np.sqrt(a*a + (np.abs(d) - off)**2); c = np.clip((r - q)/v.px + .5, 0, 1)*where*min(1., (.004/float(v.px))**1.2*1.6)*strength; v.s.line[v.i] = np.maximum(v.s.line[v.i], c*.55); v.s.h[v.i] -= .0004*c
