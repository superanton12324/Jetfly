"""Stage 1: splits the source jet into moving parts, reduces it and lays out UVs.
tools/gd blender -P jet/build/model.py  ->  jet/build/work/model.blend   (source axes, metres)
Low meshes sit in collection Low, their detailed sources in High (sets A and W only)."""
import bpy, bmesh, sys, os, math, re
import numpy as np
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); GAME = os.path.dirname(os.path.dirname(HERE)); SRC = os.path.join(os.path.dirname(GAME), 'jet')
sys.dont_write_bytecode = True
sys.path[:0] = [HERE, SRC, os.path.join(SRC, 'parts')]
import util as U, jetlib as J, cockpit as K
OUT = os.path.join(HERE, 'work'); os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.open_mainfile(filepath=os.path.join(SRC, 'out', 'fighter_jet.blend'))
sc = bpy.context.scene
for o in list(bpy.data.collections['Scene'].objects): bpy.data.objects.remove(o)
LOW, HIGH, TMP = (J.collection(n) for n in ('Low', 'High', 'Tmp'))
D = bpy.data.objects
V = lambda *p: Vector(p)

# ---------- moving part pivots (source axes) ----------
T_MAIN, K_MAIN, C_MAIN = V(.42, 8.95, -.79), V(.95, 8.95, -1.618), V(1.18, 8.95, -1.618)
T_NOSE, F_NOSE, C_NOSE = V(0, 5.315, -1.155), V(0, 5.248, -1.575), V(0, 5.55, -1.726)
DRAG0, DRAG1 = V(.55, 8.95, -1.12), V(.455, 8.47, -.735)
SIDE0, SIDE1 = V(.282, 8.95, -.845), V(.865, 8.95, -1.606)
ACT0, ACT1 = V(.50, 9.50, -.705), V(.545, 9.035, -.99)
ND0, ND1 = V(0, 5.357, -1.314), V(0, 5.96, -1.142)
CANOPY_HINGE = V(0, 6.30, .84)

nodes = {}          # name -> dict(set, pivot, parts)
def node(name, tset, pivot=(0, 0, 0)): nodes[name] = dict(set=tset, pivot=Vector(pivot), parts=[]); return name

def world_copy(ob, faces=None, coll=TMP):
    """Independent copy with its mesh in jet coordinates."""
    me = ob.data.copy(); me.transform(ob.matrix_world)
    new = D.new(ob.name + '_c', me); coll.objects.link(new)
    if faces is not None:
        keep = np.zeros(len(me.polygons), bool); keep[np.asarray(faces, int)] = True
        bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep[f.index]], context='FACES'); bm.to_mesh(me); bm.free()
    return new

def evaluated(ob):
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
    ob.modifiers.clear(); old = ob.data; ob.data = me; bpy.data.meshes.remove(old)

def reduce(ob, ratio):
    if ratio >= 1 or len(ob.data.polygons) < 12: return ob
    m = ob.modifiers.new('tri', 'TRIANGULATE')
    m = ob.modifiers.new('dec', 'DECIMATE'); m.ratio = ratio; m.use_collapse_triangulate = True
    bpy.context.view_layer.update(); evaluated(ob); return ob

def line_faces(ob):
    """Faces of thin seam tubes: these become texture, not geometry."""
    out = []
    names = [m.name for m in ob.data.materials]
    if 'seam' not in names: return out
    P = ob.data.polygons
    c = U.coords(ob, False)
    for v, f in U.islands(ob.data):
        if any(names[P[i].material_index] != 'seam' for i in f): continue
        if sum(P[i].area for i in f) / max(np.linalg.norm(np.ptp(c[v], 0)), 1e-6) < .030: out += list(f)
    return out

def add(n, src, ratio=1.0, w=1.0, faces=None, high=None, xf=None):
    """Put a source object (or some of its faces) into a node. w scales its share of the texture."""
    ob = D[src] if isinstance(src, str) else src
    sset = nodes[n]['set']
    low = world_copy(ob, faces)
    if sset in 'AW':
        hi = world_copy(ob, faces, HIGH); hi['node'] = n
        if xf: hi.data.transform(xf); hi.name = ob.name + '_h'
        lf = set(line_faces(low))
        if lf: 
            keep = [i for i in range(len(low.data.polygons)) if i not in lf]; l2 = world_copy(low, keep); D.remove(low); low = l2
    if xf: low.data.transform(xf)
    reduce(low, ratio); low['w'] = w
    nodes[n]['parts'].append(low)

