"""Lists the objects of the light fighter's Blender file: tools/gd blender -P fleet/build/inspect_jet.py"""
import bpy, os
H=os.path.dirname(os.path.abspath(__file__))
bpy.ops.wm.open_mainfile(filepath=os.path.join(H,'..','..','..','jet','out','fighter_jet.blend'))
for c in bpy.data.collections:
    print('COLL',c.name,len(c.objects))
    for o in c.objects:
        if o.type=='MESH':
            n=sum(len(p.vertices)-2 for p in o.data.polygons)
            m=o.matrix_world; b=[m@__import__('mathutils').Vector(v) for v in o.bound_box]
            lo=[round(min(v[i] for v in b),2) for i in range(3)]; hi=[round(max(v[i] for v in b),2) for i in range(3)]
            print('  ',o.name,n,lo,hi,[x.name for x in o.data.materials if x][:4], len(o.modifiers))
