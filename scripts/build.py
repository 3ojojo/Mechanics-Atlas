"""Generate the scene, shared zone table, XML place, and a top-down layout image."""
from pathlib import Path
from collections import Counter
import json
import math
import copy
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
ZONES = json.loads((ROOT / 'world/layout.json').read_text())
for zone in ZONES:
    zone['yaw'] = math.atan2(-zone['position'][0], -zone['position'][1])
from coast import build
SCENE = build(ZONES)

# The generated source is shared by server, client, and the standalone domain tests.
def lua_value(value):
    if isinstance(value, str): return json.dumps(value, ensure_ascii=True)
    if isinstance(value, list): return '{' + ', '.join(lua_value(x) for x in value) + '}'
    if isinstance(value, dict): return '{' + ', '.join(key+' = '+lua_value(val) for key,val in value.items()) + '}'
    return str(value)
(ROOT/'src/shared/Zones.lua').write_text('-- Generated from world/layout.json by scripts/build.py.\nreturn '+lua_value(ZONES)+'\n')
(ROOT/'src/shared/GardenLayout.lua').write_text('-- Generated from world/garden-layout.json.\nreturn '+lua_value(json.loads((ROOT/'world/garden-layout.json').read_text()))+'\n')
(ROOT/'world/scene.json').write_text(('[\n'+',\n'.join(json.dumps(part,separators=(',',':')) for part in SCENE)+'\n]')+'\n')

root = ET.Element('roblox', {'version':'4', 'xmlns:xmime':'http://www.w3.org/2005/05/xmlmime', 'xmlns:xsi':'http://www.w3.org/2001/XMLSchema-instance'})
ET.SubElement(root,'External').text='null'
ET.SubElement(root,'External').text='nil'
counter=0
def item(parent, kind, name):
    global counter
    counter+=1
    node=ET.SubElement(parent,'Item', {'class':kind,'referent':f'RBX{counter}'})
    properties=ET.SubElement(node,'Properties')
    ET.SubElement(properties,'string',{'name':'Name'}).text=name
    return node,properties
def scalar(props,kind,name,value): ET.SubElement(props,kind,{'name':name}).text=str(value).lower() if isinstance(value,bool) else str(value)
def vector(props,name,values,kind='Vector3'):
    node=ET.SubElement(props,kind,{'name':name})
    for axis,value in zip(('X','Y','Z'), values): ET.SubElement(node,axis).text=str(value)

workspace,props=item(root,'Workspace','Workspace')
scalar(props,'float','FallenPartsDestroyHeight',-100)
scalar(props,'bool','StreamingEnabled',False)
camera,camera_props=item(workspace,'Camera','Camera')
scalar(props,'Ref','CurrentCamera',camera.attrib['referent'])
scalar(camera_props,'float','FieldOfView',70)
scalar(camera_props,'token','CameraType',5)
eye=(1.,18.,58.)
aim=(0,12.5,0)
direction=tuple(a-b for a,b in zip(eye,aim))
length=math.sqrt(sum(value*value for value in direction))
back=tuple(value/length for value in direction)
right_length=math.hypot(back[0],back[2])
right=(back[2]/right_length,0.,-back[0]/right_length)
up=(back[1]*right[2]-back[2]*right[1],back[2]*right[0]-back[0]*right[2],back[0]*right[1]-back[1]*right[0])
camera_cf=ET.SubElement(camera_props,'CoordinateFrame',{'name':'CFrame'})
for key,value in zip(('X','Y','Z','R00','R01','R02','R10','R11','R12','R20','R21','R22'),[*eye,right[0],up[0],back[0],right[1],up[1],back[1],right[2],up[2],back[2]]):
    ET.SubElement(camera_cf,key).text=f'{value:.8g}'
focus=ET.SubElement(camera_props,'CoordinateFrame',{'name':'Focus'})
for key,value in zip(('X','Y','Z','R00','R01','R02','R10','R11','R12','R20','R21','R22'),[*aim,1,0,0,0,1,0,0,0,1]):
    ET.SubElement(focus,key).text=str(value)
world,_=item(workspace,'Folder','AtlasWorld')
def color3(props,name,c):
    field=ET.SubElement(props,'Color3',{'name':name})
    for axis,val in zip('RGB',c): ET.SubElement(field,axis).text=f'{val/255:.6f}'
def gui_measure(props,name,x,y):
    field=ET.SubElement(props,'UDim2',{'name':name})
    for axis,val in zip(('XS','XO','YS','YO'),(x,0,y,0)): ET.SubElement(field,axis).text=str(val)