def detail(n, src):
    """High-only object: baked into the texture of node n."""
    hi = world_copy(D[src], None, HIGH); hi['node'] = n

def pieces(src, rule):
    """Sort the loose pieces of an object with rule(centre, low corner, high corner, face count, materials) -> key or None."""
    ob = D[src]; c = U.coords(ob); out = {}
    names = [m.name for m in ob.data.materials]
    for v, f in U.islands(ob.data):
        lo, hi = c[v].min(0), c[v].max(0)
        k = rule((lo + hi)/2, lo, hi, len(f), {names[ob.data.polygons[int(i)].material_index] for i in f})
        if k: out.setdefault(k, []).extend(int(i) for i in f)
    return out

def by_mat(src, mats, inside=True):
    ob = D[src]; k = {i for i, m in enumerate(ob.data.materials) if m.name in mats}
    return [p.index for p in ob.data.polygons if (p.material_index in k) == inside]
for n in ('Wing_LEFlap_L', 'Wing_LEFlap_R', 'Wing_Flaperon_L', 'Wing_Flaperon_R', 'Tail_Stab_L', 'Tail_Stab_R', 'Tail_Rudder'):
    print('AXIS', n, [round(x, 4) for x in D[n].matrix_world.col[0][:3]], [round(x, 4) for x in D[n].matrix_world.translation])

# ---------- set A: fuselage ----------
node('Fuselage', 'A')
for n, r, w in (('Fuselage_Radome', .4, 1), ('Fuselage_Joint', 1, .5), ('Fuselage_Diverter', .5, .6),
        ('Fuselage_Refuel_Receptacle', .5, 1), ('Tail_Fairing', .5, 1), ('Tail_ChuteHousing', 1, 1), ('Fuselage_Probe', .7, 1), ('Fuselage_Gun_Muzzle', .6, .6),
        ('Fuselage_EngineFace', .3, .35), ('Fuselage_Antenna_Belly_Front', .6, 1), ('Fuselage_Antenna_Belly_Rear', .6, 1), ('Fuselage_Antenna_Top', .6, 1)): add('Fuselage', n, r, w)
for n, r, w, m in (('Fuselage_Body', .30, 1, ('cockpit', 'black')), ('Fuselage_Intake', .27, 1, ('gear_white', 'black'))):
    add('Fuselage', n, r, w, by_mat(n, m, False)); add('Fuselage', n, r*.6, .4, by_mat(n, m))
for s in 'LR':
    for n, r in (('Fuselage_Body_Fillet_', .3), ('Fuselage_Shelf_', .4), ('Fuselage_Scoop_', .7), ('Fuselage_Scoop_Low_', .7), ('Fuselage_AirData_', 1), ('Fuselage_AoA_', .6),
                 ('Tail_Ventral_', .5), ('Tail_RWR_', .6)): add('Fuselage', n + s, r)
    for n in ('Fuselage_Panel_A_', 'Fuselage_Panel_B_', 'Fuselage_Vents_', 'Cockpit_Rescue_Panel_'): detail('Fuselage', n + s)
for n in ('Fuselage_Lines', 'Fuselage_Lines_Radome', 'Fuselage_Fasteners', 'Tail_ChuteBand_1386', 'Tail_ChuteBand_1417'): detail('Fuselage', n)

# ---------- set W: wings, tail, doors ----------
node('Wings', 'W')
for s in 'LR':
    add('Wings', 'Wing_' + s, .30); add('Wings', 'Wing_Strake_' + s, .35)
    for k in '123': add('Wings', f'Wing_Fairing{k}_{s}', 1)
