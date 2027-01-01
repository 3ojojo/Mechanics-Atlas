"""The Tideglass archipelago. All geometry is native, editable Roblox Parts.

Coordinates below are in studs, Y up. Each island's local +Z points at the plaza.
Only walkable surfaces, railings and real obstacles are collidable.
"""
import math as m
import random
import json
from pathlib import Path
import numpy as np
from contextlib import contextmanager
from collections import Counter

pi, tau, sin, cos = m.pi, m.tau, m.sin, m.cos
V = lambda p: np.array(p, dtype=float)
I = np.eye(3)
def X(a): return V([[1,0,0],[0,cos(a),-sin(a)],[0,sin(a),cos(a)]])
def Y(a): return V([[cos(a),0,sin(a)],[0,1,0],[-sin(a),0,cos(a)]])
def Z(a): return V([[cos(a),-sin(a),0],[sin(a),cos(a),0],[0,0,1]])
def polar(r,a,y): return (r*sin(a),y,r*cos(a))
def rgb(s): return tuple(bytes.fromhex(s))
ink,deep,blue,sea,teal,foam,gold,copper,ivory,snow,sand,slate,stone,peach,wood,leaf,bright,green,pink,melon,lemon,violet,sky = map(rgb,
'13293b 1b3d50 305d72 168996 24bbb2 75fff0 fbb950 cb713a f4ead2 fffbee d7c69f 546877 879599 f06743 a16041 146f64 7cc863 27a274 ff87a1 ff754f ffe498 9983f6 4bbaf4'.split())
N,M,P,W,R,G,L,F = 288,1088,272,512,800,1280,820,1312
rng = random.Random(4092)
SCENE=[]
COUNTS=Counter()
BASE,ROT,GROUP = V((0,0,0)),I,'Coast'
@contextmanager
def local(pos=(0,0,0),rot=I,group=None):
    global BASE,ROT,GROUP
    old=BASE,ROT,GROUP
    BASE,ROT,GROUP=BASE+ROT@V(pos),ROT@rot,group or GROUP
    try: yield
    finally: BASE,ROT,GROUP=old

def part(kind,p,s,c,mat=P,rot=I,hit=False,name=None,shape=1,alpha=0,shadow=None,
         sign=None,light=None,cls='Part'):
    if name is None:
        COUNTS[kind]+=1
        name=f'{kind}_{COUNTS[kind]:03}'
    pos=BASE+ROT@V(p)
    r=ROT@rot
    if shadow is None:
        shadow=mat!=N and alpha<.4 and sorted(s)[1]>.45 and not GROUP.startswith(('Orbit','FloatBalloon','Rotor'))
    d=dict(name=name,group=GROUP,position=pos.round(5).tolist(),size=V(s).round(5).tolist(),
           matrix=r.round(8).flatten().tolist(),yaw=round(m.atan2(r[0,2],r[2,2]),8),
           material=mat,color=c,collide=hit,alpha=alpha,shape=shape,class_name=cls,shadow=bool(shadow))
    if sign: d['sign']=sign
    if light: d['light']=light
    SCENE.append(d)
    return d

def disc(kind,p,r,h,c,mat=P,rot=I,**kwargs):
    return part(kind,p,(h,r*2,r*2),c,mat,rot@Z(pi/2),shape=2,**kwargs)
def ball(kind,p,r,c,mat=P,**kwargs): return part(kind,p,(2*r,)*3,c,mat,shape=0,**kwargs)
def line(kind,a,b,w,c,mat=P,d=None,**kwargs):
    a,b=V(a),V(b)
    v=b-a
    length=np.linalg.norm(v)
    f=v/length
    ref=V((0,1,0)) if abs(f[1])<.96 else V((0,0,1))
    right=np.cross(ref,f)
    right/=np.linalg.norm(right)
    rot=np.column_stack((right,np.cross(f,right),f))
    return part(kind,(a+b)/2,(w,d or w,length),c,mat,rot,**kwargs)

def hoop(kind,p,r,t,h,c,mat=P,rot=I,n=24,span=tau,start=0,gap=0,**kwargs):
    for i in range(n):
        a=start+span*(i+.5)/n
        part(kind,V(p)+rot@V(polar(r,a,0)),(2*r*m.tan(span/(2*n))-gap,h,t),c,mat,rot@Y(a),**kwargs)
def plaque(kind,p,w,h,txt,col=ivory,bg=ink,rot=I,**kwargs):
    return part(kind,p,(w,h,.32),bg,P,rot,sign=[txt,col],**kwargs)
def lamp(x,z,y=1,h=4.4,c=lemon):
    disc('LampFoot',(x,y+.24,z),.74,.5,blue,M)
    disc('LampPost',(x,y+h/2,z),.36,h,deep,M)
    disc('LampSocket',(x,y+h-.65,z),.55,.25,gold,M)
    disc('Lantern',(x,y+h,z),.49,1.14,c,N)
    disc('LanternLid',(x,y+h+.66,z),.65,.25,ink,M)

def tree(x,y,z,h,tone='coral',hit=False):
    """Forked trunks and scalloped crowns, with a few hanging seed pods."""
    pal={'coral':('cc4838','fb663c','ff9a48'),'lime':('14775b','52af67','a5d75d'),
        'rose':('b64073','f26e96','ffb49c'),'jade':('085754','188773','43c797'),
        'gold':('d86d27','ffac29','ffe373')}[tone]
    a,b,c=map(rgb,pal)
    with local((x,y,z),Y(rng.uniform(0,tau))):
        disc('Trunk',(0,h*.32,0),h*.059,h*.64,wood,W,hit=hit)
        for side in (-1,1):
            line('Bough',(0,h*.32,0),(side*h*.24,h*.64,0),h*.069,wood,W)
            ball('BoughLeaf',(side*h*.23,h*.66,0),h*.204,a if side<0 else b)
        ball('Crown',(0,h*.8,0),h*.308,b)
        ball('Crown',(0,h*.92,h*.085),h*.201,c)
        ball('Crown',(-h*.1,h*.72,h*.196),h*.173,b)
def pine(x,y,z,h,tint=leaf):
    disc('PineStem',(x,y+h*.24,z),h*.06,h*.48,wood,W)
    for k in range(3):
        u=h*(.32-.067*k)
        part('Cypress',(x,y+h*(.4+.225*k),z),(u,h*.36,u),[tint,green,bright][k],P,Y(.66*k+.4)@Z(.07))
def bush(x,y,z,r=2,flower=True):
    a=rng.uniform(0,tau)
    for k in range(3):
        p=V(polar(r*.56,a+tau*k/3,r*(.35-.09*k)))+V((x,y,z))
        ball('Shrub',p,r*(.87-.12*k),[green,bright,leaf][k])
    if flower:
        for k in range(3):
            p=V(polar(r*.49,a+k,r*(1.19-.113*k)))+V((x,y,z))
            ball('Blossom',p,r*.185,lemon if k==1 else melon)
def pot(x,z,r,h,tone):
    disc('TreeBed',(x,1.46,z),r,.96,ivory,L,hit=True)
    disc('BedBand',(x,1.31,z),r+.07,.18,gold,M)
    disc('BedGrass',(x,2,z),r-.36,.28,green,G)
    tree(x,2,z,h,tone,True)
    for k in range(3):
        a=tau*k/3
        bush(x+r*.57*sin(a),2,z+r*.57*cos(a),r*.34,k==0)

