# Run from the repo root:  python3 tools/gen_item_models.py src/shared/Config/ItemModels.luau /tmp/models.json
# Generates src/shared/Config/ItemModels.luau: part-built 3D models for every gun + common items.
# Coordinates: -Z = forward (barrel), +Y = up, +X = right. Units = studs.
import json, sys
STEEL=(38,39,42); BLUED=(28,30,34); POLY=(30,30,32); OLIVE=(70,74,56); FDE=(150,128,96)
WOOD=(104,66,38); DWOOD=(72,46,28); RUBBER=(18,18,18); BRASS=(170,140,70); CHROME=(140,142,146)
GLASS=(40,60,70)
M='Metal'; P='SmoothPlastic'; W='Wood'; G='Glass'; F='Fabric'

class Model:
    def __init__(s): s.parts=[]; s.grip=(0,-0.4,0.4); s.muzzle=(0,0,-2)
    def box(s,n,size,pos,color,mat=P,rot=(0,0,0)):
        s.parts.append(dict(n=n,s='B',size=size,pos=pos,rot=rot,c=color,m=mat))
    def cyl(s,n,dia,length,pos,color,mat=M,axis='Z',rot=None):
        r={'Z':(0,0,0),'Y':(90,0,0),'X':(0,90,0)}[axis] if rot is None else rot
        s.parts.append(dict(n=n,s='C',size=(dia,dia,length),pos=pos,rot=r,c=color,m=mat))
    def ball(s,n,d,pos,color,mat=M):
        s.parts.append(dict(n=n,s='S',size=(d,d,d),pos=pos,rot=(0,0,0),c=color,m=mat))

def round_edges(m,w,h,length,center,color,mat,top=True,bottom=False):
    # small cylinders along the long edges make a block read as rounded
    x,y,z=center
    r=min(w,h)*0.32
    for sx in (-1,1):
        if top: m.cyl('Edge',r,length,(x+sx*(w/2-r/2+0.005),y+h/2-r/2+0.005,z),color,mat)
        if bottom: m.cyl('Edge',r,length,(x+sx*(w/2-r/2+0.005),y-h/2+r/2-0.005,z),color,mat)

def pins(m,w,y,zs,color=STEEL):
    for z in zs:
        m.cyl('Pin',0.05,w+0.03,(0,y,z),color,M,'X')

def rail(m,z0,z1,y,w=0.12,color=BLUED):
    m.box('Rail',(w,0.05,z1-z0),(0,y,(z0+z1)/2),color,M)
    n=int((z1-z0)/0.12)
    for i in range(n):
        m.box('RailTooth',(w+0.02,0.035,0.05),(0,y+0.04,z0+0.06+i*0.12),color,M)

def trigger(m,z,y=-0.2,color=POLY):
    m.box('Trigger',(0.04,0.12,0.04),(0,y-0.06,z),STEEL,M,(-15,0,0))
    m.box('GuardBottom',(0.06,0.03,0.34),(0,y-0.17,z+0.02),color)
    m.box('GuardFront',(0.06,0.17,0.03),(0,y-0.08,z-0.15),color)

def pistol_grip(m,z,y=-0.2,color=POLY,mat=P,angle=-18,h=0.55,w=0.2,d=0.26):
    m.box('PistolGrip',(w,h,d),(0,y-h/2+0.04,z+0.05),color,mat,(angle,0,0))
    # finger grooves / back strap detail
    m.box('GripPanel',(w+0.02,h*0.7,d*0.6),(0,y-h/2,z+0.08),tuple(max(0,c-8) for c in color),mat,(angle,0,0))

def scope(m,z,y,length=1.0,dia=0.17,color=BLUED):
    m.cyl('ScopeTube',dia,length,(0,y,z),color)
    m.cyl('ScopeBell',dia*1.45,0.26,(0,y,z-length/2+0.1),color)
    m.cyl('ScopeEye',dia*1.3,0.2,(0,y,z+length/2-0.08),color)
    m.cyl('ScopeLens',dia*1.3,0.02,(0,y,z-length/2-0.04),GLASS,G)
    m.cyl('Turret',0.1,0.14,(0,y+dia/2+0.05,z),color,M,'Y')
    m.cyl('TurretSide',0.1,0.12,(dia/2+0.05,y,z),color,M,'X')
    for dz in (-length*0.25,length*0.25):
        m.box('ScopeRing',(0.1,0.12,0.08),(0,y-dia/2-0.03,z+dz),BLUED,M)

def bipod(m,z,y):
    m.box('BipodMount',(0.16,0.08,0.14),(0,y,z),BLUED,M)
    for x in (-0.08,0.08):
        m.cyl('BipodLeg',0.05,0.7,(x,y-0.33,z+0.05),BLUED,M,rot=(90-10,0,(-12 if x<0 else 12)))

def muzzle_device(m,kind,z,y,dia):
    if kind=='brake':
        m.box('MuzzleBrake',(dia*2.2,dia*1.5,0.36),(0,y,z-0.18),STEEL,M)
        for dz in (-0.08,-0.2,-0.32):
            m.box('BrakePort',(dia*2.3,dia*0.6,0.04),(0,y,z+dz),(10,10,10),M)
        return z-0.36
    if kind=='flash':
        m.cyl('FlashHider',dia*1.5,0.22,(0,y,z-0.11),BLUED,M)
        return z-0.22
    if kind=='bird':
        m.cyl('FlashHider',dia*1.4,0.18,(0,y,z-0.09),BLUED,M)
        for x in (-1,1):
            m.box('Prong',(0.02,dia*1.2,0.18),(x*dia*0.7,y,z-0.09),BLUED,M)
        return z-0.18
    return z