for n, r in (('Tail_Fin', .35), ('Tail_FinCap', .7), ('Tail_RWR_Aft', .6), ('Tail_RWR_Fwd', .6)): add('Wings', n, r)
for s in 'LR':
    add(node('LEF_' + s, 'W', D['Wing_LEFlap_' + s].matrix_world.translation), 'Wing_LEFlap_' + s, .4)
    add(node('Flaperon_' + s, 'W', D['Wing_Flaperon_' + s].matrix_world.translation), 'Wing_Flaperon_' + s, .5)
    add(node('Stab_' + s, 'W', D['Tail_Stab_' + s].matrix_world.translation), 'Tail_Stab_' + s, .35)
    for k in ('Upper', 'Lower'): add(node(f'Brake{k}_{s}', 'W', (0, 13.12, 0)), f'Fuselage_Airbrake_{k}_{s}', .4)
add(node('Rudder', 'W', D['Tail_Rudder'].matrix_world.translation), 'Tail_Rudder', .5)

def door_close(x0, y0, y1, angle, sign=1):
    a, b = V(x0, y0, J.belly_z(y0, x0)), V(x0, y1, J.belly_z(y1, x0))
    M = Matrix.Translation(a) @ Matrix.Rotation(math.radians(angle), 4, (b - a).normalized()) @ Matrix.Translation(-a)
    return a, b, M.inverted()
hinges = {}
for s, sg in (('L', 1), ('R', -1)):
    a, b, M = door_close(.225, 8.36, 9.59, 97)
    if sg < 0:
        F = Matrix.Scale(-1, 4, (1, 0, 0)); M = F @ M @ F; a, b = F @ a, F @ b
    hinges['Door' + s] = (a, b); add(node('Door_' + s, 'W', a), 'Gear_Main_Door_' + s, .6, xf=M)
a, b, M = door_close(-.19, 5.21, 6.25, 96); hinges['DoorN'] = (a, b)
add(node('Door_N', 'W', a), 'Gear_Nose_Door', .6, xf=M)

# ---------- set P: engine, gear, stores ----------
node('Parts', 'P')
for n, r, w in (('Engine_Tailpipe', .3, .5), ('Engine_Afterburner', .45, .6), ('Engine_Nozzle_Ring', .5, 1), ('Hook_Arrestor', .6, 1), ('Store_TGP_R', .55, .8), ('Store_TGP_Adapter_R', 1, .7)): add('Parts', n, r, w)
node('Nozzle', 'P')
for n, r in (('Engine_Petals_Outer', .33), ('Engine_Petals_Inner', .45), ('Engine_Petal_Seals', .6)): add('Nozzle', n, r, 1.1)
node('StoresL', 'P')          # mirrored to the right after baking
for k in ('Inner', 'Mid', 'Outer'):
    add('StoresL', f'Store_Pylon_{k}_L', .6, .8); add('StoresL', f'Store_Pylon_{k}_L_Brace0', 1, .6); add('StoresL', f'Store_Pylon_{k}_L_Brace1', 1, .6)
for k in ('Rail_Mid', 'Rail_Outer', 'TipRail'): add('StoresL', f'Store_{k}_L', .5, .8)
for n, src, r in (('AAM', 'Store_AAM_Outer_L', .5), ('MRM', 'Store_MRM_Mid_L', .5), ('Tank', 'Store_Tank_L', .3)): add(node(n, 'P'), src, r, .9)

def main_rule(c, lo, hi, n, m):
    y = c[1] - 8.95
    if m & {'engine_hose', 'engine_wire'}: return 'leg'
    if .18 < abs(y) < .26 and c[2] > -.80: return 'bay'
    if lo[2] > -.81 and (hi[1] < 8.57 or lo[1] > 9.48): return 'bay'
    if n in (44, 38) and .50 < c[0] < .56 and c[2] > -.87 and 8.65 < lo[1] < 8.80: return None      # down-lock strut
    if c[2] > -.65: return 'bay'
    if hi[0] < .32: return 'side' if n == 38 else 'bay'
    if c[1] < 8.80: return 'drag'
    if lo[1] > 9.02 and c[2] > -1.0 and n != 38: return 'act'
    if n in (62, 102) and abs(y) < .01 and m <= {'engine_white', 'engine_steel', 'chrome'} and lo[0] < .65: return 'side'
    if n == 38 and .84 < lo[0] < .86: return 'side'
    if c[0] > .90 and n != 289 or (n == 26 and lo[0] > .835 and c[2] > -1.62 and c[2] < -1.6) or n == 55: return 'axle'
    if c[2] < -1.40 or (m == {'chrome'} and n == 182): return 'low'
    return 'leg'
