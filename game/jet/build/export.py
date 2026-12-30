"""Stage 3: writes jet/jet_body.glb (nose -Z, origin at the centre of gravity) from work/model.blend."""
import bpy, bmesh, sys, os, math
import numpy as np
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); JET = os.path.dirname(HERE); sys.dont_write_bytecode = True; sys.path.insert(0, HERE)
CG_Y = 8.6
bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, 'work', 'model.blend'))
D = bpy.data.objects; LOW = bpy.data.collections['Low']
for o in list(D):
    if o.name not in LOW.objects: D.remove(o)
KEEP = ('light_red', 'light_green', 'light_white')      # lamps keep a slot of their own
SLOT = {}
def slot(n):
    if n not in SLOT:
        m = bpy.data.materials.get(n) or bpy.data.materials.new(n); SLOT[n] = m
    return SLOT[n]
def one_material(ob, name):
    """All faces to one slot, except lamps."""
    me = ob.data; old = [m.name for m in me.materials]; idx = np.empty(len(me.polygons), int); me.polygons.foreach_get('material_index', idx)
    lamps = [k for k in KEEP if k in old]; new = np.zeros(len(idx), int)
    for j, k in enumerate(lamps): new[idx == old.index(k)] = j + 1
    me.materials.clear(); me.materials.append(slot(name))
    for k in lamps: me.materials.append(slot('jet_' + k))
    me.polygons.foreach_set('material_index', new)
def copy(ob, name, move=None, mirror=False):
    new = D.new(name, ob.data.copy()); LOW.objects.link(new)
    for k in ('set', 'pivot'): new[k] = ob[k]
    if move: new.data.transform(Matrix.Translation(move))
    if mirror:
        new.data.transform(Matrix.Scale(-1, 4, (1, 0, 0))); new.data.flip_normals(); p = list(ob['pivot']); new['pivot'] = [-p[0], p[1], p[2]]
    return new
def join(target, others):
    bpy.ops.object.select_all(action='DESELECT')
    for o in (target, *others): o.select_set(True)
    bpy.context.view_layer.objects.active = target; bpy.ops.object.join()

def new_hose():
    """The reduced oxygen hose looks torn: rebuild it from the ring centres of the detailed one."""
    import util as U
    with bpy.data.libraries.load(os.path.join(os.path.dirname(os.path.dirname(JET)), 'jet', 'out', 'fighter_jet.blend')) as (a, b): b.objects = ['Pilot_Oxygen_Mask']
    src = b.objects[0]; bpy.context.scene.collection.objects.link(src); bpy.context.view_layer.update(); c = U.coords(src)
    v = max((v for v, f in U.islands(src.data) if len(v) % 14 == 0 or len(v) % 14 == 2), key=len); P = c[np.sort(v)]; n = len(P)//14
    mid = P[:n*14].reshape(n, 14, 3).mean(1); print('HOSE', len(v), n, mid[0].round(3), mid[-1].round(3))
    ob = D['Pilot']; me = ob.data; names = [m.name for m in me.materials]; co = U.coords(ob, False); uv = me.uv_layers[0].data; dead = []; dark = None
    for vs, fs in U.islands(me):
        near = np.linalg.norm(co[vs][:, None] - mid[None, ::4], axis=-1).min(1).max()
        if len(fs) and all(names[me.polygons[int(i)].material_index] == 'cockpit_mask' for i in fs):
            if near < .03: dead += [int(i) for i in fs]
            else:
                f = max((me.polygons[int(i)] for i in fs), key=lambda p: p.area); dark = sum((uv[i].uv for i in f.loop_indices), Vector((0, 0)))/len(f.loop_indices)
    print('HOSE faces', len(dead), 'uv', dark)
    m = bpy.data.materials['cockpit_mask']; k = names.index('cockpit_mask')
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[bm.faces[i] for i in dead], context='FACES')
    L = bm.loops.layers.uv[0]; S = 12; side = np.array((1., 0, 0)); prev = None
    for i in range(n):
        t = mid[min(i + 1, n - 1)] - mid[max(i - 1, 0)]; t /= np.linalg.norm(t); side -= t*side.dot(t); side /= np.linalg.norm(side); q = np.cross(t, side); r = (.0138, .0165)[i % 2]
        ring = [bm.verts.new(mid[i] + r*(math.cos(a)*side + math.sin(a)*q)) for a in np.arange(S)*2*math.pi/S]
        if prev:
            for j in range(S):
                f = bm.faces.new((prev[j], prev[(j + 1) % S], ring[(j + 1) % S], ring[j])); f.smooth = True; f.material_index = k
                for l in f.loops: l[L].uv = dark
        prev = ring
    bm.to_mesh(me); bm.free(); D.remove(src)