def long_gun(o):
    m=Model()
    rl=o.get('recv_len',1.2); rh=o.get('recv_h',0.36); rw=o.get('recv_w',0.24); rc=o.get('recv_c',BLUED); rm=o.get('recv_m',M)
    by=o.get('bore_y',0.04)
    m.box('Receiver',(rw,rh,rl),(0,0,0),rc,rm)
    round_edges(m,rw,rh,rl,(0,0,0),rc,rm,True,False)
    pins(m,rw,-rh*0.25,(rl*0.12,rl*0.32))
    m.box('BoltCarrier',(0.02,rh*0.2,rl*0.18),(rw/2+0.01,by+0.02,-rl*0.08),STEEL,M)
    m.box('MagRelease',(0.03,0.07,0.07),(rw/2+0.015,-rh/2+0.08,o.get('mag_z',-rl*0.2)-0.2),STEEL,M)
    m.box('Selector',(0.03,0.06,0.1),(-rw/2-0.015,-rh*0.1,rl*0.22),STEEL,M)
    # ejection port + charging handle + bolt on the right side
    m.box('EjectionPort',(0.02,rh*0.35,rl*0.25),(rw/2+0.005,by+0.02,-rl*0.08),(12,12,12),M)
    if o.get('charging','side')=='side':
        m.box('ChargingHandle',(0.12,0.05,0.06),(rw/2+0.06,by+0.05,-rl*0.2),STEEL,M)
    elif o['charging']=='bolt':
        m.cyl('BoltHandle',0.05,0.28,(rw/2+0.12,by,rl*0.15),STEEL,M,'X')
        m.ball('BoltKnob',0.11,(rw/2+0.26,by-0.02,rl*0.15),STEEL)
    front=-rl/2
    # handguard
    hl=o.get('hg_len',1.0); hc=o.get('hg_c',POLY); hm=o.get('hg_m',P)
    if hl>0:
        if o.get('hg_round'):
            m.cyl('Handguard',o.get('hg_d',0.34),hl,(0,by-0.02,front-hl/2),hc,hm)
            for i in range(int(hl/0.12)):
                m.box('VentHole',(o.get('hg_d',0.34)+0.01,0.03,0.05),(0,by-0.02,front-0.08-i*0.12),(15,15,15),M)
        else:
            m.box('Handguard',(rw+0.04,o.get('hg_h',0.32),hl),(0,by-0.03,front-hl/2),hc,hm)
            if o.get('hg_rails',True):
                for x in (-1,1):
                    m.box('SideRail',(0.04,0.06,hl*0.8),(x*(rw/2+0.03),by-0.03,front-hl/2),BLUED,M)
                m.box('BottomRail',(0.1,0.04,hl*0.8),(0,by-0.03-o.get('hg_h',0.32)/2-0.02,front-hl/2),BLUED,M)
    # barrel
    bl=o.get('barrel',0.8); bd=o.get('barrel_d',0.1)
    bz0=front-max(hl,0)+0.05
    m.cyl('Barrel',bd,bl+0.05,(0,by,bz0-bl/2),o.get('barrel_c',BLUED),M)
    tip=bz0-bl
    if o.get('gas_block',True) and hl>0:
        m.box('GasBlock',(bd*1.8,bd*1.8,0.1),(0,by+0.02,bz0-0.06),BLUED,M)
    tip=muzzle_device(m,o.get('muzzle','flash'),tip,by,bd)
    m.muzzle=(0,by,tip)
    # front sight
    fs=o.get('front_sight')
    if fs=='triangle':
        m.box('FrontSightBase',(0.12,0.08,0.1),(0,by+0.08,bz0-0.12),BLUED,M)
        m.box('FrontSightPost',(0.04,0.3,0.05),(0,by+0.26,bz0-0.12),BLUED,M,(-8,0,0))
        m.box('FrontSightWing',(0.14,0.08,0.06),(0,by+0.36,bz0-0.12),BLUED,M)
    elif fs=='post':
        m.box('FrontSight',(0.05,0.12,0.05),(0,by+o.get('hg_h',0.32)/2+0.05,front-hl+0.08),BLUED,M)
    # top
    top=rh/2
    if o.get('carry_handle'):
        ch=o['carry_handle']
        m.box('CarryHandle',(0.1,0.06,rl*ch),(0,top+0.2,-rl*0.05),rc,rm)
        m.box('CarryLegF',(0.1,0.2,0.08),(0,top+0.1,-rl*0.05-rl*ch/2+0.06),rc,rm)
        m.box('CarryLegB',(0.1,0.2,0.1),(0,top+0.1,-rl*0.05+rl*ch/2-0.06),rc,rm)
        m.box('RearSight',(0.08,0.08,0.06),(0,top+0.27,-rl*0.05+rl*ch/2-0.06),BLUED,M)
    elif o.get('top_rail',True):
        rail(m,front-(hl*0.9 if o.get('rail_on_hg',True) else 0),rl/2-0.05,top+0.02)
    if o.get('scope'):
        sc=o['scope']
        scope(m,sc.get('z',-0.1),top+0.24,sc.get('len',1.0),sc.get('dia',0.17),sc.get('c',BLUED))
    # magazine
    mag=o.get('mag')
    mz=o.get('mag_z',-rl*0.2)
    if mag=='curved':
        import math
        segs=5; ml=o.get('mag_len',0.75); h=ml/segs
        y,z=-rh/2+0.02,mz
        for i in range(segs):
            a=6+i*6; r=math.radians(a)
            cy,cz=y-math.cos(r)*h/2, z-math.sin(r)*h/2
            m.box('Magazine',(0.18,h+0.04,0.32),(0,cy,cz),o.get('mag_c',POLY),P,(a,0,0))
            y,z=y-math.cos(r)*h, z-math.sin(r)*h
    elif mag=='straight':
        ml=o.get('mag_len',0.6)
        m.box('Magazine',(0.17,ml,0.3),(0,-rh/2-ml/2+0.03,mz),o.get('mag_c',POLY),o.get('mag_m',P),(o.get('mag_tilt',6),0,0))
        m.box('MagBase',(0.2,0.05,0.34),(0,-rh/2-ml+0.02,mz+ml*0.05),o.get('mag_c',POLY),o.get('mag_m',P),(o.get('mag_tilt',6),0,0))
        for k in (0.3,0.55,0.8):
            m.box('MagRib',(0.18,0.03,0.31),(0,-rh/2-ml*k+0.03,mz+ml*k*0.05),tuple(max(0,c-10) for c in o.get('mag_c',POLY)),o.get('mag_m',P),(o.get('mag_tilt',6),0,0))
    elif mag=='box':
        m.box('Magazine',(0.2,0.3,0.44),(0,-rh/2-0.13,mz),BLUED,M)
    elif mag=='tube':
        m.cyl('MagTube',0.12,o.get('tube_len',1.0),(0,by-0.17,front-o.get('tube_len',1.0)/2),BLUED,M)
    m.box('MagWell',(rw+0.02,0.12,0.36),(0,-rh/2-0.04,mz),rc,rm) if mag in ('curved','straight') else None
    # pump
    if o.get('pump'):
        m.cyl('Pump',0.2,0.55,(0,by-0.17,front-0.45),o.get('pump_c',POLY),o.get('pump_m',P))
        for i in range(5):
            m.cyl('PumpRib',0.22,0.03,(0,by-0.17,front-0.25-i*0.1),(12,12,12),P)
    # grip + trigger
    gz=o.get('grip_z',rl/2-0.25)
    if o.get('grip','pistol')=='pistol':
        pistol_grip(m,gz,-rh/2+0.04,o.get('grip_c',POLY),o.get('grip_m',P))
        m.grip=(0,-rh/2-0.25,gz+0.1)
    trigger(m,gz-0.22,-rh/2+0.06,o.get('guard_c',rc))
    # stock
    st=o.get('stock','fixed'); sl=o.get('stock_len',1.0); sc=o.get('stock_c',POLY); sm=o.get('stock_m',P)
    sz=rl/2
    if st=='fixed':
        m.cyl('BufferTube',0.16,sl*0.5,(0,by,sz+sl*0.25),BLUED,M)
        m.box('Stock',(0.2,0.42,sl*0.55),(0,-0.06,sz+sl*0.62),sc,sm,(-4,0,0))
        m.box('Cheek',(0.2,0.1,sl*0.4),(0,0.13,sz+sl*0.6),sc,sm)
        m.box('ButtPad',(0.22,0.46,0.06),(0,-0.06,sz+sl*0.9+0.03),RUBBER,P)
    elif st=='skeleton':
        m.cyl('BufferTube',0.14,sl*0.6,(0,by,sz+sl*0.3),BLUED,M)
        m.box('StockTop',(0.08,0.06,sl*0.7),(0,by+0.02,sz+sl*0.5),sc,sm)
        m.box('StockBottom',(0.08,0.06,sl*0.75),(0,-0.25,sz+sl*0.45),sc,sm,(-12,0,0))
        m.box('ButtPlate',(0.18,0.44,0.08),(0,-0.1,sz+sl*0.88),RUBBER,P)
    elif st=='wood':
        # rifle stock: wrist + body that drops down, comb, butt plate
        m.box('StockWrist',(0.2,0.26,sl*0.35),(0,-0.12,sz+sl*0.15),sc,sm,(-10,0,0))
        # shaped stock: flat comb on top, a lower 'toe' that angles down to the butt, rounded top edge
        m.box('StockUpper',(0.22,0.22,sl*0.65),(0,-0.08,sz+sl*0.62),sc,sm)
        m.box('StockLower',(0.2,0.26,sl*0.6),(0,-0.3,sz+sl*0.66),sc,sm,(-12,0,0))
        m.cyl('StockEdge',0.12,sl*0.65,(0,0.02,sz+sl*0.62),sc,sm)
        m.box('Comb',(0.2,0.08,sl*0.5),(0,0.04,sz+sl*0.6),sc,sm)
        m.box('ButtPad',(0.24,0.5,0.06),(0,-0.22,sz+sl*0.96),RUBBER,P,(-6,0,0))
        if o.get('grip')=='wood':
            m.grip=(0,-0.3,sz+sl*0.12)
    elif st=='folding':
        m.box('StockHinge',(0.16,0.14,0.1),(0,by,sz+0.05),BLUED,M)
        m.box('StockArm',(0.06,0.06,sl*0.8),(0.1,0.0,sz+sl*0.42),STEEL,M)
        m.box('StockArm',(0.06,0.06,sl*0.8),(-0.1,-0.22,sz+sl*0.42),STEEL,M,(-14,0,0))
        m.box('ButtPlate',(0.26,0.4,0.06),(0,-0.12,sz+sl*0.82),STEEL,M)
    elif st=='retract':
        for x in (-0.07,0.07):
            m.cyl('StockRod',0.05,sl*0.7,(x,by-0.04,sz+sl*0.35),STEEL,M)
        m.box('ButtPlate',(0.24,0.42,0.08),(0,-0.06,sz+sl*0.72),POLY,P)
    if o.get('bipod'):
        bipod(m,front-hl*0.85,by-0.2)
    m.box('SlingSwivel',(0.04,0.1,0.1),(0,by-0.2,front-max(hl,0.3)*0.7),STEEL,M)
    if not o.get('scope') and not o.get('carry_handle') and o.get('rear_sight',True):
        m.box('RearSight',(0.12,0.08,0.08),(0,rh/2+0.06,rl*0.3),BLUED,M)
        m.box('RearNotch',(0.03,0.05,0.09),(0,rh/2+0.1,rl*0.3),(10,10,10),M)
    for f in o.get('extra',[]): f(m)
    return m

