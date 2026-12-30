# Light version of the player's jet for the parking area: jet/jet_body.glb, reduced and joined -> models/jet_parked.glb
import bpy, os, sys
from mathutils import Vector as V
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
import models as K
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(H, '..', '..', 'jet', 'jet_body.glb'))
G1 = (.105, .115, .125, .48, .1, 0); G2 = (.155, .165, .175, .48, .1, 0); GEAR = (.50, .50, .49, .45, .1, 0)
RATIO = {'Fuselage': .14, 'Wings': .2, 'Parts': .07, 'Nozzle': .08, 'CanopyGlass': .06, 'Canopy': .1, 'Bays': .05, 'WheelL': .12, 'WheelR': .12, 'WheelN': .12, 'LegL': .15, 'LegR': .15, 'LegN': .12, 'Strips': 1}
SKIP = {'Cockpit', 'Displays', 'Head', 'HudGlass', 'Legends', 'Pilot', 'Stick', 'Throttle', 'ActL', 'ActR', 'AxleL', 'AxleR', 'TailLight'}
m = K.Mod(); low = 1e9
for o in list(bpy.data.objects):
    if o.type != 'MESH' or o.name in SKIP: continue
    bpy.context.view_layer.objects.active = o
    w = o.modifiers.new('w', 'WELD'); w.merge_threshold = .0005
    d = o.modifiers.new('d', 'DECIMATE'); d.ratio = RATIO.get(o.name, .3)
    me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); vs = [o.matrix_world @ v.co for v in me.vertices]; groups = {}
    for p in me.polygons:
        slot = o.data.materials[p.material_index].name; c = sum((vs[i] for i in p.vertices), V()) / len(p.vertices); n = o.matrix_world.to_3x3() @ p.normal
        if o.name.startswith('Wheel'): q = K.TYRE if (V((0, c.y, c.z)) - V((0, *o.matrix_world.translation[1:]))).length > (.2 if o.name != 'WheelN' else .15) else GEAR
        elif slot == 'jet_glass': q = (.016, .015, .011, .05, .2, 0)
        elif slot == 'jet_nozzle': q = (.10, .095, .09, .42, .7, 0)
        elif slot == 'jet_strips': q = (.28, .34, .16, .5, 0, 0)
        elif slot == 'jet_light_red': q = K.LAMPR
        elif slot == 'jet_light_green': q = (.02, .35, .1, .3, 0, 0)
        elif slot == 'jet_light_white': q = GEAR
        elif slot == 'jet_cockpit': q = G1
        elif slot == 'jet_parts': q = GEAR if o.name not in ('Parts',) else (.14, .15, .155, .5, .1, 0)
        else: q = G1 if (n.z > .25 and c.z > -.2) or c.z > 1.2 else G2
        groups.setdefault(q, []).append(list(p.vertices))
    low = min(low, min(v.z for v in vs))
    for q, f in groups.items():
        used = sorted({i for t in f for i in t}); ix = {i: k for k, i in enumerate(used)}
        m.add([vs[i] for i in used], [[ix[i] for i in t] for t in f], q)
for v in m.v: v.z -= low
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
ob = K.finish(m, 'jet', 28)
bpy.ops.export_scene.gltf(filepath=os.path.join(H, '..', 'models', 'jet_parked.glb'), export_materials='NONE', export_vertex_color='ACTIVE', export_yup=True)
print('low', low, 'dim', ob.dimensions[:])