g = pieces('Gear_Main_Strut_L', main_rule); S = 'Gear_Main_Strut_L'
print('MAIN', {k: len(v) for k, v in g.items()})
node('BayL', 'P'); add('BayL', S, .7, .6, g['bay']); add('BayL', 'Gear_Main_Bay_L', 1, .6); add('BayL', 'Gear_Main_Equipment_L', .4, .5)
add(node('LegL', 'P', T_MAIN), S, .6, 1.2, g['leg']); add(node('LowL', 'P', K_MAIN), S, .6, 1.2, g['low'])
add(node('AxleL', 'P', K_MAIN), S, .6, 1.2, g['axle'])
add(node('DragL', 'P', DRAG1), S, .7, 1.1, g['drag']); add(node('SideL', 'P', SIDE0), S, .7, 1.1, g['side']); add(node('ActL', 'P', ACT0), S, .7, 1.1, g['act'])
node('WheelL', 'P', C_MAIN); add('WheelL', 'Gear_Main_Tyre_L', .22, 1.2); add('WheelL', 'Gear_Main_Wheel_L', .3, 1.2)

def nose_rule(c, lo, hi, n, m):
    if abs(c[0]) > .13 and c[2] > -1.20 and lo[1] < 5.4: return 'bay'
    if lo[1] > 5.92: return 'bay'
    if lo[1] > 5.35 and hi[1] < 5.97 and lo[2] > -1.33 and n in (50, 38) and 'metal_light' not in m and (c[1] > 5.45): return 'drag'
    return 'fork' if c[2] < -1.45 else 'leg'
g = pieces('Gear_Nose_Strut', nose_rule); S = 'Gear_Nose_Strut'
print('NOSE', {k: len(v) for k, v in g.items()})
node('BayN', 'P'); add('BayN', S, .7, .6, g['bay']); add('BayN', 'Gear_Nose_Bay', 1, .6); add('BayN', 'Gear_Nose_Equipment', .4, .5)
add(node('LegN', 'P', T_NOSE), S, .65, 1.2, g['leg']); add(node('ForkN', 'P', F_NOSE), S, .7, 1.2, g['fork']); add(node('DragN', 'P', ND1), S, .8, 1.1, g['drag'])
node('WheelN', 'P', C_NOSE); add('WheelN', 'Gear_Nose_Tyre', .28, 1.2); add('WheelN', 'Gear_Nose_Wheel', .4, 1.2)

# ---------- cockpit: wider displays and head-up glass, drawn live in the game ----------
ATLAS = (1152, 512)
B = K.Bubble(); M0 = K.panel_matrix(); A = lambda u, v, z=0: M0 @ Matrix.Translation((u, v, z))
quads = []           # matrix, half sizes, atlas rectangle in pixels, round
def screen(M, w, h, rect, disc=False): quads.append((M, w/2, h/2, rect, disc))