new_hose()

# Vertex colours for the small lit legends, weights for the pilot's arms.
glow = {'cockpit_white': (.80, .88, 1), 'cockpit_amber': (1, .42, .03), 'cockpit_green': (.06, .95, .25), 'cockpit_earth': (.24, .10, .025)}
me = D['Legends'].data; a = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER')
for p in me.polygons:
    c = glow.get(me.materials[p.material_index].name, (.8, .8, .8))
    for i in p.loop_indices: a.data[i].color = (*c, 1)
me = D['Pilot'].data; a = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
step = lambda a_, b, x: (lambda t: t*t*(3 - 2*t))(min(1, max(0, (x - a_)/(b - a_))))
for v in me.vertices:
    x, y, z = v.co; w = [0, 0]
    for k, (s, hand) in enumerate(((1, (.305, 3.86, .455)), (-1, (-.312, 3.90, .475)))):
        d = (v.co - Vector(hand)).length; w[k] = step(.34, .10, d)*step(.15, .215, x*s)
    a.data[v.index].color = (w[0], w[1], 0, 1)

MAT = dict(A='jet_fuselage', W='jet_wings', P='jet_parts', C='jet_cockpit', G='jet_glass', H='jet_hud', E='jet_legends', S='jet_strips', T='jet_light_white', D='jet_displays')
for o in list(LOW.objects):
    n = 'jet_nozzle' if o.name == 'Nozzle' else 'jet_pilot' if o.name == 'Pilot' else MAT[o['set']]
    one_material(o, n)
R = [copy(D['StoresL'], 'StoresR', None, True)]
def tip(sx):
    """Wing tip missile, rolled so its hangers sit on the tip rail."""
    o = copy(D['AAM'], 'a'); at = Matrix.Translation((sx*4.875, 0, -.008)); o.data.transform(at @ Matrix.Rotation(math.radians(-90*sx), 4, 'Y') @ Matrix.Translation((-3.95, .55, .33))); return o
R += [tip(1), tip(-1), copy(D['AAM'], 'a', (-7.90, 0, 0))]
R += [copy(D['MRM'], 'm', (-6.10, 0, 0)), copy(D['Tank'], 't', (-4.10, 0, 0))]
join(D['Parts'], [D['StoresL'], D['AAM'], D['MRM'], D['Tank']] + R)
bay = D['BayL']; bay.name = 'Bays'; join(bay, [copy(bay, 'b', None, True), D['BayN']]); bay['pivot'] = [0, 0, 0]
for n in ('Leg', 'Low', 'Axle', 'Drag', 'Side', 'Act', 'Wheel'): copy(D[n + 'L'], n + 'R', None, True)

# Nodes with more triangles than anyone can see. Far away Godot's own levels of detail take over.
LESS = dict(Parts=.62, Cockpit=.72, Pilot=.62, Bays=.6, Nozzle=.8, CanopyGlass=.45, Canopy=.7, Head=.7, WheelL=.62, WheelR=.62, WheelN=.62, LegN=.8, Legends=1)
for n, r in LESS.items():
    if r < 1:
        o = D[n]; m = o.modifiers.new('d', 'DECIMATE'); m.ratio = r; bpy.context.view_layer.update()
        new = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = new

turn = Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Translation((0, -CG_Y, 0)); tot = 0
for o in LOW.objects:
    p = Vector(o['pivot']); o.data.transform(turn @ Matrix.Translation(p) @ Matrix.Translation(-p)); o.data.name = o.name
    q = turn @ p; o.data.transform(Matrix.Translation(-q)); o.matrix_world = Matrix.Translation(q); o.parent = None
    for k in ('set', 'pivot', 'w'):
        if k in o: del o[k]
    tot += sum(len(f.vertices) - 2 for f in o.data.polygons)
print('EXPORT', len(LOW.objects), 'nodes', tot, 'triangles')
bpy.ops.export_scene.gltf(filepath=os.path.join(JET, 'jet_body.glb'), export_format='GLB', export_materials='EXPORT', export_image_format='NONE', export_yup=True, export_apply=False,
    export_animations=False, export_skins=False, export_morph=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True)
