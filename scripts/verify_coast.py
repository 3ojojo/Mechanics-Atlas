"""Geometry checks against the exported Parts. Does not simulate Roblox physics."""
from pathlib import Path
import json, math
from xml.etree import ElementTree as ET
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
zones=json.loads((ROOT/'world/layout.json').read_text())
scene=json.loads((ROOT/'world/scene.json').read_text())
by_name={p['name']:p for p in scene}
v=lambda p:np.array(p,dtype=float)
def rot(p):return v(p['matrix']).reshape(3,3)
tree=ET.parse(ROOT/'MechanicsAtlas.rbxlx')
items={o.get('referent'):o for o in tree.iter('Item')}
parts={o.findtext("Properties/string[@name='Name']"):o for o in items.values() if o.get('class') in ('Part','SpawnLocation')}
assert set(parts)==set(by_name)
for p in scene:
    name=p['name']
    mat=rot(p)
    assert np.allclose(mat.T@mat,np.eye(3),atol=1e-6) and abs(np.linalg.det(mat)-1)<1e-6,name
    assert min(p['size'])>=.01 and max(p['size'])<=2048 and 0<=p['alpha']<=1,name
    assert p['shape'] in (0,1,2)
    if p['shape']==0: assert len(set(p['size']))==1
    if p['shape']==2: assert p['size'][1]==p['size'][2]
    obj=parts[name]
    cf=obj.find("Properties/CoordinateFrame[@name='CFrame']")
    assert np.allclose([float(k.text) for k in cf],p['position']+p['matrix'],atol=1e-5),name
    assert bool(p['collide'])==(obj.findtext("Properties/bool[@name='CanCollide']")=='true')
    if 'sign' in p:
        assert obj.findtext('./Item[@class="SurfaceGui"]/Properties/token[@name="Face"]')=='2'
        assert obj.findtext('./Item/Item[@class="TextLabel"]/Properties/string[@name="Text"]')==p['sign'][0]
for ref in tree.iter('Ref'):
    assert ref.text in items
animated=[node for node in items.values() if node.get('class')=='Model']
assert len(animated)==8
for model in animated:
    pivot=items[model.findtext("Properties/Ref[@name='PrimaryPart']")]
    assert pivot in list(model) and 'Axle' in pivot.findtext("Properties/string[@name='Name']")
    for item in model.findall('Item'):
        assert item.findtext("Properties/bool[@name='CanCollide']")=='false'
for i in range(1,9): assert 'Progress'+str(i) in parts
# Cylinder axes are local X. Test occupied points directly in each primitive's local space.
solid=[p for p in scene if p['collide']]
def covered(pts,objects):
    pts=v(pts)
    mask=np.zeros(len(pts),bool)
    colliders=[]
    for p in objects:
        uv=((pts-v(p['position']))@rot(p))/(v(p['size'])*.5)
        if p['shape']==0: inside=(uv**2).sum(axis=1)<1
        elif p['shape']==2: inside=((uv[:,1:]**2).sum(axis=1)<1)&(np.abs(uv[:,0])<1)
        else: inside=(np.abs(uv)<1).all(axis=1)
        if inside.any(): colliders.append(p['name'])
        mask|=inside
    return mask,colliders
def check_clear(path,objects=solid):
    mask,hits=covered(path,objects)
    assert not mask.any(),('Obstruction',hits,v(path)[np.where(mask)[0][0]])
def check_floor(path):
    mask,_=covered(path,solid)
    assert mask.all(),('Missing floor',v(path)[np.where(~mask)[0][0]])
floors,heads=[],[]
for z in zones:
    x,b=z['position']
    dist=math.hypot(x,b)
    dest=dist-32
    for offset in (-2.25,0,2.25):
        for d in np.arange(29,dest+.49,.5):
            pt=v([(d*x+offset*b)/dist,.81,(d*b-offset*x)/dist])
            floors.append(pt)
            for h in [1.56,3.82,6.48]: heads.append(pt+[0,h-.81,0])
    # Local +Z faces the hub. Fast travel lands on the same open lane.
    bridge=by_name[z['id']+'Bridge']
    assert bridge['collide'] and bridge['size'][0]>=10
    for key in ('Floor','Panel'):
        assert z['id']+key in by_name
check_floor(floors)
check_clear(heads)
lift=by_name['LiftPlatform']
check_clear([v(lift['position'])+rot(lift)@v((x,h,z)) for x in (-5.95,0,5.95)
             for z in (-5.95,0,5.95) for h in np.arange(-.48,14.55,.35)],
            [p for p in solid if p!=lift])