def pistol(o):
    m=Model()
    sl=o.get('slide_len',1.1); sh=o.get('slide_h',0.24); sc=o.get('slide_c',BLUED)
    m.box('Slide',(0.22,sh,sl),(0,0.04,0),sc,M)
    round_edges(m,0.22,sh,sl,(0,0.04,0),sc,M,True,False)
    m.box('SlideStop',(0.03,0.04,0.18),(-0.12,-0.06,-0.05),BLUED,M)
    m.box('Takedown',(0.03,0.05,0.05),(-0.12,-0.1,-0.2),BLUED,M)
    m.box('DustCover',(0.2,0.06,0.3),(0,-0.2,-sl/2+0.18),o.get('frame_c',POLY),o.get('frame_m',P))
    m.box('Accessory',(0.16,0.03,0.25),(0,-0.235,-sl/2+0.18),BLUED,M)
    for i in range(6):
        m.box('Serration',(0.23,sh*0.8,0.025),(0,0.04,sl/2-0.05-i*0.05),tuple(max(0,c-12) for c in sc),M)
    m.box('EjectionPort',(0.02,0.08,0.26),(0.115,0.08,-0.05),(10,10,10),M)
    m.box('Frame',(0.2,0.14,sl*0.9),(0,-0.14,0.03),o.get('frame_c',POLY),o.get('frame_m',P))
    bd=o.get('barrel_d',0.09)
    m.cyl('BarrelTip',bd,0.05,(0,0.05,-sl/2-0.02),BLUED,M)
    m.box('FrontSight',(0.04,0.05,0.04),(0,0.04+sh/2+0.02,-sl/2+0.06),BLUED,M)
    m.box('RearSight',(0.14,0.05,0.05),(0,0.04+sh/2+0.02,sl/2-0.06),BLUED,M)
    g=o.get('grip_c',POLY); gm=o.get('grip_m',P)
    m.box('Grip',(0.2,0.62,0.3),(0,-0.47,sl/2-0.2),o.get('frame_c',POLY),o.get('frame_m',P),(-14,0,0))
    m.box('GripPanel',(0.23,0.48,0.24),(0,-0.47,sl/2-0.19),g,gm,(-14,0,0))
    m.box('MagBase',(0.19,0.05,0.28),(0,-0.79,sl/2-0.13),POLY,P,(-14,0,0))
    m.box('Hammer',(0.06,0.1,0.06),(0,0.03,sl/2+0.03),BLUED,M,(25,0,0)) if o.get('hammer') else None
    trigger(m,0.02,-0.14,o.get('frame_c',POLY))
    m.grip=(0,-0.42,sl/2-0.18); m.muzzle=(0,0.05,-sl/2-0.05)
    return m

