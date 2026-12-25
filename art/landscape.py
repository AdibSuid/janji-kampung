from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from atelier import *
from random import uniform as u, choice
Y=V((0,1,0))

def arc(a,t,reach,bend,rise):
    return a*(reach*t)+Y*(rise*t-bend*t*t)

def palm(oil=False,banana=False):
    start(947 if oil else 469)
    h=2.1 if banana else 3.35 if oil else 7.6
    r=.36 if oil else .17
    def stem(t): return V((t*t*(.18 if oil or banana else 1.34),t*h,sin(pi*t)*.26))
    brown='755542' if oil else '849538' if banana else '97785e'
    for j in range(14):
        t=j/14
        p,q=stem(t),stem(t+1/14)
        rad=r*(1-t*.28+.8*max(0,1-j*.5))
        loft([(p.y,rad,rad,p.x,p.z),(q.y-.045,rad*.93,rad*.93,q.x,q.z),(q.y,rad*1.04,rad*1.04,q.x,q.z)],
            [rgb(brown,u(.84,1.18)),rgb(brown,.65)],7,False)
        if oil:
            for k in range(5):
                d=V((cos(k*tau/5+j*.6),0,sin(k*tau/5+j*.6)))
                s=Y.cross(d)*.19
                patch([p+d*rad,q+s+d*rad,q+d*(rad+.14)+Y*.1,q-s+d*rad],rgb(brown,u(.82,1.27)))
    tip=stem(1)
    count=10 if banana else 16 if oil else 12
    for j in range(count):
        a=j*2.399
        d=V((cos(a),0,sin(a))); s=d.cross(Y)
        f=j/count
        reach=(2.4 if banana else 4.2)*(1-.52*f*f)*u(.9,1.15)
        bend=u(2.6,3.3) if not banana else 2.0
        rise=bend*(.4+1.55*f)
        col=rgb(choice(['739630','5e882d','447f3a','98b837'] if banana else ['477832','729233','386530','90a337']),.72+.4*f)
        def axis(t): return tip+arc(d,t,reach,bend,rise)
        for k in range(7):
            t=k/7;p=axis(t);q=axis(t+1/7)
            w=sin(pi*(.05+t*.91))**.55*(.44 if banana else .54)
            for sign in [-1,1]:
                edge=s*sign*w+d*(.14 if banana else .48)-Y*(w*.48)
                b=q+edge*(.2 if k==6 else 1)
                patch([p,q,b,p+edge*.93],rgb(col,u(.82,1.15)))
                if not banana:
                    patch([p+edge*.5,p+edge*.88,p+edge*1.32-Y*u(.14,.36)],col)
        patch([axis(0)-s*.045,axis(0)+s*.045,axis(.56)+Y*.02],'9eaa4a')
    if not banana:
        for j in range(5):
            pod(tip+V((cos(j*1.26)*.23,-.24,sin(j*1.26)*.24)),(.18,.24,.18),'93652a',5,3)
    name='pisang' if banana else 'sawit' if oil else 'kelapa'
    mesh(name);export(name)

def canopy(rubber):
    start(936 if rubber else 748)
    h=5.8 if rubber else 3.8
    bark='938573' if rubber else '6e5138'
    sweep([(0,0,0),(.04,h*.34,0),(-.12,h*.72,.15),(.13,h,.16)],[.34,.22,.165,.09],bark,7)
    for j in range(6):
        a=j*2.4
        d=V((cos(a),0,sin(a)))
        p=d*(1.9 if rubber else 2.38)*u(.55,1.15)+Y*(h+u(-.4,1.3))
        if j==5:p=Y*(h+1.9)
        sweep([Y*(h*.56),p*.72-Y*.1,p],[.13,.085,.05],bark,5)
        for k in range(2):
            centre=p+V((u(-.72,.72),k*.68,u(-.72,.72)))
            r=u(1.1,1.85)
            col=choice(['427442','528841','729736','4d8034'] if rubber else ['407249','458245','5a8934','759139'])
            for m in range(6):
                ang=m*tau/6
                v1=V((cos(ang),0,sin(ang)));v2=V((cos(ang+tau/6),0,sin(ang+tau/6)))
                low=centre-Y*r*.52
                mid=centre+v1*r
                right=centre+v2*r
                top=centre+Y*r*.77
                peak=centre+v1*r*.75+Y*r*.55
                peak2=centre+v2*r*.75+Y*r*.55
                patch([low,mid,right],rgb(col,.67))
                patch([mid,peak,peak2,right],rgb(col,u(.84,1.12)))
                patch([peak,top,peak2],rgb(col,1.25))
                for b in [-.2,.2]:
                    patch([mid,peak,mid+v1*u(.14,.48)+v2*b-Y*u(.03,.35)],rgb(col,u(.92,1.35)))
    name='getah' if rubber else 'mangga'
    mesh(name);export(name)