def surface(node,spec):
    content,tint=spec['sign']
    gui,g=item(node,'SurfaceGui','Signage')
    scalar(g,'token','Face',2)
    scalar(g,'token','SizingMode',0)
    w,h=spec['size'][:2]
    vector(g,'CanvasSize',(round(128*w/h),128),'Vector2')
    scalar(g,'float','MaxDistance',245)
    scalar(g,'float','LightInfluence',0)
    scalar(g,'float','Brightness',1)
    scalar(g,'bool','AlwaysOnTop',False)
    label,l=item(gui,'TextLabel','Legend')
    scalar(l,'string','Text',content)
    scalar(l,'token','Font',19)
    scalar(l,'float','BackgroundTransparency',1)
    # A concrete font size also survives import paths that reset TextScaled.
    size=max(18,min(100,int(min(102/len(content.split('\n')),round(128*w/h)*.88/(max(len(line) for line in content.split('\n'))*.68)))))
    scalar(l,'float','TextSize',size)
    scalar(l,'bool','TextScaled',False)
    scalar(l,'bool','TextWrapped',False)
    scalar(l,'int','BorderSizePixel',0)
    gui_measure(l,'Size',.92,.84)
    gui_measure(l,'Position',.04,.08)
    color3(l,'TextColor3',tint)
groups={}
for spec in SCENE:
    group=spec['group']
    if group not in groups:
        animated=group.startswith(('FloatBalloon','Orbit','Rotor'))
        groups[group]=item(world,'Model' if animated else 'Folder',group)
    branch,metadata=groups[group]
    node,props=item(branch,spec['class_name'],spec['name'])
    if 'Axle' in spec['name'] and branch.attrib['class']=='Model':
        scalar(metadata,'Ref','PrimaryPart',node.attrib['referent'])
    scalar(props,'bool','CastShadow',spec['shadow'])
    if spec.get('sign'): surface(node,spec)
    if spec.get('light'):
        tint,brightness,reach=spec['light']
        _,l=item(node,'PointLight','Soft glow')
        color3(l,'Color',tint)
        scalar(l,'float','Range',reach)
        scalar(l,'float','Brightness',brightness)
        scalar(l,'bool','Shadows',False)
    scalar(props,'bool','Anchored',True)
    scalar(props,'bool','CanCollide',spec['collide'])
    scalar(props,'bool','CanTouch',spec['collide'])
    scalar(props,'bool','CanQuery',spec['collide'])
    scalar(props,'float','Transparency',spec['alpha'])
    scalar(props,'token','Material',spec['material'])
    scalar(props,'token','TopSurface',0)
    scalar(props,'token','BottomSurface',0)
    scalar(props,'Color3uint8','Color3uint8',(255<<24)|(spec['color'][0]<<16)|(spec['color'][1]<<8)|spec['color'][2])
    vector(props,'size',spec['size'])
    if spec['class_name']=='Part': scalar(props,'token','shape',spec['shape'])
    if spec['class_name']=='SpawnLocation':
        scalar(props,'bool','Neutral',True)
        scalar(props,'float','Duration',0)
    transform=ET.SubElement(props,'CoordinateFrame',{'name':'CFrame'})
    for key,val in zip(('X','Y','Z','R00','R01','R02','R10','R11','R12','R20','R21','R22'),[*spec['position'],*spec['matrix']]):
        ET.SubElement(transform,key).text=f'{val:.8g}'
lighting,props=item(root,'Lighting','Lighting')
scalar(props,'string','TimeOfDay','15:40:00')
scalar(props,'token','Technology',3)
scalar(props,'token','LightingStyle',1)
scalar(props,'bool','PrioritizeLightingQuality',True)
scalar(props,'float','Brightness',2.85)
scalar(props,'float','GeographicLatitude',27)
scalar(props,'float','EnvironmentDiffuseScale',.32)
scalar(props,'float','EnvironmentSpecularScale',.35)
scalar(props,'float','ExposureCompensation',.06)
scalar(props,'float','ShadowSoftness',.32)
scalar(props,'bool','GlobalShadows',True)
color3(props,'Ambient',(89,101,127))
color3(props,'OutdoorAmbient',(131,147,170))
color3(props,'ColorShift_Top',(22,13,1))
_,air=item(lighting,'Atmosphere','Salt air')
for name,value in [('Density',.285),('Offset',.16),('Glare',.11),('Haze',1.45)]:
    scalar(air,'float',name,value)