def revolver():
    m=Model()
    m.box('Frame',(0.2,0.34,0.62),(0,0,0.1),STEEL,M)
    m.cyl('Cylinder',0.42,0.4,(0,0.0,0.0),STEEL,M)
    for i in range(6):
        import math
        a=i*math.pi/3
        m.box('Flute',(0.06,0.06,0.36),(math.cos(a)*0.2,math.sin(a)*0.2,0),(20,20,22),M)
    m.cyl('Barrel',0.13,1.0,(0,0.09,-0.66),STEEL,M)
    m.box('Rib',(0.07,0.06,1.0),(0,0.18,-0.66),STEEL,M)
    m.cyl('EjectorRod',0.07,0.6,(0,-0.04,-0.5),STEEL,M)
    m.box('FrontSight',(0.04,0.1,0.08),(0,0.25,-1.1),STEEL,M)
    m.box('Hammer',(0.07,0.14,0.08),(0,0.16,0.42),STEEL,M,(30,0,0))
    m.box('Grip',(0.2,0.62,0.3),(0,-0.42,0.5),WOOD,W,(-22,0,0))
    m.box('GripBase',(0.21,0.06,0.3),(0,-0.73,0.62),STEEL,M,(-22,0,0))
    trigger(m,0.25,-0.16,STEEL)
    m.grip=(0,-0.42,0.48); m.muzzle=(0,0.09,-1.18)
    return m

def double_barrel():
    m=long_gun(dict(recv_len=0.55,recv_h=0.3,recv_c=STEEL,hg_len=0.8,hg_c=WOOD,hg_m=W,hg_rails=False,barrel=0.01,
        top_rail=False,mag=None,muzzle='none',grip='wood',stock='wood',stock_c=WOOD,stock_m=W,stock_len=1.25,gas_block=False,grip_z=0.15))
    m.parts=[p for p in m.parts if p['n'] not in ('Barrel','ChargingHandle','EjectionPort')]
    for x in (-0.07,0.07):
        m.cyl('Barrel',0.14,2.0,(x,0.06,-0.28-1.0),BLUED,M)
    m.box('Rib',(0.06,0.04,2.0),(0,0.14,-1.28),BLUED,M)
    m.ball('Bead',0.05,(0,0.18,-2.25),BRASS)
    m.muzzle=(0,0.06,-2.3)
    return m

def crossbow():
    m=Model()
    m.box('Stock',(0.18,0.2,2.0),(0,0,0.2),DWOOD,W)
    m.box('Rail',(0.08,0.04,1.4),(0,0.12,-0.3),STEEL,M)
    m.box('Prod',(1.8,0.08,0.14),(0,0.08,-0.95),POLY,P)
    for x in (-1,1):
        m.box('Limb',(0.5,0.08,0.12),(x*0.95,0.08,-0.88),POLY,P,(0,x*-12,0))
        m.box('String',(0.9,0.015,0.015),(x*0.45,0.13,-0.6),(200,200,190),F,(0,x*-24,0))
    m.box('Stirrup',(0.3,0.04,0.25),(0,0.0,-1.15),STEEL,M)
    m.box('Bolt',(0.03,0.03,1.0),(0,0.17,-0.45),(140,110,60),W)
    m.box('Fletch',(0.1,0.06,0.12),(0,0.17,0.02),(160,40,30),F)
    m.box('ButtPad',(0.2,0.36,0.08),(0,-0.1,1.22),RUBBER,P)
    m.box('StockDrop',(0.18,0.3,0.7),(0,-0.14,0.85),DWOOD,W,(-8,0,0))
    pistol_grip(m,0.35,-0.08,POLY)
    scope(m,-0.15,0.32,0.7,0.14)
    m.grip=(0,-0.36,0.45); m.muzzle=(0,0.18,-1.0)
    return m

