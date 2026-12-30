"""Stage 2: bakes raw maps for one texture set.
tools/gd blender -P jet/build/bake.py -- <set A|W|P|C> <passes: albedo,mr,pos,nrm,normal,ao> [resolution]
Writes work/<set>_<pass>.npy (half floats, bottom row first)."""
import bpy, sys, os, math, time
import numpy as np
from mathutils import Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); W = os.path.join(HERE, 'work')
a = sys.argv[sys.argv.index('--')+1:]; SET = a[0]; PASSES = a[1].split(','); RES = int(a[2]) if len(a) > 2 else 4096
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'model.blend'))
sc = bpy.context.scene; D = bpy.data.objects; LOW, HIGH = bpy.data.collections['Low'], bpy.data.collections['High']
sc.render.engine = 'CYCLES'
pr = bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type = 'METAL'; pr.get_devices()
for d in pr.devices: d.use = True
sc.cycles.device = 'GPU'; sc.cycles.use_denoising = False
if sc.world is None: sc.world = bpy.data.worlds.new('w')

def principled(m): return next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None) if m.node_tree else None

def base(name, col, rough=None):
    m = bpy.data.materials.get(name); b = m and principled(m)
    if b and not b.inputs['Base Color'].is_linked: b.inputs['Base Color'].default_value = (*col, 1)
    if b and rough and not b.inputs['Roughness'].is_linked: b.inputs['Roughness'].default_value = rough
base('store_white', (.27, .285, .30), .45); base('gear_white', (.52, .53, .54), .38)      # calmer than the render version
LINES = ('seam', 'marking_dark')
def rewire(kind):
    """Point every material's output at an emission shader that shows one property."""
    for m in bpy.data.materials:
        if not m.node_tree: continue
        nt = m.node_tree; N, L = nt.nodes, nt.links; b = principled(m)
        out = next((n for n in N if n.type == 'OUTPUT_MATERIAL' and n.is_active_output), None) or N.new('ShaderNodeOutputMaterial')
        e = N.new('ShaderNodeEmission'); e.inputs['Strength'].default_value = 1
        def feed(sock, to):
            if sock.is_linked: L.new(sock.links[0].from_socket, to)
            elif sock.type == 'RGBA': to.default_value = sock.default_value[:]
            else: to.default_value = sock.default_value
        if kind == 'albedo':
            if b: feed(b.inputs['Base Color'], e.inputs['Color'])
            else: e.inputs['Color'].default_value = (*m.diffuse_color[:3], 1)
        elif kind == 'mr':
            c = N.new('ShaderNodeCombineColor')
            if b: feed(b.inputs['Roughness'], c.inputs[0]); feed(b.inputs['Metallic'], c.inputs[1])
            c.inputs[2].default_value = 1.0 if m.name in LINES else 0.0
            L.new(c.outputs[0], e.inputs['Color'])
        else:
            g = N.new('ShaderNodeNewGeometry'); v = N.new('ShaderNodeVectorMath'); v.operation = 'MULTIPLY_ADD'
            L.new(g.outputs['Position' if kind == 'pos' else 'Normal'], v.inputs[0]); k = 1/32 if kind == 'pos' else .5
            v.inputs[1].default_value = (k, k, k); v.inputs[2].default_value = (.5, .5, .5); L.new(v.outputs[0], e.inputs['Color'])
        L.new(e.outputs[0], out.inputs['Surface'])

def bevel(radius):
    """Softens hard edges in the baked normals."""
    for m in bpy.data.materials:
        b = principled(m)
        if b:
            n = m.node_tree.nodes.new('ShaderNodeBevel'); n.samples = 6; n.inputs['Radius'].default_value = radius
            m.node_tree.links.new(n.outputs[0], b.inputs['Normal'])

def image_nodes(img):
    for m in bpy.data.materials:
        if not m.node_tree: m.use_nodes = True
        n = m.node_tree.nodes.new('ShaderNodeTexImage'); n.image = img
        for k in m.node_tree.nodes: k.select = False
        n.select = True; m.node_tree.nodes.active = n

def show(obs):
    s = set(obs)
    for o in bpy.data.objects: o.hide_render = o not in s

targets = [o for o in LOW.objects if o['set'] == SET]
FROM_HIGH = SET in 'AW'
GEAR = ('Leg', 'Low', 'Axle', 'Drag', 'Side', 'Act', 'Wheel', 'Fork')
def occluders():
    """What may shade this set: stores are copied to all stations, the gear only shades itself."""
    vis = [o for o in LOW.objects if o['set'] in ('AWP' if SET != 'C' else 'AC')]
    if SET in 'AW': vis = [o for o in vis if not o.name.startswith(GEAR) and not o.name.startswith('Bay')]
    if SET == 'P': vis = [o for o in vis if not o.name.startswith('Door')]
    if SET == 'C': vis = [o for o in vis if o.name not in ('Head',)] if False else vis
    if SET != 'C':
        def cp(n, mv=None):
            o = D.new('occ', D_[n].data.copy()); sc.collection.objects.link(o)
            o.data.transform(Matrix.Translation(mv) if mv else Matrix.Scale(-1, 4, (1, 0, 0)))
            if not mv: o.data.flip_normals()
            vis.append(o)
        D_ = {o.name: o for o in LOW.objects}
        cp('StoresL')
        for m in ((.925, .55, .32), (-7.90, 0, 0), (-8.825, .55, .32)): cp('AAM', m)
        cp('MRM', (-6.10, 0, 0)); cp('Tank', (-4.10, 0, 0))
        if SET == 'P':
            for n in ('LegL', 'WheelL', 'BayL'): cp(n)
    return vis

for p in PASSES:
    t0 = time.time(); res = RES // 2 if p == 'ao' else RES
    img = bpy.data.images.new('bake_' + p, res, res, float_buffer=True, alpha=True); img.colorspace_settings.name = 'Non-Color'
    img.generated_color = (0, 0, 0, 0)
    if p in ('albedo', 'mr', 'pos', 'nrm'): rewire(p); kind = 'EMIT'; sc.cycles.samples = 16 if p in ('albedo', 'mr') else 4
    elif p == 'normal':
        kind = 'NORMAL'; sc.cycles.samples = 24
        if not FROM_HIGH: bevel(.0022 if SET == 'P' else .0016)
    else: kind = 'AO'; sc.cycles.samples = 160; sc.world.light_settings.distance = .45 if SET == 'C' else .9
    image_nodes(img)
    occ = occluders() if p == 'ao' else None
    bk = sc.render.bake; bk.margin = 12 if res > 2048 else 6; bk.margin_type = 'EXTEND'; bk.use_clear = False
    sta = FROM_HIGH and p != 'ao'
    jobs = [[o] for o in targets] if sta else [targets]
    for job in jobs:
        bpy.ops.object.select_all(action='DESELECT')
        hi = [h for h in HIGH.objects if sta and h['node'] == job[0].name]
        show(occ if occ else job + hi if not sta else hi + job)
        for o in job + hi: o.hide_render = False; o.select_set(True)
        bpy.context.view_layer.objects.active = job[0]
        kw = dict(use_selected_to_active=True, cage_extrusion=.012, max_ray_distance=.03) if sta else {}
        bpy.ops.object.bake(type=kind, use_clear=False, margin=bk.margin, margin_type='EXTEND', **kw)
    px = np.empty(res*res*4, np.float32); img.pixels.foreach_get(px)
    np.save(os.path.join(W, f'{SET}_{p}.npy'), px.reshape(res, res, 4).astype(np.float16)); bpy.data.images.remove(img)
    print(f'BAKED {SET} {p} {time.time()-t0:.0f}s')