def kiosk(name,x,z,caption,tint=foam,y=1,yaw=0,w=5):
    with local((x,y,z),Y(yaw)):
        part('KioskShoe',(0,.28,0),(w+1,.56,3.65),blue,M)
        part('Terminal',(0,1.72,0),(w,3.28,2.88),ivory,P,hit=True,name=name)
        part('KioskStripe',(0,1.68,1.49),(w-.44,1.15,.13),deep)
        for i in range(3):
            part('Slot',(-w*.34+i*.49,1.7,1.58),(.24,.64,.09),tint if not i else blue,N if not i else M)
        part('Keybed',(0,3.31,.19),(w+.45,.43,3.6),ink,M)
        part('Keyboard',(0,3.56,.94),(w*.67,.08,1.04),slate,P)
        part('StatusLED',(0,3.33,2.02),(w-.16,.11,.1),tint,N)
        with local((0,4.42,-.57),X(-.24)):
            part('Bezel',(0,0,0),(w+.36,2.55,.53),deep,M)
            plaque('TerminalScreen',(0,0,.22),w,2.21,caption,tint)
            for side in [-1,1]:
                part('Latch',(side*(w/2+.12),0,.28),(.16,1.16,.18),gold,M)

def coast():
    with local(group='Open sea'):
        part('Lagoon',(0,-37,0),(1960,2,1960),rgb('1eacca'),P,shadow=False,name='Lagoon')
        # Shore highlights are narrow individual ripples, never a tiled decal.
        for i in range(260):
            a=rng.random()*tau
            r=rng.uniform(62,460)
            part('Whitecap',polar(r,a,-35.94),(rng.uniform(2,16),.08,rng.uniform(.23,1.1)),rgb('a4f4f2'),P,Y(.23),alpha=.25,shadow=False)
        for j in range(22):
            a=j*tau/22+.04
            radius=rng.randrange(325,510)
            h=rng.randint(44,126)
            with local(polar(radius,a,-36),Y(a)):
                for i in range(3):
                    x=(i-1)*rng.randrange(18,39)
                    level=h*(1 if i==1 else rng.uniform(.35,.81))
                    w=rng.randrange(27,72)
                    z=rng.uniform(-18,18)
                    with local((x,0,z),Y(rng.random())):
                        part('SeaStack',(0,level*.5,0),(w,level,w*.92),rng.choice([rgb('41647c'),rgb('55798a'),rgb('698497')]),R)
                        part('MossCap',(0,level,0),(w+1,3,w*.92+1),rng.choice([leaf,green,bright]),G)
                        if i==1:
                            for side in (-1,1): pine(side*w*.27,level,0,rng.uniform(11,24))
                disc('Atoll',(0,.06,0),64,.12,rgb('69dedd'),P)
                disc('AtollShore',(0,.26,0),55,.3,sand,L)
        for j in range(14):
            a=j*tau/14
            with local(polar(485,a,rng.uniform(99,196)),Y(a)):
                for i in range(5):
                    r=rng.uniform(14,29)
                    ball('Cloud',((i-2)*23,rng.uniform(-4,8),0),r,rgb('fff7e9'),P,alpha=.07,shadow=False)
        for i,(x,y,z,body) in enumerate([(-67,63,-213,melon),(202,81,52,teal),(-236,53,111,gold),(63,85,260,pink)]):
            with local((x,y,z),Y(.54*i),'FloatBalloon'+str(i)):
                r=[10,12,8,13][i]
                part('AirshipAnchor',(0,0,0),(.2,.2,.2),ink,name='BalloonAxle'+str(i),alpha=1)
                ball('Envelope',(0,0,0),r,body)
                disc('EnvelopeBand',(0,0,0),r*1.01,r*.33,ivory)
                disc('Pennant',(0,-r*.12,0),r*1.018,.5,gold,M)
                disc('Gore',(0,-r*.72,0),r*.58,r*.46,body)
                disc('Burner',(0,-r,0),r*.29,r*.18,ink,M)
                for s in (-1,1):
                    for t in (-1,1):
                        line('GondolaLine',(s*.21*r,-r,t*.21*r),(s*.18*r,-1.48*r,t*.18*r),.16,deep)
                part('Basket',(0,-1.53*r,0),(.42*r,r*.29,.42*r),wood,W)
                part('BasketRim',(0,-1.43*r,0),(.47*r,.47,.47*r),gold,M)
                ball('BurnerLight',(0,-r*1.12,0),1,lemon,N)

def cliff(radius,hub=False):
    disc('Shallows',(0,-35.86,0),radius+14,.18,rgb('4ddbd7'),P,shadow=False)
    disc('Surf',(0,-35.70,0),radius+10,.17,rgb('a0f4ec'),P,shadow=False)
    disc('Beach',(0,-35.37,0),radius+8,.49,sand,L)
    disc('Bedrock',(0,-19,0),radius-2,34,rgb('354f5d'),R)
    disc('Foundation',(0,-2.42,0),radius,.94,deep,M)
    for i in range(19):
        a=tau*i/19
        r=radius+rng.uniform(-4,2.5)
        h=rng.uniform(21,34.8)
        w=rng.uniform(12,20)
        rot=Y(a+rng.uniform(-.23,.23))
        pos=polar(r,a,-36+h/2)
        part('Basalt',pos,(w,h,12),rng.choice([slate,blue,rgb('38515d'),rgb('677982')]),R,rot)
        part('GreenShelf',polar(r,a,-36+h),(w+.4,1.3,12.6),rng.choice([green,bright,leaf]),G,rot)
        # Cliff planting stays below the walking deck, including bridge approaches.
        if i%3==0:
            x,y,z=polar(radius+8.8,a,min(-5.4,-35+h))
            bush(x,y,z,1.65,False)
    # Two narrow streams break over the seaward ledge.
    for s in (-1,1):
        with local(polar(radius+6.7,pi+s*.4,-1.6),Y(pi+s*.4)):
            part('Outflow',(0,-.6,-4),(8,1.6,10),sea)
            part('Cascade',(0,-17,0),(7.9,34,1.7),rgb('49dfe3'),alpha=.17,shadow=False)
            for k in range(4):
                part('FoamRun',(-3.1+k*2.04,-17,1.02),(.32,rng.uniform(19,34),.16),rgb('b4fffa'),alpha=.3)
                ball('Spray',(-3.75+k*2.5,-34,1),rng.uniform(1.72,2.92),rgb('e1ffff'),shadow=False)