color3(air,'Color',(195,228,255))
color3(air,'Decay',(161,194,224))
_,grade=item(lighting,'ColorCorrectionEffect','Sunlit coast')
for name,value in [('Contrast',.064),('Saturation',.085),('Brightness',.015)]: scalar(grade,'float',name,value)
color3(grade,'TintColor',(255,251,245))
_,sun=item(lighting,'SunRaysEffect','Afternoon')
scalar(sun,'float','Intensity',.046)
scalar(sun,'float','Spread',.62)
_,bloom=item(lighting,'BloomEffect','Lantern bloom')
for name,value in [('Intensity',.185),('Size',23),('Threshold',1.26)]: scalar(bloom,'float',name,value)
replicated,_=item(root,'ReplicatedStorage','ReplicatedStorage')
shared,_=item(replicated,'Folder','AtlasShared')
server,_=item(root,'ServerScriptService','ServerScriptService')
serverFolder,_=item(server,'Folder','AtlasServer')
starter,_=item(root,'StarterPlayer','StarterPlayer')
starter_props=starter.find('Properties')
scalar(starter_props,'bool','EnableMouseLockOption',False)
client,_=item(starter,'StarterPlayerScripts','StarterPlayerScripts')
source_manifest=[]
for section,parent in [('shared',shared),('server',serverFolder),('client',client)]:
    for path in sorted((ROOT/'src'/section).glob('*.lua')):
        kind='Script' if path.name.endswith('.server.lua') else 'LocalScript' if path.name.endswith('.client.lua') else 'ModuleScript'
        name=path.name.replace('.server.lua','').replace('.client.lua','').replace('.lua','')
        node,props=item(parent,kind,name)
        ET.SubElement(props,'ProtectedString',{'name':'Source'}).text=path.read_text()
        source_manifest.append(str(path.relative_to(ROOT)))
target=ROOT/'MechanicsAtlas.rbxlx'
ET.ElementTree(root).write(target,encoding='utf-8',xml_declaration=True)
model_root=ET.Element('roblox',{'version':'4'})
ET.SubElement(model_root,'External').text='null'
ET.SubElement(model_root,'External').text='nil'
model_root.append(copy.deepcopy(world))
ET.ElementTree(model_root).write(ROOT/'world/AtlasWorld.rbxmx',encoding='utf-8',xml_declaration=True)
parsed=ET.parse(target)
embedded=parsed.findall(".//ProtectedString[@name='Source']")
assert len(embedded)==len(source_manifest)
for node,source in zip(embedded,source_manifest): assert node.text==(ROOT/source).read_text()
names=Counter(spec['name'] for spec in SCENE)
assert all(count==1 for count in names.values()), 'Scene names must be unique'
(ROOT/'world/build-manifest.json').write_text(json.dumps({'static_parts':len(SCENE),'script_count':len(source_manifest),'sources':source_manifest,'zones':len(ZONES)},indent=2)+'\n')

def render_layout():
    import matplotlib
    matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    from matplotlib.patches import Polygon, Circle
    fig,ax=plt.subplots(figsize=(12,12),facecolor='#0c1422')
    ax.set_facecolor('#0c1422')
    for zone in ZONES:
        x,z=zone['position']; color=tuple(c/255 for c in zone['color'])
        ax.plot([0,x],[0,-z],color='#30445c',linewidth=18,zorder=1,solid_capstyle='round')
        ax.plot([0,x],[0,-z],color=color,linewidth=1.2,alpha=.7,zorder=2)
        c,s=math.cos(zone['yaw']),math.sin(zone['yaw'])
        corners=[(x+c*a+s*b,-(z-s*a+c*b)) for a,b in [(-47,-43),(47,-43),(47,43),(-47,43)]]
        ax.add_patch(Polygon(corners,closed=True,linewidth=1.6,edgecolor=color,facecolor='#18283d',zorder=3))
        ax.text(x,-z+13,zone['name'].replace(' ','\n',1),color=color,ha='center',va='center',fontsize=12,fontweight='bold',zorder=5)
        ax.text(x,-z-23,str(ZONES.index(zone)+1).zfill(2),color='#c4d4e7',ha='center',fontsize=10,zorder=5)
    ax.add_patch(Circle((0,0),51,facecolor='#24384f',edgecolor='#75dce5',linewidth=2,zorder=4))
    ax.text(0,0,'CENTRAL\nHUB\n\nGuide / map / quest',color='#eaf3ff',ha='center',va='center',fontsize=11,zorder=6)
    ax.set_xlim(-258,258); ax.set_ylim(-258,269); ax.set_aspect('equal'); ax.axis('off')
    fig.text(.5,.96,'MECHANICS ATLAS',ha='center',color='#eaf3ff',fontsize=26,fontweight='bold')
    fig.text(.5,.928,'Eight connected exhibits for a Roblox development portfolio',ha='center',color='#9db4cf',fontsize=12)
    fig.text(.5,.04,'Layout diagram generated from the project data. Not a Roblox Studio screenshot.',ha='center',color='#9db4cf',fontsize=10)
    fig.savefig(ROOT/'MechanicsAtlas_Layout.png',dpi=150,facecolor=fig.get_facecolor(),bbox_inches='tight')
    plt.close(fig)
render_layout()
print(f'Built {target.name}: {len(SCENE)} static parts, {len(source_manifest)} scripts, {len(ZONES)} zones.')
