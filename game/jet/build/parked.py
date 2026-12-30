"""Cheap jet for the apron: jet/jet_parked.glb, one mesh on its wheels, sharing the hero jet's texture maps."""
import bpy, os, math
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); JET = os.path.dirname(HERE)
bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, 'work', 'model.blend'))
D = bpy.data.objects; LOW = bpy.data.collections['Low']
SHARE = {'Fuselage': .13, 'Wings': .24, 'LEF_': .10, 'Flaperon_': .16, 'Stab_': .16, 'Brake': .12, 'Rudder': .2, 'Door_': .09, 'Parts': .11, 'Nozzle': .12, 'StoresL': .12, 'AAM': .16, 'MRM': .16, 'Tank': .10,
    'BayL': .06, 'BayN': .06, 'LegL': .13, 'LegN': .13, 'Low': .25, 'Axle': .2, 'Drag': .35, 'Side': .25, 'Act': .3, 'Wheel': .09, 'Fork': .16, 'Canopy': .10, 'CanopyGlass': .10}
MAT = dict(A='jet_fuselage', W='jet_wings', P='jet_parts', C='jet_cockpit', G='jet_glass_parked')
CLOSED = {}
def slot(n): return bpy.data.materials.get(n) or bpy.data.materials.new(n)
parts = []
def tris(o): return sum(len(p.vertices) - 2 for p in o.data.polygons)
for o in list(LOW.objects):
    r = SHARE.get(o.name) or next((v for k, v in SHARE.items() if o.name.startswith(k) and o.name != 'CanopyGlass'), None)
    if r is None: continue
    me = o.data; me.materials.clear(); me.materials.append(slot(MAT[o['set']])); me.polygons.foreach_set('material_index', [0]*len(me.polygons))
    n = tris(o); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = r; bpy.context.view_layer.update()
    new = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = new
    # The doors in the model are closed: swing them open.
    if o.name.startswith('Door_'):
        a = Vector(o['pivot']); s = {'Door_L': 97, 'Door_R': -97, 'Door_N': 96}[o.name]; ax = Vector((0, 1, -.0755 if o.name != 'Door_N' else .0093)).normalized()
        new.transform(Matrix.Translation(a) @ Matrix.Rotation(math.radians(s), 4, ax) @ Matrix.Translation(-a))
    parts.append(o); print(o.name, n, tris(o))
def copy(n, M, flip=False):
    o = D.new(n + '_c', D[n].data.copy()); LOW.objects.link(o); o.data.transform(M); parts.append(o)
    if flip: o.data.flip_normals()
mir = Matrix.Scale(-1, 4, (1, 0, 0))
for n in ('StoresL', 'BayL', 'LegL', 'LowL', 'AxleL', 'DragL', 'SideL', 'ActL', 'WheelL'): copy(n, mir, True)
for s in (1, -1): copy('AAM', Matrix.Translation((s*4.875, 0, -.008)) @ Matrix.Rotation(math.radians(-90*s), 4, 'Y') @ Matrix.Translation((-3.95, .55, .33)))
copy('AAM', Matrix.Translation((-7.90, 0, 0))); copy('MRM', Matrix.Translation((-6.10, 0, 0))); copy('Tank', Matrix.Translation((-4.10, 0, 0)))
for o in list(D):
    if o not in parts: D.remove(o)
bpy.ops.object.select_all(action='DESELECT')
for o in parts: o.hide_set(False); o.select_set(True)
j = D['Fuselage']; bpy.context.view_layer.objects.active = j; bpy.ops.object.join(); j.name = j.data.name = 'JetParked'
j.data.transform(Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Translation((0, -8.6, 0)))
j.data.set_sharp_from_angle(angle=math.radians(45))
print('PARKED', tris(j), [m.name for m in j.data.materials])
bpy.ops.export_scene.gltf(filepath=os.path.join(JET, 'jet_parked.glb'), export_format='GLB', export_materials='EXPORT', export_image_format='NONE', export_yup=True, export_animations=False)