def plaza(zones):
    with local(group='Meridian plaza'):
        cliff(50,True)
        for kind,r,y,h,col,mat in [('LowerRim',52,-2,1.7,deep,M),('GildedRim',52.2,-1,.4,gold,M),('MarbleWalk',52,-.55,.8,ivory,L)]:
            disc(kind,(0,y,0),r,h,col,mat)
        disc('HubFloor',(0,.25,0),51.8,1.5,sand,L,hit=True,name='HubFloor')
        disc('Plaza',(0,1,0),48,.07,ivory,L)
        disc('Inlay',(0,1.04,0),29.3,.06,copper,M)
        disc('Inlay',(0,1.08,0),28.9,.06,ivory,L)
        disc('Inlay',(0,1.10,0),25.9,.06,blue)
        disc('Inlay',(0,1.13,0),25.4,.06,rgb('e8dbc1'),L)
        # A loop of planted terraces leaves all eight spokes walkable.
        for k in range(8):
            a=k*pi/4+pi/8
            with local(polar(39.6,a,0),Y(a)):
                disc('Bay',(0,1.26,0),8.33,.59,blue,L,hit=True)
                disc('BrassEdge',(0,1.59,0),8.48,.13,gold,M)
                disc('Lawn',(0,1.82,0),8.3,.4,green,G)
                tree(0,2,1,rng.uniform(15,21),['coral','jade','gold','rose'][k%4],True)
                for i in [-1,1]:
                    bush(i*4.4,2,-2.6,2.46)
                    lamp(i*8.7,0,h=6.2)
                    line('Fence',(i*8,1.8,11.48),(i*1,1.8,12.1),.6,deep,M,d=1.8,hit=True)
                for i in range(4):
                    part('BenchSlat',(0,2,-9.82+i*.66),(8,.33,.58),wood,W,hit=True)
                for side in (-1,1):
                    part('BenchFoot',(side*3,1.42,-8.8),(.57,1.17,2.6),deep,M,hit=True)
                part('BenchBack',(0,2.92,-7.7),(8,1.52,.44),wood,W,X(.12),hit=True)
            part('CompassTick',polar(27.2,a,1.16),(1.5,.07,1.5),gold,M,Y(a+pi/4))
        part('Spawn',(0,1.03,31),(6,.16,6),ivory,hit=True,name='HubSpawn',alpha=1,cls='SpawnLocation')
        kiosk('MapConsole',10.5,16,'MAP',foam,yaw=-.33)
        disc('GuideSpot',(-6,1.2,16),3,.12,teal)
        disc('GuideSpot',(-6,1.28,16),2.7,.08,ivory)
        # Plinth and inlaid compass.
        for i,(r,h,c,mat) in enumerate([(14.1,.45,deep,L),(13.5,.2,gold,M),(13.1,.52,ivory,L),(12.4,.16,sea,P),(9,.52,teal,P),(8.2,.48,deep,M),(7.85,.28,gold,M),(7.4,.74,ivory,L),(6.72,.42,deep,M),(5.84,.57,foam,N),(5.3,.41,blue,M)]):
            if i==0: y=1.13
            disc('OrreryBase',(0,y+h/2,0),r,h,c,mat,hit=i!=3)
            y+=h
        for i in range(32):
            a=i*pi/16
            part('Bearing',polar(14.96,a,1.185),(.28,.07,1.5 if not i%4 else .67),copper,M,Y(a))
            if not i%4:
                part('Rose',polar(18.8,a,1.181),(.38,.056,5.2),copper,M,Y(a))
                part('RosePoint',polar(21.9,a,1.182),(1.6,.06,1.6),copper,M,Y(a+pi/4))
        for s in [-1,1]:
            for r,h,b,c in [(2.28,1.25,2,deep),(2.01,.32,3.26,gold),(1.61,9.52,3.59,ivory),(1.9,.65,13.1,deep),(1.77,.31,13.8,gold)]:
                disc('BearingTower',(s*10.4,b+h/2,0),r,h,c,M if c!=ivory else L,hit=True)
            part('TowerStripe',(s*10.4,8.23,1.61),(.44,7.65,.12),gold,M)
            part('Gimbal',(s*10.45,16.5,0),(2.3,5,2.3),deep,M)
            part('Axle',(s*10.87,18,0),(4.94,3.5,3.5),gold,M,shape=2)
            part('AxlePin',(s*13.44,18,0),(.51,2.42,2.42),teal,shape=2)
            ball('NorthStone',(s*10.4,20,0),1.03,lemon,N)
        plaque('Brand',(0,4.14,9.7),15,2.98,'MECHANICS ATLAS',ivory,deep,name='HubTitle')
        for dy in [-1.57,1.57]: part('BrandRim',(0,4.14+dy,9.7),(15.48,.2,.54),gold,M)
        for i in range(8):
            x=(i-3.5)*1.65
            part('Socket',(x,6.23,9.7),(.96,.96,.54),deep,M,Z(pi/4))
            part('InlayLight',(x,6.23,10),(.69,.69,.18),slate,P,Z(pi/4),name='Progress'+str(i+1))
        for k in range(10):
            a=pi*(.18+k*.164)
            with local(polar(10.56,a,2.55),Y(a)):
                disc('FountainNozzle',(0,.24,0),.44,.56,deep)
                disc('FountainStream',(0,1.23,0),.18,1.63,foam,N,alpha=.48)
                ball('Drop',(0,2.36,0),.26,foam,N)
        # Three tilted brass races around a suspended turquoise meridian globe.
        ball('HoloOrb',(0,18,0),4.78,teal,P,name='HoloOrb',light=(foam,1.55,24))
        with local((0,18,0)):
            hoop('OuterRace',(0,0,0),10.1,.86,.96,gold,M,X(pi/2),36)
            hoop('OuterRaceTrim',(0,0,0),10.63,.18,.42,copper,M,X(pi/2),36)
            part('Finial',(0,11.43,0),(2.41,2.41,1.2),gold,M,Z(pi/4))
            part('CompassStar',(0,11.43,.15),(1.26,1.26,1.26),lemon,N,Z(pi/4))
            for k,(r,c,tilt) in enumerate([(8.63,deep,.56),(7.23,gold,-.58),(5.06,foam,1.25)]):
                with local(rot=Z(tilt),group='Orbit'+str(k+1)):
                    part('GimbalCenter',(0,0,0),(.2,.2,.2),ink,name='OrbitAxle'+str(k+1),alpha=1)
                    hoop('CelestialRace',(0,0,0),r,.59 if k<2 else .19,.62 if k<2 else .19,c,M if k<2 else N,n=28)
                    if k<2:
                        for j in range(4):
                            a=j*pi/2
                            ball('Moon',polar(r,a,0),.89 if j==0 else .47,peach if j==0 else gold,M)
                            part('AxisTick',polar(r,a,.52),(.18,1.87,.19),ivory)
                    else:
                        hoop('Latitude',(0,1.9,0),4.47,.13,.17,gold,M,n=22)
                        hoop('Latitude',(0,-1.9,0),4.47,.13,.17,gold,M,n=22)
                        hoop('Meridian',(0,0,0),4.92,.13,.16,lemon,N,rot=X(pi/2),n=24)
                        ball('Pole',(0,5.02,0),.42,lemon,N)
                        ball('Pole',(0,-5.02,0),.42,lemon,N)

