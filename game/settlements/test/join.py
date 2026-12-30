import bpy, sys, numpy as np
a=sys.argv[sys.argv.index("--")+1:]; out,cols=a[0],int(a[1]); im=[]
for f in a[2:]:
    i=bpy.data.images.load(f); w,h=i.size; im.append(np.array(i.pixels[:],dtype=np.float32).reshape(h,w,4))
h,w=im[0].shape[:2]; rows=-(-len(im)//cols); C=np.zeros((h*rows,w*cols,4),np.float32); C[...,3]=1
for k,x in enumerate(im):
    r,c=divmod(k,cols); y=h*(rows-1-r); C[y:y+h,c*w:c*w+w]=x[:h,:w]
o=bpy.data.images.new("o",w*cols,h*rows); o.pixels=C.ravel(); o.filepath_raw=out; o.file_format='JPEG'; o.save()
