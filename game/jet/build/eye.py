import bpy, sys, math
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; src,out=a[0],a[1]
bpy.ops.wm.open_mainfile(filepath=src)
s=bpy.context.scene
for o in bpy.data.objects:
    if o.name.startswith(('Pilot_Hel','Pilot_Head','Pilot_Vis','Pilot_Oxy','Canopy_Glass')): o.hide_render=True
c=bpy.data.cameras.new('e'); co=bpy.data.objects.new('e',c); s.collection.objects.link(co); s.camera=co
c.sensor_fit='VERTICAL'; c.angle_y=math.radians(70); c.clip_start=.02
s.render.engine='CYCLES'; s.cycles.samples=24; s.cycles.use_denoising=True
pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='METAL'; pr.get_devices()
for d in pr.devices: d.use=True
s.cycles.device='GPU'
s.render.resolution_x,s.render.resolution_y,s.render.resolution_percentage=1200,675,100
for i,(y,z,p) in enumerate(((4.35,.98,-8),(4.18,1.0,-12))):
    co.location=(0,y,z); co.rotation_euler=(math.radians(90+p),0,math.radians(180))
    s.render.filepath=f'{out}_{i}.png'; bpy.ops.render.render(write_still=True)