def bridge(zone,num):
    ident=zone['id']
    x,z=zone['position']
    end=m.hypot(x,z)-41
    mid=(49+end)/2
    length=end-49
    c=zone['color']
    with local(rot=Y(m.atan2(x,z)),group='Pier %02d'%num):
        # Direction stripe and an inward-facing sign visible from the plaza.
        for s in (-1,1):
            part('Promenade',(s*5.27,1.081,40),(.23,.066,21.7),c)
            part('Bollard',(s*6.51,3.34,48.6),(1.09,4.8,1.1),deep,M,hit=True)
            part('BollardCap',(s*6.51,5.78,48.6),(1.31,.38,1.31),gold,M)
            ball('PierBeacon',(s*6.51,6.38,48.6),.55,c,N)
        with local((10.36,0,44.8),Y(pi-.26)):
            part('SignPost',(0,4.65,0),(.71,7.45,.7),deep,M,hit=True)
            plaque('TrailName',(0,8.1,.23),10.7,2.6,zone['short'].upper(),ivory,deep)
            plaque('TrailNo',(0,10.71,.21),3,2.61,f'{num:02d}',ink,c)
            part('SignTop',(0,12.11,.18),(3.46,.22,.77),gold,M)
        part('Spine',(0,-.11,mid),(14,2.14,length),deep,M,Y(pi),hit=True,name=ident+'Bridge')
        part('Teak',(0,.977,mid),(12.85,.08,length-.48),rgb('cd8553'),528)
        for i in range(1,12):
            part('Seam',(0,1.035,49+length*i/12),(12.7,.046,.102),wood)
        for i in range(3):
            for s in (-1,1):
                part('Chevron',(s*.86,1.05,mid+2*i),(2.17,.063,.44),ivory,P,Y(s*.56))
        for s in (-1,1):
            part('BridgeInlay',(s*5.84,1.052,mid),(.18,.056,length),lemon)
            part('Handrail',(s*6.74,3.94,mid),(.55,.49,length),wood,W,hit=True)
            part('Cable',(s*6.74,2.32,mid),(.16,.17,length),gold,M)
            part('Guard',(s*6.74,2.12,mid),(.5,2.88,length),ink,alpha=1,hit=True)
            part('Skirt',(s*6.94,-.21,mid),(.47,.44,length),c)
            for j in range(7):
                v=49+j*length/6
                part('Baluster',(s*6.75,2.21,v),(.71,4.19,.76),blue,M)
                if j in (1,5):
                    part('Pylon',(s*6.75,2.93,v),(1.61,28,1.63),ivory,L,hit=True)
                    part('PylonFork',(s*6.75,14,v),(1.91,4.7,1.91),deep,M)
                    part('PylonCap',(s*6.75,16.65,v),(1.97,.56,1.97),gold,M)
                    disc('PierLight',(s*6.75,17.41,v),.68,1.08,c,N)
                    line('Stay',(s*6.75,14,v),(s*6.75,2,v+(1 if j==1 else -1)*length*.205),.25,deep,M)
                    line('Stay',(s*6.75,14,v),(s*6.75,2,v+(-1 if j==1 else 1)*length*.155),.25,deep,M)
                    line('Diagonal',(s*6.69,-10.34,v),(s*6.69,-1.15,v+(1 if j==1 else -1)*length*.16),1.27,blue,M)
                    disc('Column',(s*6.75,-21,v),1.63,30,blue,M)
                    disc('Footing',(s*6.75,-34,v),3,5.7,deep,M)
                    disc('Wake',(s*6.75,-35.78,v),4.84,.2,rgb('8de4e0'))
            for j in range(6):
                v=49+length*(j+.5)/6
                part('RailLight',(s*6.7,3.52,v),(.43,.26,3.43),c,N)

def entrance(zone,num):
    id=zone['id']
    c=zone['color']
    cliff(46)
    # Cast stone terraces with clipped corners, framed walkways and brass seams.
    part('Court',(0,0,0),(74,2,86),rgb('e5dbc2'),L,hit=True,name=id+'Floor')
    part('CourtWing',(0,-.033,0),(94,2,66),rgb('e5dbc2'),L,hit=True)
    for s in (-1,1):
        for t in (-1,1):
            part('CourtCorner',(s*37,-.072,t*33),(14.16,2,14.16),rgb('e5dbc2'),L,Y(pi/4),hit=True)
            part('Footing',(s*37,-2,t*33),(15,2.0,15),deep,M,Y(pi/4))
            part('CornerBand',(s*37,-1.17,t*33),(15.14,.39,15.14),gold,M,Y(pi/4))
            part('Wall',(s*41.8,1.93,t*37.8),(1,2.17,14.3),blue,M,Y(-s*t*pi/4),hit=True)
        part('Frieze',(s*46.1,0,0),(1.85,4,66),deep,M,hit=True)
        part('SideCap',(s*46.1,2.12,0),(2,.36,66),ivory,L,hit=True)
        part('RailGold',(s*47.08,.53,0),(.16,.53,66),gold,M)
        part('Border',(s*43.1,1.08,0),(.37,.09,65.4),copper)
        part('PierEdge',(s*22.6,.34,42.26),(29.8,3.62,1.42),blue,M,hit=True)
        part('PierCoping',(s*22.6,2.3,42.26),(29.8,.3,1.61),ivory,L)
        for t in [-1,1]:
            lamp(s*44.88,t*27,y=1.5,h=5)
        pot(s*33.2,32.75,5.6,14,'coral' if s==1 else 'lime')
        # Tiered portal with a slim copper canopy.
        part('GateShoe',(s*11.46,2.45,39),(4.84,3.1,4.37),deep,M,hit=True)
        part('GateFoot',(s*11.46,4.08,39),(4.94,.35,4.42),gold,M)
        part('GatePost',(s*11.46,9.1,39),(3.11,11,3.29),ivory,L,hit=True)
        part('GateFin',(s*12.92,10,39),(1.66,17,2.98),blue,M)
        part('GateEye',(s*11.46,9,40.68),(1.3,7.64,.16),deep)
        part('GateNeon',(s*11.46,9,40.79),(.47,6.41,.1),c,N)
        line('ArchBrace',(s*10.28,10.5,39),(s*6.15,15.18,39),1.11,copper,M,d=1.56)
        plaque('IslandIndex',(s*12.33,16.22,41.27),4.23,4.02,f'{num:02d}',ink,c)
        part('WallTrim',(s*9.97,1.15,37.4),(.39,.11,9),c,M)
        for k in range(3): part('MatMark',(s*(4+k),1.163,34.8),(.49,.072,1.97),gold,M,Y(-.38))
    part('Gateway',(0,15.93,39),(29,4.63,4.25),deep,M,hit=True)
    plaque('IslandName',(0,16.22,41.12),19.83,3.74,zone['name'].upper(),snow,deep)
    part('GateRoof',(0,18.48,39),(31,.58,5.4),gold,M)
    part('GateRoof',(0,19.05,39),(28,.63,5.15),blue,M)
    part('GateLight',(0,13.55,39),(17,.27,1),c,N,light=(c,1.1,19))
    part('Landing',(0,1.049,34.2),(18,.087,8.64),deep)
    part('LandingTrim',(0,1.12,30.16),(18.04,.074,.27),c)
    part('LandingTrim',(0,1.12,38.22),(18.04,.074,.27),c)
    kiosk(id+'Panel',-17.55,32,'INFO',c,yaw=.39,w=3.87)
    part('BackWall',(0,1.88,-42),(74,2.56,2),deep,L,hit=True,name=id+'BackWall')
    part('BackWallTrim',(0,3.22,-42),(74,.24,2.11),gold,M)
    for s in (-1,1):
        part('Walkway',(s*45.36,-1.98,0),(5,2.2,66.1),deep,M)
        part('Frieze',(0,-2,s*41.8),(74,2.52,4.8),blue,M)
        part('Goldline',(0,-1.34,s*44.26),(74,.35,.28),gold,M)

def build(zones):
    coast()
    plaza(zones)
    for i,z in enumerate(zones,1):
        bridge(z,i)
        with local((z['position'][0],0,z['position'][1]),Y(z['yaw']),f"{i:02}  {z['name']}"):
            entrance(z,i)
            if z['id'] in EXHIBITS: EXHIBITS[z['id']](z['color'])
    return SCENE
EXHIBITS={}

def yard(x,z,w,d,tone=blue):
    part('Inset',(x,1.043,z),(w,.08,d),tone)
    for s in (-1,1):
        part('DeckStripe',(x+s*(w*.5-1.04),1.105,z),(.22,.046,d-1.82),ivory)
        part('DeckStripe',(x,1.105,z+s*(d*.5-1.04)),(w-2.02,.043,.22),ivory)

def stripe(x,y,z,wide,tint=gold,n=8):
    for i in range(n):
        part('Hazard',(x+wide*((i+.5)/n-.5),y,z),(wide/n*.48,.06,1.17),tint,P,Y(-.5))