def new_panel():
    z_of = lambda v: K.PANEL_O.z + v*math.cos(K.PANEL_TILT); y_of = lambda v: K.PANEL_O.y - v*math.sin(K.PANEL_TILT)
    right = [(.088, -.46), (.088, -.200), (.105, -.178)]
    for v in (-.178, -.10, -.04, .02): right.append((min(.328, B.width(y_of(v), z_of(v)) - .045), v))
    for t in np.linspace(0, 1, 9)[1:]: right.append((.318*math.cos(t*math.pi/2)**.62 if t < 1 else 0.0, .02 + .155*math.sin(t*math.pi/2)**.8))
    b, g = K.Batch('New_Panel'), K.Batch('New_Legends')
    b.add(K.slab(right + [(-u, v) for u, v in reversed(right[:-1])], .018, .003), 'cockpit_grey', M0 @ Matrix.Translation((0, 0, -.018)))
    def unit(M, w, h, rect):
        b.add(K.rbox(w + .034, h + .034, .016, .004, 2), 'cockpit_plate', M @ Matrix.Translation((0, 0, .008)))
        b.add(K.rbox(w + .006, h + .006, .004, .001), 'black', M @ Matrix.Translation((0, 0, .0165)))
        screen(M @ Matrix.Translation((0, 0, .0190)), w, h, rect)
        for k in range(5):
            for s in (1, -1):
                b.add(K.rbox(.0115, .0066, .005, .001), 'cockpit_grey', M @ Matrix.Translation(((k-2)*w/5.4, s*(h/2 + .0100), .0180)))
                b.add(K.rbox(.0066, .0115, .005, .001), 'cockpit_grey', M @ Matrix.Translation((s*(w/2 + .0100), (k-2)*h/5.4, .0180)))
        for sx in (1, -1):
            for sy in (1, -1): b.add(K.knob(.0040, .005, 10, .001), 'metal_dark', M @ Matrix.Translation((sx*(w/2 + .0105), sy*(h/2 + .0105), .016)))
    unit(A(-.186, -.018), .150, .150, (0, 0, 384, 384)); unit(A(.186, -.018), .150, .150, (384, 0, 384, 384))
    unit(A(0, -.092), .135, .150, (768, 0, 346, 384))
    P = A(0, .090)
    b.add(K.rbox(.150, .092, .034, .005, 2), 'cockpit_plate', P @ Matrix.Translation((0, 0, .015)))
    b.add(K.rbox(.092, .026, .002, 0), 'black', P @ Matrix.Translation((-.012, .028, .0322))); screen(P @ Matrix.Translation((-.012, .028, .0336)), .088, .022, (0, 388, 256, 64))
    for i in range(4):
        for j in range(3):
            q = P @ Matrix.Translation((-.045 + i*.021, .004 - j*.0180, .034)); b.add(K.rbox(.0165, .0140, .007, .0015), 'cockpit_grey', q)
            t = '123A456B789C'[j*4 + i]; g.add(K.text(t, .0100), 'cockpit_white', q @ Matrix.Translation((0, 0, .0037)))
    for v in (.026, -.002, -.030): b.add(K.knob(.0085, .015, 16), 'black', P @ Matrix.Translation((.057, v, .031)))
    i = 0
    for s in (-1, 1):
        for k in range(4):
            u, r = s*(.121 + .0455*k), .0170; q = A(u, -.1395)
            b.add(K.turned([(0, r + .0048), (.007, r + .0048), (.010, r + .002), (.010, r), (.0045, r - .0005)], 24), 'black', q)
            screen(q @ Matrix.Translation((0, 0, .0050)), 2*r, 2*r, (560 + 74*i, 388, 72, 72), True)
            q = A(s*(.112 + k*.030), .094 - .0052*k)
            b.add(K.rbox(.0275, .0150, .006, .0012), 'black', q @ Matrix.Translation((0, 0, .003))); screen(q @ Matrix.Translation((0, 0, .0064)), .0245, .0115, (66*i, 458, 62, 30))
            b.add(K.knob(.0046, .009, 10, .001), 'metal_dark', A(s*(.112 + k*.030), .1155 - .0062*k))
            i += 1
    for k in range(4): b.add(K.knob(.0065, .012, 12), 'black', A(-.045 + .03*k, -.205)); b.add(K.rbox(.030, .022, .004, .001), 'cockpit_plate', A(-.045 + .03*k, -.236))
    return b.done(TMP), g.done(TMP)

