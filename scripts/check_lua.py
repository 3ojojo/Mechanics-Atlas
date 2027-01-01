"""Syntax-load the Lua-compatible Luau sources, then run engine-independent tests."""
from pathlib import Path
import ctypes
import ctypes.util
import json
import math
import os
import xml.etree.ElementTree as ET
ROOT=Path(__file__).resolve().parents[1]
os.chdir(ROOT)
name=ctypes.util.find_library('lua5.4')
if not name: raise SystemExit('Install a Lua 5.4 runner or run tests/domain.test.lua in a compatible runner.')
lua=ctypes.CDLL(name)
lua.luaL_newstate.restype=ctypes.c_void_p
lua.luaL_openlibs.argtypes=[ctypes.c_void_p]
lua.luaL_loadfilex.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_char_p]
lua.luaL_loadfilex.restype=ctypes.c_int
lua.luaL_loadbufferx.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_size_t,ctypes.c_char_p,ctypes.c_char_p]
lua.luaL_loadbufferx.restype=ctypes.c_int
lua.lua_tolstring.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_void_p]
lua.lua_tolstring.restype=ctypes.c_char_p
lua.lua_settop.argtypes=[ctypes.c_void_p,ctypes.c_int]
lua.lua_pcallk.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_ssize_t,ctypes.c_void_p]
lua.lua_pcallk.restype=ctypes.c_int
lua.lua_close.argtypes=[ctypes.c_void_p]
state=lua.luaL_newstate()
lua.luaL_openlibs(state)
def check(status):
    if status:
        message=lua.lua_tolstring(state,-1,None)
        raise RuntimeError(message.decode() if message else f'Lua status {status}')

def place_fixture():
    """Pass the actual place tree, scripts, signs and part positions to the boot test."""
    nodes=[]
    def visit(parent, index):
        for node in parent.findall('Item'):
            props=node.find('Properties')
            kind=node.get('class')
            row=[index,kind,props.findtext("string[@name='Name']")]
            if kind in ('ModuleScript','Script','LocalScript'):
                row.append(props.findtext("ProtectedString[@name='Source']"))
            elif kind in ('Part','SpawnLocation'):
                frame=props.find("CoordinateFrame[@name='CFrame']")
                size=props.find("Vector3[@name='size']")
                row.extend(float(v.findtext(axis)) for v in (frame,size) for axis in 'XYZ')
                row.append(math.atan2(float(frame.findtext('R02')),float(frame.findtext('R22'))))
                row.extend(props.findtext(f"bool[@name='{key}']")=='true'
                           for key in ('CanTouch','CanCollide','Anchored'))
            elif kind=='TextLabel':
                row.append(props.findtext("string[@name='Text']"))
            nodes.append('{'+','.join(json.dumps(v,ensure_ascii=False,allow_nan=False) for v in row)+'}')
            visit(node,len(nodes))
    visit(ET.parse(ROOT/'MechanicsAtlas.rbxlx').getroot(),0)
    return ('return {\n'+',\n'.join(nodes)+'\n}').encode('utf-8')

try:
    files=sorted(ROOT.glob('src/**/*.lua'))
    for file in files:
        check(lua.luaL_loadfilex(state,str(file).encode(),None))
        lua.lua_settop(state,0)
    print(f'{len(files)} source files passed syntax loading',flush=True)
    for test in sorted(ROOT.glob('tests/*.test.lua')):
        check(lua.luaL_loadfilex(state,os.fsencode(test),None))
        argc=0
        if test.name=='boot.test.lua':
            fixture=place_fixture()
            check(lua.luaL_loadbufferx(state,fixture,len(fixture),b'@place_fixture',b't'))
            check(lua.lua_pcallk(state,0,1,0,0,None))
            argc=1
        check(lua.lua_pcallk(state,argc,0,0,0,None))
finally: lua.lua_close(state)