def race(tint):
    yard(0,-5,79,62,deep)
    for i in range(-3,4):
        part('Grid',(i*10,1.105,-5),(.1,.04,59),blue)
        part('Grid',(0,1.105,-5+i*8),(75,.042,.1),blue)
    # A lowered start switch is reachable from the floor. Gate normals face the previous pad.
    course=[(-24,4,20),(-15,5,10),(0,6.5,0),(-12,8,-13),(4,9.5,-22),(22,11,-26)]
    for i,(x,h,z) in enumerate(course):
        w,d=(14,12) if i<5 else (16,14)
        part('Column',(x,h/2,z),(w-2,h-1,d-2),blue,M,hit=True)
        part('CourseTrim',(x,h-.94,z),(w-.3,.3,d-.3),gold if i==5 else tint,N)
        part('Pad',(x,h-.42,z),(w,.84,d),ivory,L,hit=True,name=('TrialPad'+str(i) if i else 'TrialStartPad'))
        part('Mat',(x,h+.038,z),(w-.78,.076,d-.73),teal if i<5 else copper)
        if i==0:
            part('Start',(x,h+.19,z),(9,.38,8),deep,hit=True,name='TrialStart')
            stripe(x,h+.42,z+2.7,8,tint,7)
            for j in range(3):
                part('Stair',(x,1.375+j*.375,z+10.53-j*1.79),(8,.75+j*.75,2),ivory,L,hit=True)
            plaque('StartBoard',(-35,6.2,21),8,3.2,'START',foam,deep,Y(1.1))
            part('BoardPost',(-35,3,21),(.87,5,.8),blue,M)
            continue
        last=course[i-1]
        yaw=m.atan2(last[0]-x,last[2]-z)
        color=tint if i<5 else lemon
        with local((x,h,z),Y(yaw)):
            part('Trigger',(0,3,0),(9,6,.14),color,N,name='TrialGate'+str(i),alpha=.9)
            for side in [-1,1]:
                part('Frame',(side*4.82,3.72,0),(.8,7.44,.9),ink,M)
                part('Strip',(side*4.71,3.8,.47),(.42,6.94,.17),color,N)
                line('Cut',(side*4.82,7.42,0),(side*3,9.32,0),.82,deep,M)
                part('Cuff',(side*4.82,.78,0),(1.27,1.56,1.33),gold,M)
            part('Frame',(0,9.21,0),(6.5,.89,.97),deep,M)
            plaque('Checkpoint',(0,9.3,.66),4.77,2.28,f'{i:02}' if i<5 else 'FINISH',ink,color)
        if i<5:
            nxt=course[i+1]
            with local((x,h+.125,z),Y(m.atan2(nxt[0]-x,nxt[2]-z))):
                for s in [-1,1]:
                    part('CourseArrow',(s*.89,0,3.75),(2.2,.056,.4),snow,P,Y(s*.51))
    disc('JumpRim',(26,1.38,19),6.7,.65,deep,M,hit=True)
    disc('Launch',(26,1.83,19),5.8,.39,gold,N,hit=True,name='JumpPad')
    for j in [-1,1]:
        for s in [-1,1]:
            part('Boost',(26+s*1.29,2.05,19+j*1.66),(3.2,.08,.73),deep,P,Y(-s*.61))
    # Striped race pylons and an aerial wind marker.
    for i,x in enumerate([-35,-25,-15,-5,5,15,25,35]):
        h=17+(i%3)*4
        part('Tower',(x,1+h/2,-37),(6,h,5),blue,M,hit=True)
        part('RaceBanner',(x,h*.57,-34.44),(4.36,h*.7,.39),teal if i%2 else peach,F)
        for k in range(2):
            part('FinishCheck',(x+(1 if k else -1)*1.04,h-2.53+2*k,-34.18),(2.12,2.08,.16),ivory)
        part('PylonTip',(x,h+1.5,-37),(6.5,1,5.5),gold,M)
    for s in [-1,1]:
        part('Mast',(s*38,15,0),(.6,28,.67),ivory,M)
        for k in range(4):
            part('WindSock',(s*(37.5-k*2),28.3+k*.31,0),(2.14,3-k*.48,3-k*.48),peach if k%2==0 else ivory,P,Z(-s*.16),shape=2)

def range_deck(c):
    yard(0,-7,78,57,blue)
    for i,x in enumerate([-24,0,24]):
        z=-30 if i==1 else -24
        with local((x,0,0)):
            part('Lane',(0,1.11,-7),(15,.053,53),deep)
            for s in (-1,1):
                part('Track',(s*7,1.16,-7),(.25,.051,53),peach)
                for k in range(5):
                    part('RangeMarker',(s*6.12,1.17,-17+8*k),(1.56,.056,.33),ivory)
            part('TargetPlinth',(0,1.42,z),(9,.84,7),ink,M,hit=True,name='TargetPlinth'+str(i))
            disc('RespawnRing',(0,1.94,z),3,.22,c,N)
            disc('RespawnPlate',(0,2.09,z),2.45,.14,deep,M)
            part('Backstop',(0,10.49,-37.62),(23,19,3.4),ink,M,hit=True)
            for j in range(5):
                part('Baffle',((j-2)*4.24,10.2,-35.62),(4,17.5,1.6),deep if j%2 else blue,M)
            for k,r in enumerate([8.25,7.23,5.46,3.74,1.87]):
                disc('Bullseye',(0,10,-34.78+k*.17),r,.2,[deep,peach,ivory,peach,ink][k],P,X(pi/2))
            plaque('LaneNumber',(0,21.4,-34.77),7,3.51,'A'+str(i+1),ivory,deep)
            if i!=1:
                part('Cover',(0,2.61,6),(12,3,3),deep,M,hit=True,name='RangeCover'+str(i))
                part('BarrierFace',(0,2.65,7.54),(10.93,2.4,.3),peach)
                part('BarrierTop',(0,4.18,6),(12.42,.44,3.37),ivory,L)
                for j in range(6):
                    part('Chevron',(-4.3+j*1.7,2.51,7.77),(.56,1.69,.24),snow,P,Z(-.52))
            stripe(0,1.17,16,11,c,10)
    for x in (-36,-12,12,36):
        part('Buttress',(x,13,-36),(1.81,24,5.58),peach,M,hit=True)
        part('Beam',(x,24.31,-30),(1.31,1.8,18),deep,M)
        line('Brace',(x,15,-35),(x,24,-24),1.13,ivory,M)
    part('Canopy',(0,25.86,-30),(76,1.29,19),blue,M)
    part('LeadingEdge',(0,25.4,-20.46),(77,1.86,1),peach,M)
    for x in [-24,0,24]:
        part('Floodlight',(x,24.65,-22),(14,.56,1.4),lemon,N,light=(lemon,1.42,19))
    kiosk('Armory',-6.6,24,'BLASTER',c,w=7.55)
    for s in [-1,1]:
        for j in range(3): freight(s*(33+j%2*5),1+(4.25 if j==2 else 0),15,4.24,peach if j==2 else wood)
def freight(x,y,z,size,c):
    part('Cargo',(x,y+size/2,z),(size,size,size),c,W,hit=True)
    for s in [-1,1]:
        part('Strap',(x+s*size*.32,y+size/2,z),(size*.145,size+.11,size+.12),deep,M)
    part('Label',(x,y+size*.58,z+size*.51),(size*.38,size*.19,.17),ivory)