GUNS={
 'Pistol':  lambda: pistol(dict(slide_c=BLUED)),
 'M1911':   lambda: pistol(dict(slide_c=STEEL,frame_c=STEEL,frame_m=M,grip_c=WOOD,grip_m=W,hammer=True,slide_len=1.2)),
 'HandCannon': lambda: pistol(dict(slide_c=CHROME,frame_c=CHROME,frame_m=M,grip_c=POLY,slide_len=1.45,slide_h=0.32,barrel_d=0.14,hammer=True)),
 'Revolver': revolver,
 'SMG': lambda: long_gun(dict(recv_len=0.95,recv_h=0.3,rw=0.2,hg_len=0.55,hg_round=True,hg_d=0.3,barrel=0.15,muzzle='bird',
        front_sight='post',mag='curved',mag_len=0.6,mag_z=-0.25,stock='retract',stock_len=0.8,top_rail=False,charging='side',grip_z=0.2)),
 'AssaultRifle': lambda: long_gun(dict(recv_len=1.15,hg_len=0.95,hg_round=True,hg_d=0.32,barrel=0.65,muzzle='bird',front_sight='triangle',
        carry_handle=0.7,mag='straight',mag_len=0.62,mag_tilt=4,stock='fixed',stock_len=1.05,grip_z=0.3)),
 'BattleRifle': lambda: long_gun(dict(recv_len=1.2,recv_c=FDE,recv_m=P,hg_len=0.9,hg_c=FDE,barrel=0.6,muzzle='flash',mag='straight',mag_len=0.5,
        mag_c=BLUED,mag_m=M,stock='folding',stock_c=FDE,stock_len=1.0,grip_c=POLY,grip_z=0.3)),
 'Rifle': lambda: long_gun(dict(recv_len=1.2,recv_c=BLUED,hg_len=0.75,hg_c=WOOD,hg_m=W,hg_rails=False,hg_h=0.3,barrel=0.75,muzzle='brake',
        top_rail=False,rear_sight=False,mag='curved',mag_len=0.8,mag_z=-0.25,mag_c=(90,52,30),stock='wood',stock_c=WOOD,stock_m=W,stock_len=1.1,
        grip_c=DWOOD,grip_m=W,grip_z=0.3,charging='side',
        # AK-47: gas tube with wood cover over the barrel, ribbed dust cover, leaf rear sight, hooded front post
        extra=[lambda m: m.cyl('GasTube',0.12,0.8,(0,0.19,-1.0),BLUED,M),
               lambda m: m.box('UpperGuard',(0.16,0.1,0.55),(0,0.22,-0.85),WOOD,W),
               lambda m: [m.box('DustRib',(0.25,0.03,0.04),(0,0.19,-0.3+k*0.14),(20,20,22),M) for k in range(5)],
               lambda m: m.box('RearLeaf',(0.12,0.08,0.22),(0,0.24,-0.45),BLUED,M),
               lambda m: m.box('FrontPost',(0.12,0.3,0.08),(0,0.17,-2.1),BLUED,M),
               lambda m: m.box('FrontHood',(0.14,0.05,0.08),(0,0.33,-2.1),BLUED,M),
               lambda m: m.box('Bayonet',(0.08,0.06,0.3),(0,-0.08,-1.75),BLUED,M),
               lambda m: m.box('CleaningRod',(0.03,0.03,0.9),(0,-0.06,-1.55),STEEL,M)])),

 'HuntingRifle': lambda: long_gun(dict(recv_len=1.0,recv_h=0.28,recv_c=BLUED,hg_len=1.1,hg_c=WOOD,hg_m=W,hg_rails=False,hg_h=0.26,barrel=0.9,
        muzzle='none',top_rail=False,mag='box',mag_z=-0.1,charging='bolt',grip='wood',stock='wood',stock_c=WOOD,stock_m=W,stock_len=1.3,
        gas_block=False,scope=dict(z=-0.05,len=1.1),grip_z=0.25)),
 'AntiMateriel': lambda: long_gun(dict(recv_len=1.8,recv_h=0.46,recv_w=0.3,hg_len=1.0,hg_h=0.36,barrel=1.4,barrel_d=0.16,muzzle='brake',
        mag='box',mag_z=-0.25,stock='fixed',stock_len=1.0,bipod=True,scope=dict(z=-0.2,len=1.2,dia=0.2),grip_z=0.55)),
 'Rifle20mm': lambda: long_gun(dict(recv_len=2.2,recv_h=0.5,recv_w=0.32,recv_c=OLIVE,recv_m=P,hg_len=0.8,hg_c=OLIVE,barrel=2.2,barrel_d=0.2,
        muzzle='brake',mag='box',mag_z=-0.4,stock='skeleton',stock_c=OLIVE,stock_len=1.1,bipod=True,scope=dict(z=-0.3,len=1.4,dia=0.22),grip_z=0.7)),
 'Shotgun': lambda: long_gun(dict(recv_len=1.0,recv_h=0.34,hg_len=0.0,barrel=1.4,barrel_d=0.13,muzzle='none',top_rail=False,mag='tube',
        tube_len=1.1,pump=True,pump_c=WOOD,pump_m=W,stock='wood',stock_c=WOOD,stock_m=W,stock_len=1.2,grip='wood',gas_block=False,grip_z=0.2,
        extra=[lambda m: m.ball('Bead',0.05,(0,0.13,-1.85),BRASS)])),
 'CombatShotgun': lambda: long_gun(dict(recv_len=1.1,recv_h=0.36,hg_len=0.0,barrel=1.2,barrel_d=0.14,muzzle='none',mag='tube',tube_len=1.0,
        pump=True,stock='folding',stock_len=0.95,gas_block=False,grip_z=0.3,
        extra=[lambda m: m.box('HeatShield',(0.2,0.12,0.9),(0,0.12,-0.95),POLY,P)])),
 'BullpupRifle': lambda: long_gun(dict(recv_len=2.1,recv_h=0.42,recv_w=0.26,recv_c=OLIVE,recv_m=P,hg_len=0.0,barrel=0.6,muzzle='flash',
        top_rail=False,mag='straight',mag_len=0.5,mag_z=0.55,mag_c=(60,64,60),stock='none',grip_z=-0.35,
        scope=dict(z=-0.35,len=0.6,dia=0.16,c=OLIVE),
        extra=[lambda m: m.box('ForeGrip',(0.14,0.4,0.16),(0,-0.38,-0.8),OLIVE,P,(10,0,0)),
               lambda m: m.box('ButtPad',(0.28,0.44,0.06),(0,0,1.08),RUBBER,P),
               lambda m: m.box('TriggerShroud',(0.24,0.24,0.6),(0,-0.26,-0.55),OLIVE,P)])),
 'BullpupCarbine': lambda: long_gun(dict(recv_len=1.9,recv_h=0.4,recv_c=(44,46,44),recv_m=P,hg_len=0.3,barrel=0.45,muzzle='flash',
        top_rail=False,carry_handle=0.75,mag='straight',mag_len=0.45,mag_z=0.5,stock='none',grip_z=-0.25,
        extra=[lambda m: m.box('ButtPad',(0.26,0.42,0.06),(0,0,0.98),RUBBER,P),
               lambda m: [m.cyl('BipodLeg',0.04,0.5,(x,-0.05,-0.95),BLUED,M,rot=(0,0,0)) for x in (-0.1,0.1)]])),
 'Crossbow': crossbow,
 'DoubleBarrel': double_barrel,
}

