"""Off-engine geometry review. Run in Blender 4.3 with -b -t 8 -P scripts/render.py -- plaza 1280 12.
Renders the actual static Part transforms, with proxy materials, sun, sky and sign font.
"""
from pathlib import Path
import bpy, bmesh, math, os, json, sys
from mathutils import Vector, Matrix
from collections import defaultdict

ROOT=Path(__file__).resolve().parents[1]
args=sys.argv[sys.argv.index('--')+1:]
views=args[0].split(',')
width,samples=int(args[1]),int(args[2])
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.samples=samples
scene.cycles.max_bounces=0
scene.cycles.diffuse_bounces=0
scene.cycles.use_denoising=False
scene.render.resolution_x=width
scene.render.resolution_y=round(width*.58)
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.view_settings.exposure=.22
scene.world=bpy.data.worlds.new('Sky')
scene.world.use_nodes=True
nt=scene.world.node_tree
nt.nodes.clear()
def make(g,typ):return g.nodes.new('ShaderNode'+typ)
def link(g,a,b):g.links.new(a,b)
def linear(c): return tuple((v/255)**2.2 for v in c)+(1,)
scene.world.cycles.sampling_method='NONE'
world=make(nt,'OutputWorld')
bg=make(nt,'Background')
bg.inputs['Strength'].default_value=.87
link(nt,bg.outputs[0],world.inputs[0])
sky=make(nt,'MixRGB')
tex=make(nt,'TexCoord')
sep=make(nt,'SeparateXYZ')
link(nt,tex.outputs['Normal'],sep.inputs[0])
f=make(nt,'MapRange')
f.inputs['From Min'].default_value=0
f.inputs['From Max'].default_value=-.46
link(nt,sep.outputs[2],f.inputs[0])
link(nt,f.outputs[0],sky.inputs[0])
sky.inputs[1].default_value=(.94,1.39,1.68,1)
sky.inputs[2].default_value=(.08,.43,1.21,1)
mix=make(nt,'MixRGB')
mix.inputs[1].default_value=(0,0,0,1)
path=make(nt,'LightPath')
link(nt,path.outputs['Is Camera Ray'],mix.inputs[0])
link(nt,sky.outputs[0],mix.inputs[2])
link(nt,mix.outputs[0],bg.inputs['Color'])
sun=bpy.data.lights.new('Sun','SUN')
light=bpy.data.objects.new('Sun',sun)
scene.collection.objects.link(light)
light.rotation_euler=Vector((.54,.54,-1)).to_track_quat('-Z','Y').to_euler()
sun.angle=.095
sun.energy=3.35
sun.color=(1,.857,.662)
camera=bpy.data.objects.new('Camera',bpy.data.cameras.new('Camera'))
scene.camera=camera
scene.collection.objects.link(camera)
camera.data.clip_end=3000
basis=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
def placement(v):return basis@Vector(v)
materials={}
def mat(c,code,alpha):
    key=(tuple(c),code,alpha)
    if key in materials:return materials[key]
    mat=bpy.data.materials.new(str(key))
    mat.use_nodes=True
    nt=mat.node_tree
    pr=nt.nodes.get('Principled BSDF')
    color=linear(c)
    pr.inputs['Base Color'].default_value=color
    pr.inputs['Metallic'].default_value=.34 if code==1088 else 0
    pr.inputs['Roughness'].default_value=.41 if code==1088 else .77
    if code==288:
        pr.inputs['Emission Color'].default_value=color
        pr.inputs['Emission Strength'].default_value=1.1
    else:
        occlusion=make(nt,'AmbientOcclusion')
        occlusion.samples=3
        occlusion.inputs['Distance'].default_value=8
        occlusion.inputs['Color'].default_value=(color[0]*.53,color[1]*.64,color[2]*.81,1)
        link(nt,occlusion.outputs[0],pr.inputs['Emission Color'])
        pr.inputs['Emission Strength'].default_value=1.
    if alpha: pr.inputs['Alpha'].default_value=1-alpha
    blend=make(nt,'MixShader')
    mist=make(nt,'Emission')
    mist.inputs[0].default_value=(.53,1.03,1.36,1)
    cam=make(nt,'CameraData')
    remap=make(nt,'MapRange')
    remap.inputs['From Min'].default_value=95
    remap.inputs['From Max'].default_value=495
    remap.inputs['To Max'].default_value=.83
    look=make(nt,'LightPath')
    amount=make(nt,'Math')
    amount.operation='MULTIPLY'
    link(nt,cam.outputs['View Distance'],remap.inputs[0])
    link(nt,remap.outputs[0],amount.inputs[0])
    link(nt,look.outputs['Is Camera Ray'],amount.inputs[1])
    link(nt,amount.outputs[0],blend.inputs[0])
    link(nt,pr.outputs[0],blend.inputs[1])
    link(nt,mist.outputs[0],blend.inputs[2])
    link(nt,blend.outputs[0],nt.nodes.get('Material Output').inputs[0])
    materials[key]=mat
    return mat