def rumah(i):
    start(110+i)
    timber='62392b'; cream='ffe2a2'
    wall,trim,roof=[('b86138','264e4b','9b3e2c'),('5d9180','68352b','925346'),('a47947','24494e','4a7077')][i]
    floor=1.02 if i!=1 else .68
    y=floor
    for x in [-4,-2,0,2,4]:
        for z in [-3,0,3,4.95]:
            plank((x,.16,z),(.29,.32,.29),'ada08f')
            plank((x,(y+3.05)*.5,z),(.155,y+3.05,.155),timber)
    for z in [-2.9,0,2.9,4.92]:
        plank((0,y-.16,z),(8.45,.22,.19),timber)
    plank((0,y,1),(8.36,.12,8.26),'96583c')
    for j in range(40):
        x=-3.9+.2*j
        for z in [3,-3]:
            plank((x,y+1.47,z),(.196,2.88,.14),rgb(wall,u(.9,1.07)))
    for j in range(30):
        for x in [-4,4]:
            plank((x,y+1.48,j*.2-2.9),(.14,2.88,.196),rgb(wall,u(.91,1.08)))
    def shutters(x,z):
        plank((x,y+1.47,z),(1.4,1.92,.1),cream)
        plank((x,y+1.47,z+.06),(1.26,1.78,.08),'302723')
        for j in [-1,1]:
            for k in range(10):
                plank((x+.35*j,y+.71+k*.163,z+.13),(.6,.126,.11),rgb(trim,u(.9,1.24)))
        plank((x,y+.47,z+.09),(1.64,.12,.32),cream)
        for j in [-1,0,1]:
            plank((x+j*.65,y+1.5,z+.195),(.066,1.9,.07),trim)
    for x in [-2.66,2.66]:shutters(x,3.11)
    for x in [-4.08,4.08]:
        for z in [-1.55,1.32]:
            plank((x,y+1.56,z),(.12,1.94,1.55),cream)
            for j in range(10):
                plank((x*1.016,y+.8+j*.17,z),(.08,.14,1.4),trim)
    plank((0,y+1.21,3.09),(1.75,2.4,.1),cream)
    plank((0,y+1.16,3.18),(1.55,2.25,.11),'302623')
    for j in range(7):
        plank((-.61+j*.207,y+1.16,3.255),(.19,2.2,.05),trim)
    for sign in [-1,1]:
        plank((sign*2.55,y+.89,4.95),(3.02,.14,.18),cream)
        for j in range(15):
            x=sign*(1.14+j*.2)
            loft([(y,.066,.048,x,4.96),(y+.44,.035,.035,x,4.96),(y+.63,.078,.05,x,4.96),(y+.9,.048,.05,x,4.96)],trim,5,False)
        sweep([(sign*.97,y+.89,4.95),(sign*.97,.77,6.65)],.068,cream)
        plank((sign*.97,.38,6.65),(.12,.76,.12),timber)
    for j in range(6):
        plank((0,y*(1-j/6),5.22+j*.275),(2,.135,.295),rgb('9a6641',u(.9,1.12)))
    for j in [-1,1]:
        sweep([(j*.8,y-.1,5),(j*.8,0,6.63)],.094,timber,4)
    # Long zinc roof with scalloped verge, layered verandah and fretwork.
    for direction in [-1,1]:
        ridge=y+5.36
        end=y+2.64
        for x in [-4.15,4.15]:
            patch([(x,end,-3.71),(x,ridge,0),(x,end,3.71)],timber)
            for k in range(10):
                plank((x*1.008,end+.13+.22*k,0),(.09,.17,6.5-.52*k),wall)
        for j in range(48):
            x=-4.8+j*.2
            z=direction*4.12
            patch([(x,ridge,0),(x+.202,ridge,0),(x+.202,end,z),(x,end,z)],rgb(roof,u(.87,1.12)))
            patch([(x,ridge,0),(x,end,z),(x-.027,end+.053,z),(x-.027,ridge+.053,0)],rgb(roof,.79))
        for x in [-4.8,4.8]:
            sweep([(x,ridge+.08,0),(x,end+.08,z)],.113,cream,4)
        plank((0,end,z),(9.73,.19,.09),trim)
    sweep([(-4.96,ridge+.09,0),(4.96,ridge+.09,0)],.13,roof,6)
    for j in range(45):
        x=-4.5+j*.2
        patch([(x,y+3.18,2.6),(x+.201,y+3.18,2.6),(x+.201,y+2.23,5.55),(x,y+2.23,5.55)],rgb(trim,u(.86,1.29)))
        patch([(x,y+2.25,5.56),(x+.2,y+2.25,5.56),(x+.17,y+2.1,5.56),(x+.1,y+2,5.56),(x+.03,y+2.1,5.56)],cream)
    plank((0,y+2.26,5.56),(9.06,.11,.1),trim)
    for x in [-4,-2,2,4]:
        for sign in [-1,1]:
            if abs(x+sign*.59)<4.4:
                sweep([(x,y+1.61,4.94),(x+.58*sign,y+2.31,4.94)],.056,cream,4)
    name='rumah'+str(i)
    mesh(name);export(name)

for i in range(3):rumah(i)
palm();palm(True);palm(False,True)
canopy(True);canopy(False)