def item_models():
    out={}
    def mk(f):
        m=Model(); f(m); return m
    out['Bandage']=mk(lambda m:(m.cyl('Roll',0.4,0.35,(0,0,0),(230,226,214),F,'X'),m.cyl('Core',0.12,0.36,(0,0,0),(200,200,200),P,'X')))
    out['FirstAidKit']=mk(lambda m:(m.box('Case',(0.9,0.6,0.3),(0,0,0),(196,40,40),P),m.box('CrossH',(0.4,0.1,0.02),(0,0,-0.16),(240,240,240),P),
        m.box('CrossV',(0.1,0.4,0.02),(0,0,-0.16),(240,240,240),P),m.box('Handle',(0.3,0.06,0.08),(0,0.33,0),(40,40,40),P)))
    # melee weapons: built upright (+Y = blade / head end), grip = where the hand holds the handle
    def melee(handle_len, handle_c, handle_m, head):
        m=Model()
        m.cyl('Handle',0.16,handle_len,(0,handle_len/2,0),handle_c,handle_m,'Y')
        m.cyl('Pommel',0.2,0.08,(0,0.04,0),BLUED,M,'Y')
        head(m)
        m.grip=(0,0.35,0); m.muzzle=(0,handle_len,0)
        return m
    def grip_rings(m,length,count,color=(20,20,20)):
        for i in range(count):
            m.cyl('GripRing',0.17,0.03,(0,0.1+i*length/count,0),color,P,'Y')
    out['Knife']=melee(0.55,POLY,P,lambda m:(m.box('Guard',(0.06,0.06,0.32),(0,0.57,0),BLUED,M),
        m.box('Blade',(0.04,0.75,0.18),(0,0.97,0.02),CHROME,M),m.box('Spine',(0.05,0.75,0.03),(0,0.97,0.11),STEEL,M),
        m.box('Tip',(0.04,0.18,0.12),(0,1.38,0.0),CHROME,M,(18,0,0)),
        m.box('Edge',(0.015,0.75,0.04),(0,0.97,-0.08),(225,226,230),M),grip_rings(m,0.5,5)))
    out['Machete']=melee(0.6,DWOOD,W,lambda m:(m.box('Guard',(0.06,0.06,0.28),(0,0.62,0),BLUED,M),
        m.box('Blade',(0.04,1.6,0.3),(0,1.45,0.04),CHROME,M),m.box('Spine',(0.05,1.6,0.03),(0,1.45,0.18),STEEL,M),
        m.box('Tip',(0.04,0.3,0.24),(0,2.33,0.0),CHROME,M,(30,0,0)),
        m.box('Edge',(0.015,1.6,0.05),(0,1.45,-0.12),(225,226,230),M),
        m.cyl('Rivet',0.05,0.18,(0,0.2,0),BRASS,M,'X'),m.cyl('Rivet',0.05,0.18,(0,0.45,0),BRASS,M,'X'),
        m.box('Lanyard',(0.03,0.12,0.03),(0,-0.04,0),(140,30,26),F)))
    out['Crowbar']=(lambda m:(m.parts.clear(),m.cyl('Bar',0.12,2.4,(0,1.2,0),(150,30,26),M,'Y'),
        m.cyl('Hook',0.12,0.5,(0,2.45,0.18),(150,30,26),M,rot=(30,0,0)),m.box('Claw',(0.1,0.04,0.2),(0,2.6,0.4),(150,30,26),M),
        m.box('Chisel',(0.12,0.25,0.06),(0,-0.05,-0.06),(150,30,26),M,(-20,0,0)),setattr(m,'grip',(0,0.35,0)),setattr(m,'muzzle',(0,2.4,0)),m)[-1])(Model())
    out['BaseballBat']=(lambda m:(m.cyl('Knob',0.24,0.08,(0,0.04,0),(140,100,60),W,'Y'),m.cyl('Handle',0.16,1.0,(0,0.55,0),(150,108,64),W,'Y'),
        m.cyl('Taper',0.22,0.6,(0,1.3,0),(150,108,64),W,'Y'),m.cyl('Barrel',0.3,1.1,(0,2.1,0),(156,114,68),W,'Y'),
        m.ball('End',0.3,(0,2.65,0),(156,114,68),W),m.cyl('Tape',0.18,0.5,(0,0.4,0),(20,20,20),F,'Y'),
        setattr(m,'grip',(0,0.35,0)),setattr(m,'muzzle',(0,2.7,0)),m)[-1])(Model())
    out['FireAxe']=melee(2.6,(170,40,30),P,lambda m:(m.box('AxeEye',(0.18,0.45,0.3),(0,2.55,0),(40,40,42),M),
        m.box('AxeCheek',(0.12,0.4,0.35),(0,2.55,0.3),(150,150,154),M),m.box('AxeBlade',(0.08,0.65,0.25),(0,2.55,0.55),(150,150,154),M),
        m.box('Edge',(0.03,0.75,0.06),(0,2.55,0.69),CHROME,M),m.box('Pick',(0.12,0.16,0.45),(0,2.6,-0.35),(150,150,154),M,(-15,0,0)),
        m.box('PickTip',(0.08,0.08,0.2),(0,2.53,-0.62),(150,150,154),M,(-30,0,0)),grip_rings(m,0.9,6,(30,30,30))))
    out['NVG']=mk(lambda m:(m.box('Mount',(0.5,0.25,0.25),(0,0.15,0.1),BLUED,M),
        [m.cyl('Tube',0.22,0.5,(x,0,-0.2),BLUED,M) for x in (-0.15,0.15)],
        [m.cyl('Lens',0.2,0.02,(x,0,-0.46),(40,90,60),G) for x in (-0.15,0.15)]))
    out['WeaponRepairKit']=mk(lambda m:(m.box('Case',(0.9,0.35,0.55),(0,0,0),(60,64,54),P),m.box('Lid',(0.92,0.08,0.57),(0,0.2,0),(50,54,46),P),
        m.box('Latch',(0.1,0.1,0.04),(-0.25,0.08,-0.29),STEEL,M),m.box('Latch',(0.1,0.1,0.04),(0.25,0.08,-0.29),STEEL,M),
        m.cyl('Brush',0.06,0.6,(0,0.28,0),(180,150,90),W,'X'),m.box('Oil',(0.12,0.3,0.12),(0.35,0.35,0.1),(170,140,40),P)))
    out['ArmorRepairKit']=mk(lambda m:(m.box('Pouch',(0.8,0.45,0.3),(0,0,0),(150,128,96),F),m.box('Plate',(0.5,0.6,0.06),(0,0.15,-0.18),(70,74,60),P),
        m.box('Velcro',(0.5,0.12,0.02),(0,-0.1,-0.16),(40,40,40),F),m.box('Tape',(0.3,0.3,0.12),(0.3,0.3,0.05),(160,160,160),F)))
    out['IFAK']=mk(lambda m:(m.box('Pouch',(0.7,0.5,0.3),(0,0,0),(64,70,50),F),m.box('Flap',(0.72,0.2,0.32),(0,0.17,-0.01),(56,62,44),F),
        m.box('CrossH',(0.24,0.07,0.02),(0,-0.05,-0.16),(170,40,36),P),m.box('CrossV',(0.07,0.24,0.02),(0,-0.05,-0.16),(170,40,36),P)))
    out['CannedBeans']=mk(lambda m:(m.cyl('Can',0.4,0.5,(0,0,0),(170,172,176),M,'Y'),m.cyl('Label',0.41,0.3,(0,0,0),(170,90,40),P,'Y')))
    out['Soda']=mk(lambda m:(m.cyl('Can',0.3,0.55,(0,0,0),(160,30,30),M,'Y'),m.cyl('Top',0.26,0.02,(0,0.28,0),(190,190,195),M,'Y')))
    out['WaterBottle']=mk(lambda m:(m.cyl('Bottle',0.3,0.75,(0,0,0),(150,190,215),G,'Y'),m.cyl('Label',0.31,0.2,(0,0,0),(40,90,160),P,'Y'),
        m.cyl('Cap',0.14,0.1,(0,0.43,0),(30,80,170),P,'Y')))
    out['Chips']=mk(lambda m:(m.box('Bag',(0.6,0.75,0.18),(0,0,0),(214,160,40),P),m.box('Crimp',(0.62,0.06,0.1),(0,0.39,0),(190,140,30),P)))
    out['MRE']=mk(lambda m:(m.box('Pouch',(0.55,0.8,0.12),(0,0,0),(150,128,96),P),m.box('Label',(0.4,0.2,0.01),(0,0.12,-0.07),(40,36,30),P)))
    out['JerryCan']=mk(lambda m:(m.box('Can',(0.4,0.9,0.7),(0,0,0),(120,30,26),M),m.box('Handle',(0.12,0.08,0.4),(0,0.49,0.1),(120,30,26),M),
        m.cyl('Spout',0.1,0.14,(0,0.5,-0.25),(40,40,40),M,'Y')))
    out['Radio']=mk(lambda m:(m.box('Body',(0.3,0.6,0.16),(0,0,0),(40,42,40),P),m.cyl('Antenna',0.05,0.5,(0.08,0.55,0),(20,20,20),P,'Y'),
        m.box('Speaker',(0.22,0.2,0.01),(0,-0.1,-0.085),(20,20,20),M),m.cyl('Knob',0.07,0.06,(-0.07,0.33,0),(20,20,20),P,'Y')))
    out['Daypack']=mk(lambda m:(m.box('Pack',(0.7,0.85,0.35),(0,0,0),(60,66,52),F),m.box('Pocket',(0.5,0.35,0.12),(0,-0.18,-0.22),(50,56,44),F)))
    out['HikingPack']=mk(lambda m:(m.box('Pack',(0.75,1.2,0.42),(0,0,0),(46,70,96),F),m.box('Pocket',(0.55,0.4,0.14),(0,-0.25,-0.27),(36,56,80),F),
        m.cyl('Bedroll',0.3,0.8,(0,-0.68,0),(120,70,40),F,'X')))
    out['PlateCarrier']=mk(lambda m:(m.box('Plate',(0.8,0.9,0.18),(0,0,0),OLIVE,F),[m.box('Pouch',(0.2,0.3,0.12),(x,-0.2,-0.14),(60,64,48),F) for x in (-0.25,0,0.25)]))
    out['PoliceVest']=mk(lambda m:(m.box('Plate',(0.8,0.9,0.16),(0,0,0),(26,28,34),F),m.box('Patch',(0.4,0.12,0.01),(0,0.2,-0.09),(220,220,220),P)))
    out['ChestRig']=mk(lambda m:(m.box('Rig',(0.8,0.45,0.15),(0,0,0),OLIVE,F),[m.box('Pouch',(0.18,0.3,0.12),(x,0,-0.12),(60,64,48),F) for x in (-0.27,-0.09,0.09,0.27)]))
    for hid,col in (('CombatHelmet',OLIVE),('RiotHelmet',(26,28,30))):
        out[hid]=mk(lambda m,col=col:(m.ball('Shell',0.8,(0,0,0),col,P),m.box('Rim',(0.84,0.08,0.84),(0,-0.18,0),col,P),
            m.box('Cut',(0.9,0.4,0.9),(0,-0.42,0),(0,0,0),P)))
        out[hid].parts=[p for p in out[hid].parts if p['n']!='Cut']
    out['Suppressor']=mk(lambda m:(m.cyl('Can',0.18,0.9,(0,0,0),(30,30,32),M,'X'),[m.cyl('Ring',0.19,0.03,(x,0,0),(50,50,54),M,'X') for x in (-0.3,0,0.3)]))
    out['Scope4x']=mk(lambda m: scope(m,0,0,1.0,0.17))
    out['RedDot']=mk(lambda m:(m.box('Body',(0.2,0.22,0.3),(0,0,0),BLUED,M),m.cyl('Lens',0.16,0.02,(0,0.03,-0.16),(160,40,40),G)))
    out['Foregrip']=mk(lambda m:(m.cyl('Grip',0.16,0.6,(0,0,0),POLY,P,'Y'),m.box('Clamp',(0.2,0.08,0.3),(0,0.32,0),BLUED,M)))
    out['ExtendedMag']=mk(lambda m: m.box('Mag',(0.18,0.9,0.32),(0,0,0),POLY,P,(8,0,0)))
    out['Bottle']=mk(lambda m:(m.cyl('Bottle',0.28,0.7,(0,0,0),(60,110,60),G,'Y'),m.cyl('Neck',0.12,0.25,(0,0.45,0),(60,110,60),G,'Y')))
    out['Rock']=mk(lambda m: m.ball('Rock',0.45,(0,0,0),(110,106,98),'Slate'))
    return out

