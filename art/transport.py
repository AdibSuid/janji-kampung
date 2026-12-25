"""Wheel, step-through motorcycle, utility cycle and rice combine."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from atelier import *
metal='b8c4bf';rubber='252429';steel='4d585f';ox='ae3329';ivory='f5dec0';sea='258d85'
def rim(x,y,z,r,t,c,n=22,m=6):
    loops=[]
    for j in range(n):
        b=j*tau/n
        loops.append([v((x+t*sin(i*tau/m),y+(r+t*cos(i*tau/m))*cos(b),z+(r+t*cos(i*tau/m))*sin(b))) for i in range(m)])
        bridge(loops[-2],loops[-1],c,True) if j else None
    bridge(loops[-1],loops[0],c,True)
def make(name):
    mesh(name)
    export(name)
def frame(left,right,r,col):
    sweep([left,right],r,col,8,True)
def wheel(motor):
    start(94)
    r=.27 if motor else .34
    t=.049 if motor else .025
    rim(0,0,0,r-t,t,rubber,32,8)
    rim(0,0,0,r-2*t,.014,metal,30)
    for j in range(14 if not motor else 6):
        b=j*tau/(14 if not motor else 6)
        frame((.024*(j%2*2-1),0,0),(0,(r-2*t)*cos(b),(r-2*t)*sin(b)),.021 if motor else .005,metal)
    frame((-.079,0,0),(.079,0,0),.064 if motor else .033,steel)
    if motor:rim(.05,0,0,.092,.021,'a5a7a3')
    make('roda_moto' if motor else 'roda_besi')
def basket(pos):
    x,y,z=pos
    for k in range(4):
        p=k*.055
        r=.146+k*.013
        sweep([(x+i*r,y+p,z+j*r) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1),(-1,-1)]],.008,'b88851',5)
    for k in range(4):
        for side in [-1,1]:
            frame((x+side*.146,y,z-.14+k*.093),(x+side*.185,y+.173,z-.175+k*.117),.009,'7c4b31')

for motor in [True,False]:
    wheel(motor)
    start(934)
    c=ox if motor else sea
    h=.27 if motor else .34
    for s in [-1,1]:
        sweep([(s*.095,h,-.56),(s*.095,.65,-.475),(s*.05,.98,-.385)],[.031,.032,.026],metal)
        sweep([(s*.1,h,.56),(s*.12,.345,.13),(0,.55,.074)],.025,c)
        frame((s*.096,h,.56),(s*.088,.83,.24),.029,metal)
        frame((s*.092,h,.56),(s*.145,.764,.793),.012,steel)
        frame((s*.145,.765,.441),(s*.145,.765,.99),.018,metal)
    for k in range(6):frame((-.145,.765,.44+.107*k),(.145,.765,.44+.107*k),.012,metal)
    for z in [-.56,.56]:
        sweep([(0,h+(h+.04)*cos(t*.23),z+(h+.04)*sin(t*.23)) for t in range(-5,6)],.042 if motor else .02,c)
    sweep([(-.331,1.09,-.284),(-.131,1.083,-.365),(0,.99,-.396),(.131,1.083,-.365),(.331,1.09,-.284)],.021,metal)
    for s in [-1,1]:
        frame((s*.203,1.087,-.322),(s*.345,1.09,-.28),.028,rubber)
    if motor:
        loft([(.273,.105,.291,0,.156),(.4,.138,.342,0,.151),(.577,.158,.357,0,.167),(.735,.171,.367,0,.203),(.817,.14,.33,0,.234)], [steel,ox,'d4422f',ox],14)
        loft([(.78,.156,.375,0,.216),(.824,.171,.419,0,.201),(.902,.15,.404,0,.217),(.93,.13,.32,0,.217)],[ivory,rubber,'38353a'],16)
        loft([(.326,.137,.146,0,-.088),(.494,.176,.211,0,-.134),(.696,.166,.123,0,-.33),(.973,.1,.103,0,-.414)],[ox,ivory,ox],10)
        for s in [-1,1]:
            patch([(s*.173,.67,-.04),(s*.167,.72,.47),(s*.173,.66,.31),(s*.17,.63,.05)],'fcb433')
            pod((.137*s,.39,-.004),(.063,.137,.151),steel)
            for k in range(5):frame((.18*s,.39+.022*k,-.107),(.18*s,.39+.022*k,.051),.011,metal)
            sweep([(.2*s,1.075,-.36),(.263*s,1.28,-.39),(.34*s,1.35,-.392)],.013,steel)
            pod((.347*s,1.35,-.392),(.077,.048,.029),steel)
            pod((.348*s,1.35,-.377),(.062,.039,.017),metal)
            pod((.134*s,.985,-.473),(.046,.052,.059),'f1901c')
        pod((0,1.008,-.424),(.169,.131,.155),ox,12)
        pod((0,1.017,-.533),(.124,.092,.065),'fff1cb',12)
        pod((0,.759,.62),(.125,.052,.066),'ee4c35')
        sweep([(.158,.397,-.041),(.175,.211,.19),(.175,.303,.774)],[.022,.057,.063],metal,10,True)
        frame((-.23,.31,.017),(.23,.31,.017),.028,rubber)
        make('kapcai')
    else:
        sweep([(0,.366,.08),(0,.53,.132),(0,.975,.23),(0,1.002,.239)],.032,sea)
        frame((0,.367,.08),(0,.86,-.42),.032,sea)
        frame((0,.856,.21),(0,.923,-.401),.027,sea)
        frame((0,.81,-.42),(0,1.071,-.383),.036,steel)
        for s in [-1,1]:
            frame((s*.105,.34,.56),(0,.879,.211),.014,sea)
        pod((0,.994,.212),(.133,.055,.171),'754531',12)
        rim(.079,.37,.08,.113,.013,steel)
        rim(.079,.34,.56,.052,.011,steel)
        for k in [-1,1]:frame((.079,.37+k*.11,.08),(.079,.34+k*.051,.56),.008,steel)
        frame((-.135,.368,.08),(.135,.368,.08),.021,metal)
        basket((0,.746,-.68))
        make('basikal')
start(232)
# Combine with tracked chassis, threshing reel and discharge auger.
for s in [-1,1]:
    for z in [-.76,-.22,.32,.86]:
        rim(s*.892,.409,z,.274,.126,rubber,14)
        frame((s*.77,.409,z),(s*1.02,.409,z),.202,steel)
    for j in range(14):
        for y in [.077,.74]:plank((s*.89,y,-.84+.14*j),(.38,.096,.13),rubber)
loft([(.61,.95,1.24,0,.13),(1.1,1.32,1.57,0,.11),(1.75,1.32,1.54,0,.16),(2.12,1.04,1.18,0,.36)],[steel,ox,ivory],8,False)
loft([(1.95,.86,.68,0,.71),(2.54,1.05,.804,0,.74),(2.65,1.066,.832,0,.74)],[ivory,ox],8,False)
for s in [-1,1]:
    patch([(s*1.86,.19,-2.94),(s*1.86,.91,-1.52),(s*1.86,.88,-.79),(s*1.86,.193,-1.24)],ox)
    frame((s*1.74,.64,-1.25),(s*1.74,.77,-2.16),.065,steel)
    rim(s*1.74,.76,-2.16,.54,.037,rubber,12)
for j in range(6):
    y=.76+.54*sin(j*pi/3);z=-2.16+.54*cos(j*pi/3)
    frame((-1.77,y,z),(1.77,y,z),.028,steel)
    for s in [-1,1]:frame((s*1.74,.76,-2.16),(s*1.74,y,z),.022,rubber)
for j in range(22):
    x=-1.81+j*.164
    patch([(x,.27,-1.48),(x+.164,.27,-1.48),(x+.07,.21,-2.72)],metal)
sweep([(.87,1.7,.73),(1.33,2.97,.73),(3.67,3.24,.33),(3.78,2.94,.34)],.144,ivory,9)
plank((-.51,1.93,-.72),(1.09,1.41,1.16),'375660')
for x in [-1.09,.04]:
    for z in [-1.32,-.115]:frame((x,1.25,z),(x,2.89,z),.053,ivory)
plank((-.51,2.82,-.72),(1.44,.15,1.51),ox)
make('jentuai')
start(766)
loft([(0,.15,.136,0,0),(.073,.222,.204,0,0),(.33,.246,.211,0,0),(.46,.208,.185,.02,0),(.536,.079,.066,.04,0),(.602,.115,.102,.055,0)],['ad8148','d7ae68','e1bf84','d7ae68','ad8148'],11)
loft([(.506,.125,.099,.04,0),(.539,.087,.076,.04,0)],'795238')
loft([(.118,.229,.21,0,0),(.147,.233,.213,0,0)],'9a583a')
make('guni')
