import bpy,os
bpy.ops.wm.open_mainfile(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)),'work','model.blend'))
for c in 'AWPC':
    s={}
    for o in bpy.data.collections['Low'].objects:
        if o['set']==c:
            for p in o.data.polygons: n=o.data.materials[p.material_index].name; s[n]=s.get(n,0)+p.area
    for n,a in sorted(s.items(),key=lambda t:-t[1]):
        b=next((x for x in bpy.data.materials[n].node_tree.nodes if x.type=='BSDF_PRINCIPLED'),None)
        i=b.inputs['Base Color'] if b else None
        print('M',c,n,round(a,2),'LINK' if i is None or i.is_linked else [round(v,3) for v in i.default_value[:3]], b and round(b.inputs['Metallic'].default_value,2), b and round(b.inputs['Roughness'].default_value,2))