def ammo_model(color):
    m=Model()
    m.box('Box',(0.6,0.35,0.4),(0,0,0),color,P)
    m.box('Lid',(0.62,0.05,0.42),(0,0.2,0),tuple(max(0,c-20) for c in color),P)
    for x in (-0.15,0,0.15):
        m.cyl('Round',0.08,0.2,(x,0.3,0.08),BRASS,M,'Y')
    return m

def lua(v):
    if isinstance(v,(int,float)): return ('%.3f'%v).rstrip('0').rstrip('.') if isinstance(v,float) else str(v)
def vec(t): return '{ '+', '.join(lua(float(x)) for x in t)+' }'

def emit(models):
    lines=[]
    for k in sorted(models):
        m=models[k]
        lines.append(f'\t{k} = {{')
        lines.append(f'\t\tgrip = {vec(m.grip)},')
        lines.append(f'\t\tmuzzle = {vec(m.muzzle)},')
        lines.append('\t\tparts = {')
        for p in m.parts:
            lines.append(f'\t\t\t{{ "{p["n"]}", "{p["s"]}", {vec(p["size"])}, {vec(p["pos"])}, {vec(p["rot"])}, {vec(p["c"])}, "{p["m"]}" }},')
        lines.append('\t\t},')
        lines.append('\t},')
    return '\n'.join(lines)