for i in range(1,6):
    pad,gate=by_name['TrialPad'+str(i)],by_name['TrialGate'+str(i)]
    assert pad['collide'] and not gate['collide']
    gap=v(gate['position'])-v(pad['position'])
    assert np.allclose(gap,[0,3.42,0],atol=.01)
    check_clear([v(gate['position'])+v((0,h,0)) for h in [0,1.65,3]])
for name in ('VaultDoor','SystemsDisplay','HubTitle'):
    assert by_name[name]['sign']
assert by_name['HubSpawn']['class_name']=='SpawnLocation'
assert by_name['JumpPad']['collide']
print(f"{len(scene)} transforms and sizes, {sum('sign' in p for p in scene)} signs, {len(animated)} cosmetic pivots verified.")
print(f"All 8 bridge approaches passed {len(floors)} floor and {len(heads)} clearance samples. Lift and gate samples passed.")
# All foliage, including noncolliding meshes, must stay out of bridge approaches.
plant_names=('Trunk_','PineStem_','Cypress_','Crown_','BoughLeaf_','Shrub_')
foliage=[p for p in scene if p['name'].startswith(plant_names)]
check_clear(heads,foliage)
# The two garden consoles have separate courts and no imported foliage in their approach.
layout=json.loads((ROOT/'world/garden-layout.json').read_text())
z=next(z for z in zones if z['id']=='Worlds')
a=math.atan2(-z['position'][0],-z['position'][1])
frame=np.array([[math.cos(a),0,math.sin(a)],[0,1,0],[-math.sin(a),0,math.cos(a)]])
origin=v((z['position'][0],0,z['position'][1]))
for kiosk in layout['terminals']:
    actual=by_name[kiosk['id']]
    assert np.allclose(v(actual['position'])[[0,2]],(origin+frame@v((kiosk['x'],2.72,kiosk['z'])))[[0,2]],atol=1e-4)
    walk=[origin+frame@v((kiosk['x']+dx,y,kiosk['z']+dz))
          for dx in (-2,0,2) for dz in np.arange(4.8,10,.45) for y in (1.6,3.5,6.25)]
    check_clear(walk)
    check_clear(walk,foliage)
assert np.linalg.norm(v(by_name['GardenConsole']['position'])-v(by_name['WorldsPanel']['position']))>15
# A grid route checks that opening the gate changes the shortest traversable route.
# This covers exported obstacle geometry, not Roblox's navmesh or Humanoid simulation.
import heapq
ai=next(z for z in zones if z['id']=='AI')
a=math.atan2(-ai['position'][0],-ai['position'][1])
frame=np.array([[math.cos(a),0,math.sin(a)],[0,1,0],[-math.sin(a),0,math.cos(a)]])
origin=v((ai['position'][0],0,ai['position'][1]))
centers=[(x,z) for x in range(-35,36) for z in range(-25,25)]
def route(gate_open):
    objects=[p for p in solid if p['name']!='NavigationGate' or not gate_open]
    occupied=set()
    for dx,dz in [(0,0),(-2.15,0),(2.15,0),(0,-2.15),(0,2.15),(-1.52,-1.52),(1.52,1.52),(-1.52,1.52),(1.52,-1.52)]:
        pts=[origin+frame@v((x+dx,3.5,z+dz)) for x,z in centers]
        mask,_=covered(pts,objects)
        occupied.update(p for p,hit in zip(centers,mask) if hit)
    start,goal=(0,21),(0,-23)
    queue=[(0,start)]
    distances={start:0}
    while queue:
        distance,(x,z)=heapq.heappop(queue)
        if (x,z)==goal:return distance
        if distance!=distances[(x,z)]:continue
        for dx,dz in [(1,0),(-1,0),(0,1),(0,-1)]:
            p=(x+dx,z+dz)
            if abs(p[0])>35 or abs(p[1])>25 or p in occupied:continue
            if distance+1<distances.get(p,10000):
                distances[p]=distance+1
                heapq.heappush(queue,(distance+1,p))
    raise AssertionError('The AI arena has no continuous route')
opened,closed=route(True),route(False)
assert opened==44 and closed>opened+35,(opened,closed)
for p in scene:
    if p.get('sign'):
        label=parts[p['name']].find('./Item[@class="SurfaceGui"]/Item[@class="TextLabel"]')
        size=float(label.findtext('Properties/float[@name="TextSize"]'))
        assert 18<=size<=100,(p['name'],size)
print(f'Visual foliage and garden access checks passed. AI geometry route length {opened} open / {closed} closed.')