def new_hud():
    b = K.Batch('New_Hud'); R = Matrix.Rotation; Tm = Matrix.Translation
    b.add(K.rbox(.236, .190, .050, .008, 2), 'cockpit_plate', Tm((0, 3.490, .803))); b.add(K.rbox(.180, .115, .010, .004, 2), 'black', Tm((0, 3.475, .829)))
    lens = [(k*np.array((1.55, 1, 1))).tolist() for k in ()]
    for prof, m, z in (([(0, .048), (.006, .048), (.008, .044)], 'metal_dark', .832), ([(0, .042), (.003, .042), (.006, .025), (.0065, .004)], 'cockpit_screen_off', .838)):
        b.add(K.turned(prof, 32), m, Tm((0, 3.475, z)) @ Matrix.Diagonal((1.6, 1, 1, 1)))
    lean = math.radians(36); o = Vector((0, 3.545, .932)); w, h, r = .122, .086, .034
    M = K.basis(o, (-1, 0, 0), (0, math.sin(lean), math.cos(lean)), (0, math.cos(lean), -math.sin(lean)))
    P = [(-w, -h), (w, -h)]
    for s, a0 in ((1, 0), (-1, 90)): P += [(s*(w - r) + r*math.cos(math.radians(a0 + k)), h - r + r*math.sin(math.radians(a0 + k))) for k in range(0, 91, 11)]
    edge = [(x*1.008, y*1.01, 0) for x, y in P]
    b.add(K.pipe([edge[0]] + edge[-1:1:-1] + [edge[1]], .0026, 8), 'metal_dark', M)
    for s in (1, -1):
        b.add(K.pipe(K.catmull([(s*.112, 3.415, .82), (s*.122, 3.470, .862), (s*.1245, 3.548, .934)], 6), .0045, 8), 'cockpit_plate')
        b.add(K.rbox(.006, .026, .075, .002), 'cockpit_plate', Tm((s*.1235, 3.512, .866)) @ R(-lean, 4, 'X'))
        b.add(K.knob(.007, .010, 12), 'black', Tm((s*.085, 3.587, .804)) @ R(-math.pi/2, 4, 'X'))
    b.add(K.rbox(.070, .014, .022, .003), 'black', Tm((0, 3.588, .804)))
    me = bpy.data.meshes.new('HudGlass'); me.from_pydata([tuple(M @ Vector((x, y, 0))) for x, y in P], [], [tuple(range(len(P)))]); me.update()
    if me.polygons[0].normal.y < 0: me.flip_normals()
    gl = D.new('src_hudglass', me); TMP.objects.link(gl); me.materials.append(K.mat('cockpit_hud_glass'))
    return b.done(TMP), gl

panel, legends = new_panel(); hud, hud_glass = new_hud()
node('Cockpit', 'C')
for n, r, w in ((panel, .8, 2.0), (hud, .7, 1.8), ('Cockpit_Side_Consoles', .6, 1.7), ('Cockpit_Glareshield', .4, 1.5), ('Cockpit_Tub', .45, .8), ('Cockpit_Tub_Ribs', .5, .8),
        ('Cockpit_Deck_Cover', .4, .8), ('Cockpit_Ejection_Seat', .6, .8), ('Cockpit_Forward_Floor', 1, .5), ('Cockpit_Rear_Deck', .5, .6), ('Canopy_Sill_Flange', .3, .8)): add('Cockpit', n, r, w)
add(node('Stick', 'C', (K.STICK.x, K.STICK.y, .36)), 'Cockpit_Side_Stick_R', 1, 1.5); add(node('Throttle', 'C', K.THROTTLE), 'Cockpit_Throttle_L', 1, 1.5)
node('Canopy', 'C', CANOPY_HINGE); add('Canopy', 'Canopy_Frame', .4, .9); add('Canopy', 'Canopy_Fasteners', .35, .6)
hose = pieces('Pilot_Oxygen_Mask', lambda c, lo, hi, n, m: 'body' if c[2] < .80 else 'head')
node('Pilot', 'C')
for n, r, w in (('Pilot_Suit', .30, .9), ('Pilot_Vest', .22, .9), ('Pilot_Harness', .45, .9), ('Pilot_Boot_L', .3, .5), ('Pilot_Boot_R', .3, .5), ('Pilot_Glove_L', .4, 1.2), ('Pilot_Glove_R', .4, 1.2)): add('Pilot', n, r, w)
add('Pilot', 'Pilot_Oxygen_Mask', .35, .8, hose['body'])
node('Head', 'C', (0, 4.40, .80))
for n, r in (('Pilot_Helmet', .45), ('Pilot_Visor', .7), ('Pilot_Head', .8)): add('Head', n, r, 1.1)
add('Head', 'Pilot_Oxygen_Mask', .6, 1.1, hose['head'])

