"""Mesh helpers shared by the jet build scripts."""
import bpy, bmesh, math
import numpy as np
from mathutils import Vector, Matrix

def islands(me):
    """Loose pieces of a mesh: list of (vertex indices, face indices)."""
    n = len(me.vertices); par = np.arange(n)
    e = np.empty(len(me.edges)*2, int); me.edges.foreach_get('vertices', e); e = e.reshape(-1, 2)
    while True:                       # label propagation with pointer jumping
        a, b = par[e[:, 0]], par[e[:, 1]]; lo = np.minimum(a, b); new = par.copy()
        np.minimum.at(new, a, lo); np.minimum.at(new, b, lo); new = new[new]
        if (new == par).all(): break
        par = new
    while (par != par[par]).any(): par = par[par]
    f0 = np.array([p.vertices[0] for p in me.polygons]); fl = par[f0]
    order = np.argsort(par, kind='stable'); lab, st = np.unique(par[order], return_index=True)
    vs = np.split(order, st[1:]); fo = np.argsort(fl, kind='stable'); fs = {}
    ul, us = np.unique(fl[fo], return_index=True)
    for l, s in zip(ul, np.split(fo, us[1:])): fs[l] = s
    return [(v, fs.get(l, np.array([], int))) for l, v in zip(lab, vs)]

def coords(ob, world=True):
    c = np.empty(len(ob.data.vertices)*3); ob.data.vertices.foreach_get('co', c); c = c.reshape(-1, 3)
    if world:
        m = np.array(ob.matrix_world); c = c @ m[:3, :3].T + m[:3, 3]
    return c

def keep_faces(ob, faces, name=None):
    """Copy of ob holding only the given faces."""
    me = ob.data.copy(); new = bpy.data.objects.new(name or ob.name, me)
    bpy.context.scene.collection.objects.link(new); new.matrix_world = ob.matrix_world.copy()
    keep = np.zeros(len(me.polygons), bool); keep[np.asarray(faces, int)] = True
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep[f.index]], context='FACES')
    bm.to_mesh(me); bm.free()
    return new

def tris(ob): return sum(len(p.vertices) - 2 for p in ob.data.polygons)