if __name__=='__main__':
    models={k:f() for k,f in GUNS.items()}
    models.update(item_models())
    for a,c in (('Ammo9mm',(120,40,30)),('Ammo45',(60,60,110)),('Ammo556',(70,90,60)),('Ammo762',(110,80,40)),('Ammo12ga',(170,40,40)),
                ('Ammo50AE',(90,90,90)),('Ammo357',(100,60,100)),('Ammo50BMG',(60,70,50)),('Ammo20mm',(50,60,40)),('Bolts',(110,80,50))):
        models[a]=ammo_model(c)
    head='''--[[
	ItemModels  (GENERATED by tools/gen_item_models.py: change the generator, not this file)
	Part-built 3D models for every gun and the common items. Used for:
	  - the guns in your hands (Weapons/PlaceholderModels, until real meshes are imported)
	  - the 3D pictures on inventory tiles (client)
	Each part: { name, shape (B = block, C = cylinder along Z, S = ball), size, position, rotation
	(degrees x, y, z), colour, material }.  -Z = forward (barrel), +Y = up.
]]

export type Model = { grip: { number }, muzzle: { number }, parts: { { any } } }

local MODELS: { [string]: Model } = {
'''
    out=head+emit(models)+'\n}\n\nreturn MODELS\n'
    open(sys.argv[1],'w').write(out)
    json.dump({k:{'parts':m.parts,'grip':m.grip,'muzzle':m.muzzle} for k,m in models.items()},open(sys.argv[2],'w'))
    print(len(models),'models')