# ---------- sets without textures ----------
def outer_faces(n):
    ob = D[n]; return [p.index for p in ob.data.polygons if p.normal.dot(p.center - Vector((0, p.center.y, .45))) > 0]
node('CanopyGlass', 'G', CANOPY_HINGE)
for n in ('Canopy_Glass', 'Canopy_Glass_Rear'): add('CanopyGlass', n, 1, 1, outer_faces(n))
add(node('HudGlass', 'H'), hud_glass)
node('Legends', 'E'); add('Legends', legends); add('Legends', 'Cockpit_Console_Lights')
node('Strips', 'S')
for n in ('Tail_FormLight_L', 'Tail_FormLight_R', 'Fuselage_Formation_Nose_L', 'Fuselage_Formation_Nose_R', 'Fuselage_Formation_Rear_L', 'Fuselage_Formation_Rear_R'): add('Strips', n, .5)
add(node('TailLight', 'T'), 'Tail_Light')
# Display quads that look into the live atlas texture.
v, f, uv = [], [], []
for M, w, h, (x, y, rw, rh), disc in quads:
    pts = [(math.cos(a), math.sin(a)) for a in np.linspace(0, 2*math.pi, 24, endpoint=False)] if disc else [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    i = len(v); v += [tuple(M @ Vector((p*w, q*h, 0))) for p, q in pts]; f.append(tuple(range(i, i + len(pts))))
    uv += [((x + rw*(p + 1)/2)/ATLAS[0], 1 - (y + rh*(1 - q)/2)/ATLAS[1]) for p, q in pts]
me = bpy.data.meshes.new('Displays'); me.from_pydata(v, [], f); l = me.uv_layers.new(name='UVMap')
for i, q in enumerate(uv): l.data[i].uv = q
me.materials.append(K.mat('cockpit_screen_off')); ob = D.new('src_displays', me); TMP.objects.link(ob); add(node('Displays', 'D'), ob)

# ---------- drop faces nobody can see ----------
from mathutils.bvhtree import BVHTree
def cull():
    """Removes faces buried inside other parts: no ray from them gets out."""
    skip = re.compile('Door_|Brake|CanopyGlass|HudGlass|Leg|Low|Axle|Drag|Side|Act|Wheel|Fork|Pilot|Head|Displays|Legends|Strips|Stick|Throttle|LEF|Flaperon|Stab|Rudder')
    vs, fs = [], []
    for n, nd in nodes.items():
        if skip.match(n): continue
        for p in nd['parts']:
            k = len(vs); c = U.coords(p, False); vs += [Vector(q) for q in c]; fs += [tuple(i + k for i in q.vertices) for q in p.data.polygons]
    tree = BVHTree.FromPolygons(vs, fs)
    dirs = []
    for i in range(80):
        z = 1 - (2*i + 1)/80; a = i*2.399963; r = math.sqrt(1 - z*z); dirs.append(Vector((r*math.cos(a), r*math.sin(a), z)))
    for i in range(20):
        a = i*2.399963; r = .36*math.sqrt((i + .5)/20)
        for s in (1, -1): dirs.append(Vector((r*math.cos(a), s, r*math.sin(a))).normalized())
    gone = 0
    for n, nd in nodes.items():
        if n not in ('Fuselage', 'Wings', 'Parts', 'StoresL', 'AAM', 'MRM', 'Tank', 'BayL', 'BayN', 'Cockpit'): continue
        for ob in nd['parts']:
            me = ob.data; co = [v.co for v in me.vertices]; dead = []
            for p in me.polygons:
                N = p.normal; c = p.center; pts = [c] + [c.lerp(co[i], .88) for i in p.vertices]
                ok = False
                for q in pts:
                    q = q + N*.0015
                    for d in dirs:
                        if d.dot(N) > .04 and tree.ray_cast(q, d, 5.0)[0] is None: ok = True; break
                    if ok: break
                if not ok: dead.append(p.index)
            if not dead: continue
            gone += len(dead); dead = set(dead); bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index in dead], context='FACES'); bm.to_mesh(me); bm.free()
        nd['parts'] = [p for p in nd['parts'] if len(p.data.polygons)]
    print('CULLED', gone)
