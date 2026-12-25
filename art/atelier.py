"""Janji Kampung mesh workshop. Model in metres, Y up, +Z toward the viewer."""
import bpy, bmesh, random, os
from math import sin, cos, tau, pi, sqrt
from mathutils import Vector as V
from pathlib import Path
base = Path(__file__).resolve().parent
dest = base.parent/'game'/'art'
def start(seed):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(seed)
    global verts, faces, colors, weights, group, smooth
    verts, faces, colors, weights, smooth = [], [], [], [], []
    group = None

def rgb(hexcolor, light=1):
    if isinstance(hexcolor, str):
        hexcolor = tuple(int(hexcolor[i:i+2],16)/255 for i in (0,2,4))
    return tuple(min(1,x*light) for x in hexcolor[:3])

def v(pt):
    x,y,z = pt
    verts.append((x,-z,y))
    weights.append(group if not isinstance(group,dict) else group.copy())
    return len(verts)-1

def face(idx, c, soft=False):
    faces.append(idx)
    colors.append((*rgb(c),1))
    smooth.append(soft)

def patch(points,c):
    face([v(p) for p in points],c)

def bridge(a,b,c,soft=False):
    for i in range(len(a)):
        face([a[i-1],b[i-1],b[i],a[i]],c,soft)

def loft(rows,c,n=10,soft=True):
    """Cross sections defined as (y, width radius, depth radius, centre x, centre z [, weights])."""
    global group
    old = group
    last=None
    for j,row in enumerate(rows):
        y,rx,rz,x,z=row[:5]
        if len(row)>5: group=row[5]
        ring=[v((x+rx*cos(tau*i/n),y,z+rz*sin(tau*i/n))) for i in range(n)]
        if last: bridge(last,ring,c if not isinstance(c,list) else c[j-1],soft)
        else: face(ring,c if not isinstance(c,list) else c[0])
        last=ring
    face(last[::-1],c if not isinstance(c,list) else c[-1])
    group=old

def pod(p,r,c,n=8,m=5,soft=True):
    x,y,z=p
    rx,ry,rz=r
    rows=[]
    for j in range(m+1):
        a=(j/m-.5)*3.0
        rows.append((y+ry*sin(a),rx*cos(a),rz*cos(a),x,z))
    loft(rows,c,n,soft)

def sweep(path,r,c,n=6,soft=False):
    prev=None
    for i,p in enumerate(path):
        t=(V(path[min(len(path)-1,i+1)])-V(path[max(i-1,0)])).normalized()
        if prev is None: side=t.orthogonal().normalized()
        up=t.cross(side).normalized()
        side=up.cross(t)
        rad=r[i] if isinstance(r,list) else r
        ring=[v(V(p)+rad*(side*cos(j*tau/n)+up*sin(j*tau/n))) for j in range(n)]
        if prev: bridge(ring,prev,c,soft)
        else: face(ring[::-1],c)
        prev=ring
    face(prev,c)

def plank(p,d,c):
    x,y,z=p
    w,h,l=(a/2 for a in d)
    a,b=[[v((x+i*w,y+k*h,z+j*l)) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]] for k in [-1,1]]
    bridge(a,b,c)
    face(a,c);face(b[::-1],c)

def mesh(name):
    me=bpy.data.meshes.new(name)
    me.from_pydata(verts,[],faces)
    me.update()
    ca=me.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='CORNER')
    for poly,col,soft in zip(me.polygons,colors,smooth):
        for idx in poly.loop_indices: ca.data[idx].color_srgb=col
        poly.use_smooth=soft
    me.color_attributes.active_color=ca
    obj=bpy.data.objects.new(name,me)
    bpy.context.scene.collection.objects.link(obj)
    mat=bpy.data.materials.new('Pigment')
    mat.use_nodes=True
    mat.use_backface_culling=False
    node=mat.node_tree.nodes.new('ShaderNodeVertexColor')
    node.layer_name=ca.name
    shader=mat.node_tree.nodes.get('Principled BSDF')
    mat.node_tree.links.new(node.outputs[0],shader.inputs['Base Color'])
    shader.inputs['Roughness'].default_value=.86
    obj.data.materials.append(mat)
    return obj

def export(name):
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(base/(name+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(dest/(name+'.glb')),export_format='GLB',export_animations=False,
        export_yup=True,export_vertex_color='ACTIVE',export_skins=True,export_def_bones=False)
    print('EXPORTED',name,len(faces))