def primitive(k):
    bm=bmesh.new()
    if k==0: bmesh.ops.create_icosphere(bm,subdivisions=2,radius=.5)
    if k==1: bmesh.ops.create_cube(bm,size=1)
    if k==2:
        bmesh.ops.create_cone(bm,cap_ends=True,segments=32,radius1=.5,radius2=.5,depth=1)
        bmesh.ops.rotate(bm,verts=list(bm.verts),cent=(0,0,0),matrix=Matrix.Rotation(math.pi/2,3,'Y'))
    bm.verts.index_update()
    result=([v.co.copy() for v in bm.verts], [tuple(v.index for v in f.verts) for f in bm.faces])
    bm.free()
    return result
meshes={i:primitive(i) for i in [0,1,2]}
groups=defaultdict(lambda:([],[],[]))
font_path='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
font=bpy.data.fonts.load(font_path) if os.path.exists(font_path) else None
for spec in json.loads((ROOT/'world/scene.json').read_text()):
    if spec['alpha']>=.99: continue
    raw=spec['matrix']
    r=Matrix([raw[:3],raw[3:6],raw[6:]])
    sx,sy,sz=spec['size']
    matrix=basis@r@Matrix.Diagonal(Vector(spec['size']))
    origin=placement(spec['position'])
    key=mat(spec['color'],spec['material'],spec['alpha'])
    vs,fs,smooth=groups[key]
    n=len(vs)
    v,f=meshes[spec['shape']]
    vs.extend([matrix@p+origin for p in v])
    fs.extend([tuple(j+n for j in face) for face in f])
    smooth.extend([spec['shape']==0]*len(f))
    if spec.get('sign'):
        t=bpy.data.curves.new('Label','FONT')
        t.body=spec['sign'][0]
        if font: t.font=font
        t.align_x='CENTER'
        t.align_y='CENTER'
        t.size=min(sy*1.08,sx*1.67/len(t.body))
        obj=bpy.data.objects.new('Type',t)
        obj.location=origin+basis@r@Vector((0,0,sz*.5+.015))
        obj.rotation_euler=(basis@r).to_euler()
        obj.data.materials.append(mat(spec['sign'][1],288,0))
        scene.collection.objects.link(obj)
for key,(vs,fs,smooth) in groups.items():
    mesh=bpy.data.meshes.new('Architecture')
    mesh.from_pydata(vs,[],fs)
    mesh.polygons.foreach_set('use_smooth',smooth)
    mesh.update()
    ob=bpy.data.objects.new('Elements',mesh)
    ob.data.materials.append(key)
    scene.collection.objects.link(ob)

shots={
    'plaza':((1,18,58),(0,14,0),29),
    'arrival':((0,8.2,38),(0,13.6,0),19),
    'pier':((-23,12,76),(2,10,-7),32),
    'atlas':((144,460,416),(0,-14,21),29),
    'crossing':((-45,56,97),(3,6,0),30),
    'hero':((47,38,50),(-3,11,1),29),
}
for index,z in enumerate(json.loads((ROOT/'world/layout.json').read_text())):
    x,b=z['position']
    yaw=math.atan2(-x,-b)
    def off(a,h,t):
        return (x+math.cos(yaw)*a+math.sin(yaw)*t,h,b-math.sin(yaw)*a+math.cos(yaw)*t)
    shots[z['id']]=(off(-39,42,70),off(1,7,-5),27)
    shots[z['id']+'In']=(off(4,8,33),off(0,9,-18),21)
    if z['id']=='AI': shots['AIControls']=(off(24,8,31),off(21,10,18),23)
    if z['id']=='Worlds': shots['GardenControls']=(off(-24,8,29),off(-27,4,19),24)
    hs=[27,15,28,21,30,17,10,31][index]
    target=[5,11,10,12,14,14,8,15][index]
    lens=[19,20,18,19,17,17,22,16][index]
    side=[1,-1,-1,1,1,1,1,-1][index]
    shots[z['id']+'View']=(off(15*side,hs,31),off(0,target,-8),lens)
for view in views:
    if view=='atlas':
        for material in materials.values():
            for node in material.node_tree.nodes:
                if node.type=='MAP_RANGE':
                    node.inputs['From Min'].default_value=660
                    node.inputs['From Max'].default_value=990
    eye,target,lens=shots[view]
    camera.location=placement(eye)
    camera.rotation_euler=(placement(target)-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.lens=lens
    scene.render.filepath=str(ROOT.parent/(view+'.png'))
    bpy.ops.render.render(write_still=True)