cull()

# ---------- join the parts of each node and lay out the UVs ----------
def select(obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
for o in bpy.data.objects: o.hide_select = False
total = {}
UVSETS = 'AWPC'
def bands(size=2.3):
    """Cut long skins into bands, so their UV islands pack tightly. The bands are welded again after the join."""
    for n in nodes.values():
        if n['set'] not in 'AW': continue
        new = []
        for p in n['parts']:
            c = np.array([q.center[:] for q in p.data.polygons]); ext = np.ptp(U.coords(p, False), 0); ax = int(np.argmax(ext[:2]))
            if ext[ax] < size*1.4: new.append(p); continue
            k = max(2, round(ext[ax]/size)); lo, hi = c[:, ax].min(), c[:, ax].max(); b = np.minimum(((c[:, ax] - lo)/(hi - lo + 1e-6)*k).astype(int), k - 1)
            for i in range(k):
                f = np.where(b == i)[0]
                if len(f): q = world_copy(p, f); q['w'] = p['w']; new.append(q)
            D.remove(p)
        n['parts'] = new
bands()
for tset in UVSETS:
    parts = [p for n in nodes.values() if n['set'] == tset for p in n['parts']]
    for p in parts:
        for l in list(p.data.uv_layers): p.data.uv_layers.remove(l)
        p.data.uv_layers.new(name='UVMap')
    select(parts); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians({'A': 52, 'W': 62}.get(tset, 70)), island_margin=0, area_weight=.3, correct_aspect=False, scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode='OBJECT')
    for p in parts:
        l = p.data.uv_layers[0].data; a = np.empty(len(l)*2); l.foreach_get('uv', a); l.foreach_set('uv', a*p['w'])
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin={'A': .0011, 'W': .0011, 'P': .0007, 'C': .0007}[tset], shape_method='CONCAVE')
    bpy.ops.object.mode_set(mode='OBJECT')
    area3 = sum(sum(q.area for q in p.data.polygons) for p in parts)
    a2 = 0
    for p in parts:
        me = p.data; l = np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv', l); l = l.reshape(-1, 2); me.calc_loop_triangles()
        t = np.empty(len(me.loop_triangles)*3, int); me.loop_triangles.foreach_get('loops', t); q = l[t.reshape(-1, 3)]
        e1, e2 = q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]; a2 += np.abs(e1[:, 0]*e2[:, 1] - e1[:, 1]*e2[:, 0]).sum()/2
    print(f'SET {tset}: area {area3:.1f} m2, atlas use {a2:.2f}, {4096*math.sqrt(a2/area3):.0f} px/m at 4K')
for name, n in nodes.items():
    ps = n['parts']; select(ps)
    if len(ps) > 1: bpy.ops.object.join()
    ob = ps[0]; ob.name = name; ob.data.name = name
    if n['set'] in 'AW':
        bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6); bm.to_mesh(ob.data); bm.free()
    for c in list(ob.users_collection): c.objects.unlink(ob)
    LOW.objects.link(ob)
    ob['set'] = n['set']; ob['pivot'] = list(n['pivot'])
    ob.data.polygons.foreach_set('use_smooth', [True]*len(ob.data.polygons))
    if n['set'] not in 'GHD': ob.data.set_sharp_from_angle(angle=math.radians(40))
    total[name] = U.tris(ob)
print('TRIS', total, 'SUM', sum(total.values()))
print('HINGES', {k: [tuple(round(c, 4) for c in p) for p in v] for k, v in hinges.items()})
keep = set(LOW.objects) | set(HIGH.objects) | {D['Jet_Root']}
for o in list(bpy.data.objects):
    if o not in keep: bpy.data.objects.remove(o)
bpy.data.orphans_purge(do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'model.blend'), compress=True)
