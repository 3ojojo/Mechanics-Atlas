from pathlib import Path
import json
import math
import re
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[1]
scene=json.loads((ROOT/'world/scene.json').read_text())
zones=json.loads((ROOT/'world/layout.json').read_text())
names={part['name'] for part in scene}
assert len(names)==len(scene)
required={'HubSpawn','HubTitle','MapConsole','Armory','CraftBench','ShopTerminal','TrialStart','JumpPad','LiftPlatform','LiftTop','LowGravityVolume','GravityConsole','PhysicsCrate','VaultDoor','GardenConsole','DayNightConsole','SystemsTerminal','SystemsDisplay'}
required.update(zone['id']+'Panel' for zone in zones)
required.update('TrialGate'+str(index) for index in range(1,6))
required.update(kind+'Node'+str(index) for kind in ('Ore','Circuit') for index in range(1,5))
required.update('Switch'+str(index) for index in range(1,4))
assert required<=names, sorted(required-names)
for spec in scene:
    assert all(math.isfinite(value) for value in [*spec['size'],*spec['position'],spec['yaw']])
    assert all(value>0 for value in spec['size'])
for source in (ROOT/'src/server').glob('*.lua'):
    for name in re.findall(r'(?:context\.)?get\("([^"\n]+)"\)',source.read_text()):
        assert name in names,(source.name,name)
    for module in re.findall(r'require\(script\.Parent\.([A-Za-z0-9_]+)\)',source.read_text()):
        assert (ROOT/'src/server'/(module+'.lua')).exists(),module
tree=ET.parse(ROOT/'MechanicsAtlas.rbxlx')
scripts=tree.findall(".//ProtectedString[@name='Source']")
manifest=json.loads((ROOT/'world/build-manifest.json').read_text())
assert len(scripts)==manifest['script_count']
for element,path in zip(scripts,manifest['sources']): assert element.text==(ROOT/path).read_text()
parts=[node for node in tree.findall('.//Item') if node.attrib['class'] in ('Part','SpawnLocation')]
assert len(parts)==len(scene)
for part in parts:
    assert part.find("Properties/Vector3[@name='size']") is not None
    assert part.find("Properties/CoordinateFrame[@name='CFrame']") is not None
references={node.attrib['referent'] for node in tree.findall('.//Item')}
assert len(references)==len(tree.findall('.//Item'))
ET.parse(ROOT/'world/AtlasWorld.rbxmx')
json.loads((ROOT/'default.project.json').read_text())
print(f'Package checks passed: {len(zones)} zones, {len(parts)} static parts, {len(scripts)} embedded sources, all required scene references present.')