def lighthouse(x,z,h,accent):
    with local((x,0,z)):
        for k in range(5):
            disc('BeaconTower',(0,h*(k+.5)/5+1,0),6.84-k*.62,h/5,accent if k%2 else ivory,L,hit=True)
        for offset,r,thick,color in [(1,7.11,1.5,deep),(2.04,6.2,.44,gold),(4.85,3.24,5.4,lemon),(7.68,4.32,.68,deep),(8.51,3.66,1,accent),(9.5,2.67,1,accent),(10.5,1.6,1,gold)]:
            disc('LightHouseTop',(0,h+offset,0),r,thick,color,N if color==lemon else M)
        for i in range(8):
            a=i*pi/4
            part('BeaconStanchion',polar(3.66,a,h+4.78),(.42,5.6,.42),deep,M,Y(a))
        part('SignalPole',(0,h+13,0),(.31,4.45,.31),deep,M)
        ball('Marker',(0,h+15,0),.65,gold,N)
def navigation(c):
    yard(0,0,68,57,rgb('637880'))
    for side in (-1,1):
        x=side*18
        part('RouteWall',(x,5,-2),(21,8,3),blue,L,hit=True,name='NavigationWall'+('A' if side<0 else 'B'))
        part('WallCap',(x,9.15,-2),(21.4,.4,3.4),ivory,L)
        part('Rim',(x,8.62,-.42),(20.2,.26,.18),c,N)
        plaque('RoutingLabel',(x,5,-.4),13.8,3.35,'DETOUR '+('LEFT' if side<0 else 'RIGHT'),snow,deep)
        for i in range(5): bush(x-8+i*4,9.35,-2,1.52,i%2==0)
        for xoff in (-10.5,10.5):
            part('WallPost',(x+xoff,5,-2),(1.3,8.1,3.4),deep,L,hit=True)
        for z in (-14,12):
            part('LaneDirection',(side*32,1.18,z),(3.24,.1,2.2),c,P)
            for i in range(3):
                part('LaneDash',(side*32,1.19,z-3-i*1.8),(.36,.06,1.04),ivory)
    part('RoutingGate',(0,5,-2),(14.4,8,2.6),peach,M,hit=True,name='NavigationGate')
    for side in (-1,1):
        part('GateTrack',(side*7.76,10,-2),(.75,18,1.5),deep,M)
        part('GateTrackLED',(side*7.76,10,-1.18),(.22,17,.15),c,N)
    part('GateHeader',(0,19,-2),(17.3,1.5,3.25),gold,M)
    plaque('GateState',(0,7,-.55),11.8,2.6,'ROUTE CLOSED',ivory,deep,name='NavigationGateLabel')
    stripe(0,1.17,1.1,12,gold,11)
    stripe(0,1.17,-5.1,12,gold,11)
    for name,z,col,caption in [('RouteStart',21,gold,'START'),('RouteGoal',-23,foam,'GOAL')]:
        disc(name,(0,1.2,z),4.2,.15,col,N,name=name)
        disc('DockCore',(0,1.31,z),3.6,.08,deep)
        plaque('DockLabel',(0,1.9,z+3.5),5.6,1.4,caption,ivory,deep)
        part('Beacon',(0,1.5,z),(1.2,.25,1.2),col,N,Y(pi/4))
    kiosk('AITestConsole',24,23,'SEND ROBOT',c,w=6.3)
    kiosk('AIGateConsole',-25,13,'BARRIER',gold,w=6.3)
    plaque('NavigationBoard',(21,11,18),18,7,'PATHFINDER\nSEND ROBOT\nTOGGLE GATE',snow,deep,name='NavigationDisplay')
    for x in (12.2,29.8):
        part('DisplayMast',(x,7,18),(.7,12,.8),deep,M,hit=True)
        part('DisplayBracket',(x,7.4,18),(1.2,.6,1.3),gold,M)
    lighthouse(-23,-34,37,violet)
    for side in (-1,1):
        for k in range(4): pine(side*39.5,1,-24+k*13,rng.uniform(13,24))
        for k in range(3): bush(side*39,1,-18+k*13,2.4)
    for j in range(4):
        part('SignalCabin',(j*9-7,4.5,-35),(8.2,7,9),ivory,L,hit=True)
        part('SignalScreen',(j*9-7,5,-30.44),(6.2,3,.24),deep)
        part('Pulse',(j*9-7,5,-30.24),(4.78,.52,.22),c,N)
    part('StationRoof',(6.54,8.5,-35),(37,1,11),violet,M)
def works(c):
    yard(0,-10,74,37,rgb('89735a'))
    for k in [0,1]:
        z=[-19,-2][k]
        part('FeedLine',(0,1.13,z),(71,.106,9.1),deep,M)
        for j in range(24):
            part('Roller',(-34+j*2.96,1.21,z),(.63,.13,8.44),slate,M)
        for i,x in enumerate([-30,-10,10,30],1):
            kind='Circuit' if k else 'Ore'
            disc('Carousel',(x,1.6,z),4.45,.94,ink,M,hit=True,name=kind+'Plinth'+str(i))
            disc('CarouselLip',(x,2.13,z),4,.22,foam if k else gold,N)
            disc('Turntable',(x,2.32,z),3.68,.24,blue,M)
            # Collectible disappears on harvesting. Its plinth stays in place.
            part('Resource',(x,4.56,z),((3.57,3.57,.89) if k else (3.29,3.29,3.29)),foam if k else gold,P if k else M,Y(.36)@Z(pi/4)@X(.33 if not k else 0),hit=False,name=kind+'Node'+str(i))
    for s in [-1,1]:
        x=27*s
        for j in range(2):
            h=28+j*11
            with local((x+j*s*7,0,-34)):
                disc('Exhaust',(0,h/2,0),3.11,h,blue,M,hit=True)
                for k in range(4):
                    disc('StackBand',(0,h-1-k*3.36,0),3.46,1.76,ivory if k%2 else copper,M)
                disc('ExhaustRim',(0,h+.32,0),3.8,1.04,deep,M)
                disc('ExhaustGlow',(0,h+.9,0),2.45,.2,melon,N)
        for j in range(3):
            freight(s*(31+5.12*(j%2)),1+5.05*(j//2),17,5.02,copper)
    part('Workshop',(0,9,-35),(44,16,11),copper,M,hit=True)
    part('Rooftop',(0,17.35,-35),(46,1,12),deep,M)
    for i in range(8):
        part('FactoryWindow',(-18.2+i*5.2,12,-29.44),(4.27,5.75,.26),deep)
        part('Glass',(-18.2+i*5.2,12,-29.29),(3.62,5.1,.22),lemon,N)
        part('Mullion',(-18.2+i*5.2,12,-29.13),(.21,5.3,.13),ink)
    for x in [-21,21]:
        part('Gantry',(x,15,-12),(2,28,2),gold,M,hit=True)
        part('Foot',(x,3,-12),(3.44,4,4.7),ink,M,hit=True)
        line('Knee',(x,20,-12),(x*.59,29,-12),1.16,copper,M)
    part('Crane',(0,30,-12),(52,3.42,3.88),gold,M)
    part('GantryRail',(0,28.19,-12),(53,.49,2.11),ink,M)
    for i in range(15):part('Warning',(-23.17+i*3.33,30,-10),(1.44,3.35,.16),ink,P,Z(-.43))
    part('Winch',(8,28,-12),(6,4,5),peach,M)
    for x in [6,10]:line('Cable',(x,28,-12),(x,19,-12),.19,ink,M)
    freight(8,13,-12,6,wood)
    kiosk('CraftBench',-9,19,'CRAFT',gold,w=7)
    kiosk('ShopTerminal',9,19,'TRAILS',foam,w=7)
    for x in [-9,9]:
        stripe(x,1.07,23,8,ink)
    plaque('Foundry',(0,19.5,-32),22,4.37,'TIDEGLASS   /   04',gold,deep)

EXHIBITS.update(Traversal=race,Combat=range_deck,AI=navigation,Workshop=works)

def physics(c):
    yard(0,-4,80,56,slate)
    part('LiftPlatform',(-23,2,-3),(12,1,12),gold,1056,hit=True,name='LiftPlatform')
    part('LiftDeck',(-23,16,-21.3),(23,1,24),blue,1056,hit=True,name='LiftDeck')
    stripe(-23,16.56,-10.3,19,gold,12)
    kiosk('LiftTop',-23,-24,'UPLINK',c,y=16.5,w=6)
    for s in [-1,1]:
        x=-23+8*s
        part('LiftGuide',(x,10.8,-3),(1.3,19.6,1.48),blue,M,hit=True)
        part('LiftLED',(x,10.8,-2.23),(.38,18.14,.09),c,N)
        for k in range(5):
            part('Level',(x,3.41+3.1*k,-3),(1.77,.59,1.79),gold,M)
        for z in (-14,-30):
            part('Support',(-23+9.4*s,8.4,z),(2.04,15.29,2.02),blue,M,hit=True)
            line('Gusset',(-23+9.5*s,8.4,z),(-23+3*s,15.7,z),1.15,gold,M)
        part('GuardRail',(-23+11.18*s,17.7,-21.3),(.6,2.4,24),ivory,L,hit=True)
    plaque('LiftSign',(-23,21.61,-3),18.41,3.06,'SKYLIFT',snow,deep)
    part('GravityField',(22,10,-1),(28,18,28),sky,P,name='LowGravityVolume',alpha=.83)
    for s in [-1,1]:
        for t in [-1,1]:
            x,z=22+s*14,-1+t*14
            part('Emitter',(x,10,z),(.79,18,.78),deep,M,hit=True)
            for k in [2.7,17.4]:
                part('EmitterBand',(x,k,z),(1.46,3.46,1.42),c,N)
        for h in (1.29,19):
            part('EnergyRail',(22+s*14,h,-1),(.31,.28,28),c,N)
            part('EnergyRail',(22,h,-1+s*14),(28,.28,.31),c,N)
    plaque('FieldLabel',(22,20.45,13),14,2.96,'LOW GRAVITY',ivory,deep)
    kiosk('GravityConsole',10,20,'FIELD',c,yaw=-.45)
    part('Crate',(25,3.86,-26),(5,5,5),copper,528,hit=True,name='PhysicsCrate')
    stripe(25,1.15,-22,13,gold)
    part('PendulumBeam',(26,24,27),(18,1.65,2.4),blue,M,hit=True,name='PendulumBeam')
    for x in [17,35]:
        part('PendulumSupport',(x,12.5,27),(1.53,23,1.5),deep,M,hit=True)
        part('PierFoot',(x,3.61,27),(2.22,5.3,2.22),gold,M)
        part('Elbow',(x,24,27),(2.73,2.73,2.73),gold,M)
    # The rotor rides on a local cosmetic axle, separate from the simulated lift.
    disc('Windtower',(0,20,-36),2.82,38,ivory,L,hit=True)
    for k in range(3):disc('TowerBand',(0,6+k*7,-36),3.11,.76,teal,M)
    disc('Generator',(0,39,-35),3.93,8.8,deep,M,X(pi/2))
    with local((0,39,-29),group='RotorWind'):
        part('Axle',(0,0,0),(.33,.33,.33),blue,name='RotorAxle',alpha=1)
        for i in range(3):
            with local(rot=Z(i*tau/3+.22)):
                part('TurbineArm',(0,6,0),(1.55,12,.81),gold,M)
                part('Blade',(-1.1,15.38,0),(3.73,18,1.07),ivory,P,Z(.12)@Y(.24))
                part('BladeTip',(-2.34,25.46,0),(3.73,2.46,1.07),peach,P,Z(.12)@Y(.24))
        disc('Nose',(0,0,0),3.21,2.56,teal,M,X(pi/2))
        ball('NoseCone',(0,0,1),2.52,gold,M)
def vault(c):
    yard(0,-1,74,50,rgb('2a5556'))
    for s in [-1,1]:
        for i in range(3):
            x=s*(15.4+i*8.8)
            h=32-i*5.4
            part('TempleStep',(x,h/2,-24),(9,h,16),leaf if i%2 else deep,L,hit=True)
            part('TempleCoping',(x,h,-24),(9.6,1.2,16.4),gold,M)
            part('Ledge',(x,h-1.44,-24),(9.2,1.07,17),ivory,L)
            part('Pillar',(x,h/2,-14),(4.37,h+1,4.28),ivory,L,hit=True)
            part('PillarStripe',(x,h/2,-11.77),(.43,h-6,.24),gold,M)
            for y in [2.6,h-1]:
                part('Plinth',(x,y,-14),(5.3,2.6,5.18),deep,M)
                part('Gilt',(x,y+1.37,-14),(5.51,.28,5.23),gold,M)
            if i>0: tree(x,h+.68,-22,9,'lime')
        for i in range(3):
            pine(s*40,1,12-i*11,14+i*3,leaf)
            bush(s*36.4,1,12-i*11,2.8)
        part('VaultWall',(s*22,8.5,-16),(27,15,2),blue,M,hit=True)
        line('FloorWire',(s*18,1.14,13),(s*18,1.14,-6),.29,gold,M,d=.08)
        line('FloorWire',(s*18,1.14,-6),(s*7,1.14,-12),.29,gold,M,d=.08)
    part('Shutter',(0,8.5,-16),(17,15,2),deep,1088,hit=True,name='VaultDoor',sign=['LOCKED',gold])
    part('DoorPocket',(0,24.82,-17),(21,17.5,7),teal,L,hit=True)
    for i in range(4):
        part('Crown',(0,33.69+i*1.82,-17),(27-i*4.8,1.82,10-i*1.6),[leaf,gold,deep,gold][i],M)
    part('CrownJewel',(0,42.8,-17),(5,5,5),c,N,Y(pi/4)@Z(pi/4))
    plaque('Hint',(0,17.36,-12.84),18,3.31,'II    |    I    |    III',lemon,ink)
    disc('Dial',(0,25.12,-12.85),6.73,1.3,gold,M,X(pi/2))
    disc('Dial',(0,25.12,-12.04),6.03,.6,ink,M,X(pi/2))
    for i in range(12):
        a=tau*i/12
        part('DialMark',(5.15*sin(a),25.12+5.15*cos(a),-11.66),(.56,1.1,.27),c,N,Z(-a))
    part('DialStone',(0,25.12,-11.56),(4.76,4.76,1.51),gold,M,Z(pi/4))
    part('DialStone',(0,25.12,-10.63),(3.01,3.01,.92),c,N,Z(pi/4))
    for i,x in enumerate([-17,0,17],1):
        disc('LockRing',(x,1.33,14),4.8,.44,gold,M,hit=True)
        disc('LockSocket',(x,2.36,14),3.74,1.76,deep,M,hit=True)
        disc('LockSwitch',(x,3.64,14),3.34,.84,c,N,hit=True,name='Switch'+str(i))
        plaque('Code',(x,2.41,17.57),3.41,1.59,'I'*i,lemon,ink)
        for j in range(i):part('Number',(x+(j-(i-1)/2)*1.08,4.13,14),(.53,.14,3.06),deep)
    disc('GemPlinth',(0,2,-30),5,2,deep,L,hit=True)
    part('Gem',(0,7,-30),(5.6,5.6,5.6),c,N,Y(pi/4)@Z(pi/4)@X(.61),name='VaultCrystal',light=(c,2.3,24))
    for s in [-1,1]:
        part('ReturnPath',(s*41,1.12,-21),(5,.19,22),sand,L)
def garden(c):
    # Permanent landscaped border surrounds seed-dependent interior planting.
    for side in [-1,1]:
        part('GardenBed',(side*23,1.061,-6),(31.8,.116,52.4),rgb('4aa674'),G)
        part('Stream',(side*7.42,1.17,-6),(4.54,.173,52.3),teal,P)
        part('GardenPathEdge',(side*5.18,1.22,-6),(.4,.25,52.36),wood,W)
        part('GardenPathEdge',(side*9.72,1.16,-6),(.4,.23,52.36),slate,R)
        for j in range(10):
            z=16.4-j*4.87
            part('BrookRipple',(side*7.5,1.28,z),(rng.uniform(.96,2.68),.064,.15),foam)
            if j%3==1:lamp(side*5.17,z,h=2.56)
        for k in range(5):
            tree(side*39.3,1,18.54-k*11.11,13+(k%3)*3,'rose' if k%3 else 'jade',True)
            bush(side*38,1,14.2-k*11,3)
        for z in [10,-15]:
            part('Footbridge',(side*7.6,1.33,z),(6,.36,4.9),wood,528,hit=True)
            for t in [-1,1]: part('Railing',(side*7.61,1.84,z+t*2.43),(6.3,.8,.3),peach,W)
    layout=json.loads((Path(__file__).resolve().parents[1]/'world/garden-layout.json').read_text())
    for config in layout['terminals']:
        with local((config['x'],0,config['z']),Y(config['yaw'])):
            part('ConsoleCourt',(0,1.15,0),(11.5,.3,10.5),ivory,L,hit=True)
            for sign in (-1,1):
                part('CourtEdge',(sign*5.52,1.32,0),(.22,.09,10.5),copper,M)
            kiosk(config['id'],0,0,config['caption'],c if config['x']<0 else gold)
    for s in (-1,1):
        for j in range(3):
            x=s*(17+j*7)
            t=-22+j*13
            bush(x,1.1,t,2.89)
            bush(x+2.7*s,1.2,t-2.4,1.4)
    for spec in layout['trees']:
        tree(spec['x'],1.15,spec['z'],spec['height'],spec['tone'],False)
    for i in range(18):
        part('SteppingStone',(0,1.19,20-i*3.14),(9.63,.36,2.89),ivory if i%2 else sand,L,hit=True,name='GardenPath' if not i else None)
    for j in range(9):
        x=(j-4)*7.45
        h=11+13*cos(j*.74)**2+8*(1 if j==4 else 0)
        part('Cliff',(x,h/2,-37),(9,h,7.97),rng.choice([slate,rgb('416474'),blue]),R,Y(rng.uniform(-.2,.2)),hit=True)
        part('Lichen',(x,h,-37),(8.82,1.22,8.4),green,G)
        if j in (1,7):tree(x,h,-37,16,'rose')
        if j in (3,5):
            part('Spring',(x,h*.5,-32.67),(5.2,h,.92),sky,P,alpha=.13)
            for n in range(5):
                part('Waterline',(x-2+n,1+h*.55,-32.16),(.23,h*.76,.27),foam,N,alpha=.49)
                ball('Foam',(x-2+n,1.3,-31.58),1.2,ivory)
    # Moon gate turned upright.
    for rad,w,col in [(10.27,1.65,peach),(11.22,.29,gold),(9.36,.19,lemon)]:
        hoop('MoonGate',(0,6.8,-23),rad,w,1.72,col,M if col==gold else P,X(-pi/2),n=23,span=pi*1.37,start=-.685*pi)
    for s in [-1,1]:
        part('GardenPillar',(s*9.48,5,-23),(2,9,2.4),peach,W,hit=True)
        part('GardenGilt',(s*9.48,2.24,-23),(2.62,2.44,2.84),deep,M)
        lamp(s*4.16,-28,h=5.26)
    plaque('SpringName',(0,17.03,-21.97),7.05,2.77,'BLOOM',lemon,deep)
def observatory(c):
    yard(0,-7,72,51,deep)
    for k,(h,r,depth,col) in enumerate([(3,24,6,blue),(7,22,2,ivory),(10,21,4,deep),(13,20,.91,gold)]):
        disc('ObservatoryDais',(0,h,-27),r,depth,col,M if k in (2,3) else L,hit=True)
    ball('Dome',(0,11,-27),19,blue,M,hit=True)
    disc('Equator',(0,17.5,-27),18.37,.62,gold,M)
    hoop('DomeRail',(0,11,-27),19.37,.73,.78,ivory,M,Z(pi/2),n=20)
    # Brass telescope on an inclined optical axis.
    with local((0,24,-27),Y(-.79)@X(-.67)):
        for a,b,r,col in [(-12,1,6.42,deep),(1,15,5.21,ivory),(15,26,4.35,teal),(26,33,3.75,ivory),(33,36,5.26,gold),(36,37,4.32,deep),(37,37.41,3.53,sky)]:
            disc('Barrel',(0,0,(a+b)/2),r,b-a,col,M if col not in (sky,ivory) else P,X(pi/2))
        for i,(z,r) in enumerate([(1,6.66),(4,5.64),(13,5.64),(16,4.68),(26,4.8),(31,4.12)]):
            disc('LensBand',(0,0,z),r,.81,gold,M,X(pi/2))
        for s in [-1,1]:
            line('Brace',(s*5,0,3),(s*5,0,24),.82,deep,M)
    part('Monitor',(0,7.2,-1.76),(22,11,1.8),ink,M,hit=True,name='SystemsDisplay',sign=['ATLAS   /   08',foam])
    for s in [-1,1]:
        part('EdgeLED',(s*11.13,7.2,-.83),(.42,11.5,.38),foam,N)
        part('DisplayLeg',(s*7.65,1.41,-1.74),(1.4,2,1.2),gold,M)
        for i in range(3):
            z=10-12.32*i
            x=s*(22+4*i)
            part('Rack',(x,7,z),(6.9,12,6),ink,M,hit=True)
            part('ServerLid',(x,13.24,z),(7.26,.64,6.35),ivory,M)
            for j in range(6):
                part('Blade',(x,2.24+j*1.84,z+3),(6.49,1.54,.34),blue,M)
                part('DriveLight',(x-.82,2.42+j*1.84,z+3.23),(4.07,.34,.12),foam if j%3 else gold,N)
                part('DrivePin',(x+2.34,2.42+j*1.84,z+3.26),(.48,.46,.19),c)
            line('Bus',(x,1.16,z+2),(x,1.16,17),.34,foam,N,d=.06)
        for j in range(3):
            part('Bus',(s*15,1.15,16+j*.69),(24,.069,.21),c if not j else gold)
    kiosk('SystemsTerminal',0,20,'SAVE',foam,w=7.67)
    for i in range(3):
        hoop('MapOrbit',(0,1.141,5.4),4.2+2.55*i,.13,.08,gold if i==0 else blue,M,n=22)
        ball('Star',polar(4.2+2.55*i,i*2,0)+V((0,1.36,5.4)),.56,lemon,N)
EXHIBITS.update(Physics=physics,Puzzle=vault,Worlds=garden,Systems=observatory)
