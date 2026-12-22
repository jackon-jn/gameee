"""The 23 weapons of the Samjogo tree, drawn with the solid parts of solid.py. x across, z along the blade, y depth."""
import math
import random

from solid import *

def orn(k,x,z,a,L,m,y=0,s=1):
    """one ornament growing from (x,z) at angle a (deg from up, to the right); s mirrors it"""
    a=math.radians(a);ux,uz=math.sin(a),math.cos(a);nx,nz=uz,-ux
    P=lambda pts:[(s*(x+ux*L*p+nx*L*q),z+uz*L*p+nz*L*q) for p,q in pts]
    def cv(b,c,w,N=12,f=None):
        pts=bez((0,0),b,c,N);sweep(P(pts),[L*w*(f(i/N) if f else math.sin(math.pi*min(1,i/N*.72+.28))**.8*(i<N)) for i in range(N+1)],m,.35,y)
    if k=="bar":sweep(P([(0,0),(.62,0),(.66,0),(.9,0)]),[L*.13,L*.11,L*.19,L*.15],m,.6,y)
    elif k=="feather":cv((.62,.34),(1,-.32),.13);sweep(P(bez((.05,.1),(.55,.5),(.78,.05),10)),[L*.085*math.sin(math.pi*min(1,i/10*.7+.3)) for i in range(11)],m,.35,y+.05)
    elif k=="ray":sweep(P([(0,0),(.18,0),(1,0)]),[L*.05,L*.13,0],m,.4,y)
    elif k=="crystal":
        for q,l in((0,1),(.22,.62),(-.2,.5)):sweep(P([(0,q*.4),(.2*l,q*.8),(.72*l,q*1.5),(l,q*1.8)]),[L*.06,L*.12*l,L*.1*l,0],m,.7,y+abs(q)*.2)
    elif k=="flame":
        sweep(P([(t,.17*math.sin(t*6.6)) for t in[i/14 for i in range(15)]]),[L*.15*(1-i/14)**.7*(.6+.4*min(1,i/4)) for i in range(15)],m,.35,y)
        sweep(P([(t*.6,.22+.12*math.sin(t*6)) for t in[i/9 for i in range(10)]]),[L*.09*(1-i/9)**.7 for i in range(10)],m,.35,y+.04)
    elif k=="leaf":
        cv((.5,.2),(1,-.05),.2,f=lambda t:math.sin(math.pi*t**.8)**.9 if 0<t<1 else .1);
        for p,q in((.3,.3),(.35,-.3)):sweep(P([(p*.4,0),(p+.12,q*.7),(p+.33,q)]),[L*.03,L*.09,0],m,.4,y+.04)
    elif k=="petal":cv((.55,.42),(.95,.05),.2,f=lambda t:math.sin(math.pi*min(1,t*.86+.1))**.7);cv((.3,.5),(.62,.5),.11,f=lambda t:math.sin(math.pi*min(1,t*.86+.1))**.7)
    elif k=="wave":
        N=22;pts=[((.12+.5*t)+.34*t*math.cos(-1.2+5.2*t)*(1.25-t),.36*math.sin(5.2*t)*(1.2-t)) for t in[i/N for i in range(N+1)]]
        sweep(P(pts),[L*(.12*(1-i/N)+.025) for i in range(N+1)],m,.5,y)
    elif k=="bolt":sweep(P([(0,0),(.33,.16),(.3,-.06),(.66,.1),(.62,-.1),(1,.02)]),[L*.09,L*.1,L*.08,L*.08,L*.06,0],m,.5,y)
    elif k=="crescent":
        N=20;A=[-2.4+4*i/N for i in range(N+1)];sweep(P([(.5+.42*math.cos(t),.42*math.sin(t)) for t in A]),[L*.13*math.sin(math.pi*i/N)**.8 for i in range(N+1)],m,.4,y)
    elif k=="claw":
        cv((.7,.3),(1,-.3),.12)
        for p in(.3,.55):sweep(P([(p,.12),(p+.12,.3),(p+.05,.46)]),[L*.06,L*.045,0],m,.5,y+.03)
    elif k=="ink":
        cv((.6,.4),(1,-.2),.12);cv((.35,-.35),(.7,-.4),.07)
def pair(k,x,z,a,L,m,y=0):
    for s in(1,-1):orn(k,x,z,a,L,m,y,s)
BRZ=(.82,.47,.18);GOLD=(1,.66,.16);OBS=(.13,.1,.22);LAP=(.06,.17,.68);BONE=(.95,.9,.78);WOOD=(.42,.24,.12);STEEL=(.78,.83,.93);RED=(.82,.1,.08);TUR=(.05,.62,.55)
def line(P,w,m,y=-.4):sweep(P,[w]*len(P),m,.6,y,False)
def path(P,W,m,t=.32,y=0):sweep(P,W,m,t,y)
def hold(c,z0=-1.7,z1=-.2,r=.12,m=None,wrap=None):
    rod(z0,z1,r,m or c.H);n=int((z1-z0)/.26)
    for i in range(1,n):z=z0+(z1-z0)*i/n;rod(z-.03,z+.03,r*1.2,wrap or c.G)
def pole(c,a,b,r=.09,m=None):
    rod(a,b,r,m or c.H)
    for f in(.02,.35,.65,.97):z=a+(b-a)*f;rod(z-.06,z+.06,r*1.6,c.G)
def curve(L,w,bend,tip=.3,z0=0,N=24,f=None):
    P=[];W=[]
    for i in range(N+1):t=i/N;P.append((bend*t*t,z0+L*t));W.append(w*(f(t) if f else 1)*min(1,(1-t)/tip)**.8)
    return P,W
# ---- signature parts: each lower weapon owns one, and the weapon made from it wears it again
def vein(c,P,w=.05,y=-.17,a=2,b=-3,m=None):
    random.seed(3);line([(p[0]+random.uniform(-w,w),p[1]) for p in P[a:b]],w*.8,m or Gl((1,.42,.06)),y)
def ffeather(x,z,a,L,s=1,y=0):
    orn("petal",x,z,a,L,T(*RED),y,s);orn("feather",x,z,a,L*.8,T(1,.55,.1),y-.12,s)
    r=math.radians(a);px,pz=s*(x+math.sin(r)*L*.86),z+math.cos(r)*L*.86;disc(px,pz,L*.1,T(*GOLD),y-.2,.06);disc(px,pz,L*.05,Gl((1,.85,.3)),y-.27,.05,False)
def web(x,z,r,a0=0,a1=360,n=8,k=3,m=None,y=-.35,w=.018):
    m=m or Gl((1,.75,.2));A=[a0+(a1-a0)*i/n for i in range(n+1)]
    for a in A:line([(x,z),(x+r*cos(a),z+r*sin(a))],w,m,y)
    for j in range(1,k+1):
        q=r*j/(k+.3)
        for u,v in zip(A,A[1:]):line([(x+q*cos(u),z+q*sin(u)),(x+q*.86*cos((u+v)/2),z+q*.86*sin((u+v)/2)),(x+q*cos(v),z+q*sin(v))],w,m,y)
def teeth(P,W,side=1,n=7,L=.3,m=None,a=3,b=-4,y=0):
    m=m or T(*OBS);Q=list(zip(P,W))[a:b]
    for i in range(n):
        p,w=Q[int(i*(len(Q)-1)/(n-1))];x,z=p
        sweep([(x+side*w*.7,z),(x+side*(w+L*.45),z+.03),(x+side*(w+L),z+.12)],[.13,.1,0],m,.4,y)
def lapis(x,z,r,a0=200,a1=520,y=-.1):
    ring(x,z,r,r*.3,T(*LAP),a0,a1,y=y,taper=True);ring(x,z,r*1.02,r*.05,T(*GOLD),a0+15,a1-15,y=y-.16)
    for i in range(3):disc(x+r*cos(a0+(a1-a0)*(i+1)/4),z+r*sin(a0+(a1-a0)*(i+1)/4),r*.08,Gl((.5,.75,1)),y-.3,.05,False)
def drum(x,z,r,y=-.1):
    disc(x,z,r,T(.75,.1,.1),y,.3);disc(x,z,r*.8,T(.97,.92,.8),y-.08,.1);
    for k in range(3):orn("crescent",x,z,k*120,r*.62,T(.15,.12,.2),y-.16)
def drums(x,z,R,n=8,r=.2,a0=0,a1=360,y=.35):
    ring(x,z,R,.045,T(*GOLD),a0,a1,y=y+.1)
    for i in range(n):a=a0+(a1-a0)*(i+.5)/n;drum(x+R*cos(a),z+R*sin(a),r,y)
def roots(x,z,L,m=None,g=(.35,1,.4),both=True,y=0,k=1):
    m=m or T(*WOOD)
    for s in((1,-1) if both else(1,)):
        for b,e,w in(((.55,.1),(.9,.62),.1),((.5,-.25),(1.05,-.05),.085),((.2,-.4),(.55,-.75),.07)):
            P=bez((0,0),b,e,12);P=[(s*(x+L*p),z+k*L*q) for p,q in P];path(P,[L*w*(1.15-i/12) for i in range(13)],m,.8,y)
            X,Z=P[-1];orn("leaf",abs(X),Z,40 if e[1]>0 else 100,L*.33,T(.25,.7,.2),y-.08,1 if X>0 else -1)
        line([(s*(x+L*p),z+k*L*q) for p,q in bez((.1,.03),(.55,.1),(.86,.52),8)],L*.02,Gl(g),y-.12)
def sun(x,z,r,y=-.3,n=8,core=(1,.55,.08)):
    """a small sun with curling flames, never spikes"""
    for i in range(n):
        a=i*360/n;path([(x+r*k*cos(a+q),z+r*k*sin(a+q)) for k,q in(((.8,0),(1.1,3),(1.4,10),(1.62,22),(1.7,36)) if r>.17 else((.8,0),(1.3,8),(1.65,30)))],[r*.2,r*.21,r*.15,r*.08,0] if r>.17 else [r*.2,r*.2,0],Gl((1,.34,.04)),.6 if r>.17 else .4,y+.06)
    disc(x,z,r,Gl(core),y,.09,False);disc(x,z,r*.6,Gl((1,.88,.5)),y-.05,.06,False)
def suns(x,z,R,n=9,r=.13,a0=0,a1=360,y=-.5):
    for i in range(n):a=a0+(a1-a0)*(i+.5)/n;sun(x+R*cos(a),z+R*sin(a),r,0,6)
def page(x,z,a=0,k=.4,y=-.6,g=(1,.35,.05)):
    f=lambda u,v:(x+k*(u*cos(a)-v*sin(a)),z+k*(u*sin(a)+v*cos(a)))
    quad([f(-.4,-.55),f(.4,-.5),f(.45,.55),f(-.36,.5)],T(.96,.9,.74),y,.03)
    line([f(0,-.35),f(0,.35)],k*.045,Gl(g),y-.06);line([f(0,.3),f(.25,.08)],k*.045,Gl(g),y-.06);line([f(0,.02),f(-.25,-.2)],k*.045,Gl(g),y-.06)
def haetae(x,z,k=1,y=-.35,moon=False):
    """blue-white guardian lion face, one horn"""
    B=T(.16,.42,.82);W=T(.93,.96,1);G=T(*GOLD)
    for i in range(9):a=-35+i*250/8;orn("wave",0,0,0,.01,W,0) if 0 else sweep([(x+k*.42*cos(a),z+k*.42*sin(a)),(x+k*.72*cos(a+8),z+k*.72*sin(a+8)),(x+k*.86*cos(a+32),z+k*.86*sin(a+32))],[k*.17,k*.13,0],W if i%2 else B,.5,y+.15)
    disc(x,z,k*.5,B,y,.25);sweep([(x,z+k*.35),(x,z+k*.75),(x+k*.06,z+k*1.05)],[k*.12,k*.08,0],G,.8,y-.1)
    for s in(1,-1):
        sweep([(x+s*k*.08,z+k*.12),(x+s*k*.22,z+k*.2),(x+s*k*.4,z+k*.34)],[k*.05,k*.07,0],G,.5,y-.14);disc(x+s*k*.21,z+k*.08,k*.1,Gl((1,.8,.2)),y-.1,.05,False);disc(x+s*k*.2,z+k*.07,k*.04,T(.05,.05,.1),y-.17,.04,False)
        sweep([(x+s*k*.22,z-k*.2),(x+s*k*.24,z-k*.5)],[k*.07,0],W,.6,y-.2)
    disc(x,z-k*.07,k*.11,G,y-.16,.1);sweep([(x-k*.33,z-k*.2),(x,z-k*.27),(x+k*.33,z-k*.2)],[.02,k*.08,.02],T(.5,.05,.1),.4,y-.14)
def wing(x,z,L,s,cols,n=7,a0=20,a1=118,y=.15,glowtip=None):
    for i in range(n):
        t=i/(n-1);orn("feather",x+.05*i*0,z-t*L*.18,a0+(a1-a0)*t,L*(1-.5*t),cols[i%len(cols)],y+.05*i,s)
        if glowtip:
            a=math.radians(a0+(a1-a0)*t);l=L*(1-.5*t);line([(s*(x+math.sin(a)*l*.25),z-t*L*.18+math.cos(a)*l*.25),(s*(x+math.sin(a)*l*.72+math.cos(a)*l*.13),z-t*L*.18+math.cos(a)*l*.72-math.sin(a)*l*.13)],.022,glowtip,y+.05*i-.12)
def quill(x,z,a,L,m,sh,y=0,w=.15,bend=.18,line_=True):
    n=12;P=[];W=[]
    for i in range(n+1):t=i/n;u,v=bend*L*t*t,L*t;P.append((x+u*cos(-a)+v*sin(a),z+u*sin(-a)+v*cos(a)));W.append(L*w*(0 if t==1 else min(1,.25+t*2.2)*(1 if t<.7 else ((1-t)/.3)**.6)))
    sweep(P,W,m,.3,y,line_);line(P[:-2],max(.012,L*.014),sh,y-L*w*.3-.03)
def spread(x,z,L,s,cols,sh,n=8,a0=28,a1=118,y=.2,w=.13):
    TF0=TF[:];k,a,dx,dz,mx=TF0
    for i in range(n):
        t=i/(n-1);TF[:]=[k,a,dx,dz,mx*s] if abs(a)<1e-6 else TF0
        quill(x+.06*i,z-.1*i,a0+(a1-a0)*t,L*(1-.55*t),cols[i%len(cols)],sh,y+.05*i,w,.16)
    TF[:]=TF0
def talos(c):
    P,W=curve(2.9,.4,0,.35,f=lambda t:.62+.6*math.sin(math.pi*t**1.2));path(P,W,c.M);vein(c,P,.07)
    path([(-.62,-.1),(0,.04),(.62,-.1)],[.1,.17,.1],c.G,.8);hold(c,-1.35);disc(0,-1.5,.23,c.G,-.12,.25);gem(0,-1.5,.1,c.g,1,-.25)
    for s in(1,-1):disc(s*.55,-.09,.1,T(.45,.24,.1),-.2,.1)
def simurgh(c):
    P,W=curve(4,.27,1.15,.4,f=lambda t:.85+.35*math.sin(math.pi*t));path(P,W,c.M);vein(c,P,.05)
    for i,a in enumerate((62,86,110)):ffeather(.05,-.05,a,1.25-.17*i,1,.05*i)
    for i,a in enumerate((70,100)):ffeather(.05,-.05,a,.95-.2*i,-1,.05*i)
    gem(0,0,.2,c.g,1.3,-.35);hold(c,-1.6);path(bez((0,-1.55),(-.1,-2),(-.5,-2.05),8),[.13,.13,.12,.11,.1,.08,.06,.04,0],c.G,.8)
def maui(c):
    P,W=curve(3,.27,-.2,.01,f=lambda t:1.05-.25*t);W[-1]=W[-2]=.2;path(P,W,c.M)
    N=22;A=[195-250*i/N for i in range(N+1)];path([(.42+.66*cos(a),3.05+.72*sin(a)) for a in A],[.24*(1-(i/N)**2.2)+.0 for i in range(N+1)],c.M,.35);path([(.95,2.42),(1.12,2.75),(1.42,2.98)],[.13,.1,0],c.M,.4)
    vein(c,P,.05,b=-2);
    for z in(.7,1.0,1.9,2.2):
        for d in(0,.09):line([(-.36,z+d),(.3,z+d+.14)],.035,T(*GOLD),-.14)
    web(.42,3.05,.52,0,360,8,3);ffeather(.05,-.05,72,1,1);ffeather(.05,-.05,72,1,-1);path([(-.4,0),(.4,0)],[.14,.14],T(*TUR),.9);gem(0,0,.17,c.g,1.2,-.4)
    hold(c,-1.65,wrap=T(*GOLD));ring(0,-1.85,.2,.06,T(*TUR),y=0);feather((.05,-2),(.3,-2.4),(.15,-2.9),.09,T(*RED))
def xibalba(c):
    P=[(0,z) for z in(0,.9,.9,1.8,1.8,2.7,2.7,3.4,4)];P=[(0,z+i*.004) for i,(x,z) in enumerate(P)];W=[.42,.42,.36,.36,.29,.29,.22,.2,0];path(P,W,c.M,.35)
    Q=[(0,.2+i*.14) for i in range(24)];V_=[.42 if z<.9 else .36 if z<1.8 else .29 if z<2.7 else .2 for x,z in Q]
    for s in(1,-1):teeth(Q,V_,s,8,.34,a=0,b=24)
    line([(0,.3),(-.13,.6),(.13,.9),(-.1,1.2),(.1,1.5),(-.08,1.8),(.08,2.1),(-.05,2.4),(.05,2.8),(0,3.3)],.045,c.g,-.18)
    web(0,-.1,.95,190,350,7,3);web(0,-.1,.95,10,170,7,3,y=.15)
    path([(-.75,.12),(-.7,-.1),(0,-.2),(.7,-.1),(.75,.12)],[.08,.16,.24,.16,.08],T(*TUR),.7)
    disc(0,-.12,.3,T(*BONE),-.36,.12);
    for s in(1,-1):disc(s*.12,-.08,.085,T(.05,.03,.1),-.42,.05,False);disc(s*.12,-.08,.04,c.g,-.47,.04,False);line([(s*.05,-.28),(s*.05,-.36)],.025,T(.05,.03,.1),-.44)
    for s in(1,-1):ffeather(.55,.05,35,.7,s)
    hold(c,-1.75);gem(0,-1.92,.2,T(*TUR),1.2,0)
def barque(c):
    P=[(0,0),(0,.5),(0,1),(.02,1.35)]+bez((.02,1.4),(1.25,1.9),(.85,3.1),12)+bez((.85,3.1),(.65,3.75),(.0,3.9),6)[1:]
    n=len(P)-1;W=[.17]*4+[.17+.22*math.sin(math.pi*i/(n-3))**.8 if i<n-3 else 0 for i in range(1,n-2)];W=W[:n+1];path(P,W,c.M,.3)
    teeth(P,W,1,8,.3,a=5,b=-2);line([(x-.05,z) for x,z in P[1:-2]],.05,c.g,-.15)
    lapis(.12,2.55,.42,150,420,-.05)
    path(bez((-1.25,.62),(0,-.75),(1.25,.62),16),[.02+.16*math.sin(math.pi*i/16) for i in range(17)],T(*GOLD),.9);path(bez((-.95,.2),(0,-.6),(.95,.2),12),[.05]*13,T(*TUR),.8,-.17)
    for s in(1,-1):path([(s*1.22,.55),(s*1.36,.85),(s*1.2,1.05)],[.06,.08,0],T(*TUR),.6)
    sun(0,.05,.2,-.55);disc(0,-.32,.16,T(*BONE),-.3,.1);web(0,-.45,.7,205,335,6,2)
    hold(c,-2,-.35);path([(-.25,-2.1),(0,-2),(.25,-2.1)],[.09,.14,.09],T(*GOLD),.8);gem(0,-2.25,.14,c.g,1.6,0)
def impundulu(c):
    P=[(0,0),(.1,.55),(.34,1.05),(-.22,1.2),(.02,1.9),(.26,2.4),(-.2,2.55),(0,3.2),(.1,3.7),(.2,4.6)];path(P,[.3,.32,.27,.3,.31,.24,.27,.24,.17,0],c.M,.35)
    line([(x*.9,z) for x,z in P[:-1]],.075,c.g,-.2);line([(x*.9,z) for x,z in P[:-1]],.03,c.w,-.27)
    drums(0,.15,1.45,7,.24,-20,200,.4)
    for s in(1,-1):wing(.1,.0,1.75,s,[T(.95,.96,1),T(.18,.17,.3)],6,38,112,.0,c.g)
    lapis(0,.05,.36,-60,240,-.35);gem(0,.08,.18,c.g,1.4,-.55)
    path([(-.12,-.2),(0,-.42),(.0,-.75)],[.12,.12,0],T(1,.45,.1),.8,-.25)
    hold(c,-2.1,-.3);[orn("claw",.02,-2.1,150,.6,T(1,.5,.12),0,s) for s in(1,-1)]
def caladbolg(c):
    P,W=curve(4.6,.55,0,.22,f=lambda t:.9+.2*math.sin(math.pi*t));path(P,W,c.M,.22)
    for i,k in enumerate(((1,.15,.2),(1,.55,.08),(1,.9,.2),(.25,.95,.35),(.2,.6,1),(.65,.3,1))):
        x=-.25+.1*i;line([(x,.25),(x,3.1-abs(i-2.5)*.12),(x*.35,4.1)],.05,Gl(k),-.17)
    roots(.12,0,1.75,y=-.05);drums(0,.0,1.2,5,.2,205,335,.35)
    P=bez((-.4,.35),(.6,.9),(-.42,1.5),12);path(P,[.07]*13,T(*WOOD),.9,-.12);orn("leaf",.3,1,70,.4,T(.25,.7,.2),-.2,1)
    ring(0,0,.42,.09,T(*GOLD),y=-.3);bolt((-.3,-.05),(.3,.1),Gl((.6,.75,1)),4,.04,.12);gem(0,0,.2,c.g,1.3,-.55)
    hold(c,-2.1,-.35);ring(0,-2.32,.22,.07,T(*GOLD),y=0);gem(0,-2.32,.1,c.g,1.2,-.2)
def cave(c):
    P,W=curve(5.4,.24,.75,.2);path(P,W,c.M,.4);line([(x-.1+.05*math.sin(i*1.3),z) for i,(x,z) in enumerate(P[1:-3])],.045,c.g,-.14)
    for i,k in enumerate(((1,.3,.3),(1,.85,.2),(.3,.9,.5),(.3,.6,1))):line([(x+.02+.05*i,z) for x,z in P[1:10]],.022,Gl(k),-.13)
    ring(0,0,.95,.13,T(*GOLD),y=0);disc(0,0,.83,T(.72,.86,.98),-.05,.12,n=32);disc(0,0,.62,Gl((.95,.98,1)),-.15,.04,False,32)
    for i in range(8):a=i*45;sweep([(.95*cos(a),.95*sin(a)),(1.32*cos(a),1.32*sin(a))],[.13,0],T(*GOLD),.6,.1)
    suns(0,0,1.75,9,.16,0,360);roots(.7,-.35,1,y=.1)
    path(bez((-.7,.35),(0,-.1),(.7,.35),10),[.09]*11,T(.95,.9,.75),.9,-.35)
    for x in(-.4,0,.4):path([(x,.12),(x+.09,-.05),(x-.05,-.15),(x+.06,-.38)],[.07,.07,.07,.04],T(1,1,1),.2,-.45)
    hold(c,-2.7,-.95,.13);gem(0,-2.85,.18,c.g,1.3,0)
def surtr(c):
    f=lambda t:.95+.25*t+.1*math.sin(t*23);P,W=curve(5.3,.72,0,.2,f=f);path(P,W,c.M,.2)
    for s in(1,-1):
        for i in range(9):orn("flame",W[2+2*i]*.75,P[2+2*i][1],28,.85+.05*i,Gl((1,.33,.03)),.12,s)
        line([(s*W[i]*.7,P[i][1]) for i in range(1,22)],.05,Gl((1,.6,.1)),-.14)
    random.seed(5);line([(random.uniform(-.13,.13),.3+i*.4) for i in range(11)],.09,Gl((1,.42,.04)),-.2);line([(random.uniform(-.05,.05),.5+i*.5) for i in range(8)],.035,c.w,-.27)
    for z in(1.1,1.9,2.7,3.5):page(.0,z,random.uniform(-12,12),.42,-.3)
    for s in(1,-1):orn("claw",.1,0,72,1.75,T(.3,.25,.35),0,s);orn("flame",.1,-.1,100,1.3,T(1,.4,.06),.08,s)
    ring(0,-.05,.5,.1,T(*GOLD),y=-.3);disc(0,-.05,.42,T(.72,.86,.98),-.36,.06);sun(0,-.05,.22,-.5)
    suns(0,1.6,2.35,7,.17,195,345,.3);hold(c,-2.8,-.45,.16);gem(0,-3,.26,c.g,1.3,0)
def samjogo(c):
    K=T(.14,.11,.25);K2=T(.36,.1,.16);GD=T(*GOLD);FI=Gl((1,.36,.03));W_=T(.93,.96,1)
    ring(0,.75,1.12,.075,GD,y=.12);ring(0,.75,.95,.04,FI,y=.12)
    for s in(1,-1):
        spread(.3,.35,2.9,s,[K,K2],Gl((1,.5,.06)),7,34,112,.3,.12);spread(.3,.25,1.75,s,[GD,T(1,.36,.06)],T(.5,.08,.05),5,46,118,-.02,.14)
        sweep([(s*x,z) for x,z in bez((.2,.25),(.9,1.15),(1.75,1.35),10)],[.2,.23,.24,.23,.21,.19,.17,.14,.11,.07,0],GD,.7,-.25)
    f=lambda t:.8+.45*math.sin(math.pi*t**.8);P,W=curve(5.9,.46,0,.32,f=f);path(P,W,K,.28)
    for s in(1,-1):
        line([(s*W[i]*.72,P[i][1]) for i in range(1,21)],.05,GD,-.16)
        for i in range(5):path(bez((s*W[6+3*i]*.7,P[6+3*i][1]),(s*(W[6+3*i]+.42),P[6+3*i][1]+.2),(s*(W[6+3*i]+.16),P[6+3*i][1]+.85),8),[.13,.14,.135,.12,.1,.08,.055,.03,0],FI,.5,.08)
    line([(0,1.5),(0,5)],.14,Gl((1,.3,.03)),-.2);line([(0,1.5),(0,4.6)],.055,c.w,-.28)
    # crow head, beak down over the Haetae brow
    path([(0,1.95),(0,1.7),(0,1.3),(0,.95)],[0,.3,.44,.3],K,.8,-.3)
    for i,a in enumerate((-38,-19,0,19,38)):sweep([(0+.25*sin(a),1.55),(.75*sin(a),1.55+.75*cos(a))],[.12,0],K if i%2 else K2,.5,-.2)
    for s in(1,-1):disc(s*.2,1.35,.09,Gl((1,.8,.2)),-.75,.05,False);sweep([(s*.06,1.4),(s*.36,1.55)],[.05,.02],GD,.5,-.78)
    path([(0,1.3),(0,1.1),(0,.62)],[.13,.17,0],GD,.9,-.72)
    haetae(0,-.0,.62,-.55)
    for s in(1,-1):sweep([(s*.4,-.2),(s*.85,-.42),(s*1.05,-.05)],[.12,.13,0],W_,.7,-.3)
    for s in(1,-1):suns(0,1.15,3.3,4,.17,*((20,75) if s>0 else (105,160)),-.0) if 0 else None
    for s in(1,-1):
        page(s*1.05,2.75,s*-14,.36,-.3)
    suns(0,.75,1.12,9,.1,0,360,-.05)
    hold(c,-2.6,-.55,.14)
    for x,b in((-.62,-.35),(0,0),(.62,.35)):
        path([(0,-2.55),(b,-2.85),(x,-3.25)],[.12,.1,.08],GD,.9)
        for d in(-.2,0,.2):path([(x,-3.2),(x+d*.9,-3.38),(x+d*1.1,-3.6)],[.06,.05,0],K if d else GD,.8,-.05)
def firebird(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(24),s*.95,-.1,s];P,W=curve(2.7,.33,.45,.4,f=lambda t:.6+.55*math.sin(math.pi*t));path(P,W,c.M)
        line([(x,z) for x,z in P[1:-4]],.05,T(*GOLD),-.14)
        for i in(5,9,13):orn("feather",P[i][0]+.15,P[i][1],20,.62,T(1,.55,.1),.05,1)
        disc(P[17][0]-.02,P[17][1],.15,T(*GOLD),-.15,.05);disc(P[17][0]-.02,P[17][1],.08,c.g,-.2,.05,False)
        path([(-.35,.0),(.35,.0)],[.09,.12],c.G,.9);hold(c,-1.2,-.1);feather((0,-1.2),(.25,-1.5),(.1,-1.9),.1,c.M,both=False)
    TF[:]=[1,0,0,0,1]
def fist(c,sleeve,plate,knuck,s):
    path([(0,-1.9),(0,-1.75),(0,-.8),(0,-.05)],[.52,.6,.5,.4],sleeve,.7);path([(0,0),(0,.35),(0,.95),(0,1.05)],[.42,.56,.6,.55],c.H,.55)
    for i in range(4):x=-.42+.28*i;path([(x,.95),(x,1.1),(x,1.5),(x,1.58)],[.13,.145,.14,.08],plate,.95,-.12)
    path([(-.55,.3),(-.78,.6),(-.7,1)],[.14,.15,.09],plate,.9)
def anansi(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(13),s*1.15,.5,s];fist(c,c.M,c.H,None,s)
        for i in range(5):
            band(-1.6+i*.33,.6-.035*i,.42-.024*i,.05,T(*GOLD))
        web(0,.45,.58,0,360,8,3,y=-.45);disc(0,.45,.15,T(.12,.09,.12),-.55,.1);disc(0,.28,.1,T(.12,.09,.12),-.55,.1);disc(0,.46,.05,c.g,-.68,.05,False)
        for k in(1,-1):
            for a in(-35,-10,15,40):line([(0,.42),(k*.28*cos(a),.42+.28*sin(a)+.1),(k*.46*cos(a),.42+.46*sin(a)-.03)],.025,T(.12,.09,.12),-.58)
        for i in range(4):gem(-.42+.28*i,1.15,.08,T(*GOLD),1,-.32)
    TF[:]=[1,0,0,0,1];line(bez((-.55,1.9),(0,1.35),(.55,1.9),8),.02,Gl((1,.75,.2)),-.4);line(bez((-.62,1.6),(0,1.0),(.62,1.6),8),.02,Gl((1,.75,.2)),-.4)
def butterfly(c):
    pole(c,-3,2.6);ob=T(*OBS)
    for s in(1,-1):
        for A,w,n in((((.08,2.15),(.9,3.5),(2.1,3.25)),.52,5),(((.08,1.95),(.95,1.7),(1.45,.75)),.4,4)):
            P=bez(*A,18);W=[w*max(0,math.sin(math.pi*(i/18*.86+.09)))**.75 for i in range(19)];W[-1]=w*.3
            path([(s*x,z) for x,z in P],W,c.M,.22);path([(s*x,z) for x,z in P[1:-1]],[q*.45 for q in W[1:-1]],T(.8,.25,.62),.62)
            E=[];O=[]
            for i in range(3,19):
                x,z=P[i];u,v=P[min(i+1,18)][0]-P[i-1][0],P[min(i+1,18)][1]-P[i-1][1];d=math.hypot(u,v);k=1 if n==5 else -1
                E.append((s*(x-v/d*W[i]*.93*k),z+u/d*W[i]*.93*k));O.append(.17*math.sin(math.pi*min(1,(i-2)/16*.8+.1)))
            O[-1]=0;path(E,O,ob,.45)
            for i in(6,9,12,15)[:n-1]:x,z=P[i];disc(s*x,z,.13,c.G,-.2,.09);disc(s*x,z,.07,c.g,-.24,.06,False)
            x,z=P[-1];path(bez((s*(x-.12),z),(s*(x+.3),z-.02),(s*(x+.42),z-.62 if n==5 else z-.7),8),[w*.3,w*.36,w*.36,w*.33,w*.28,w*.21,w*.13,w*.06,0],ob,.4)
        path([(s*x,z) for x,z in bez((.05,2.6),(.2,3.3),(.6,3.5),8)],[.04,.036,.032,.03,.028,.026,.03,.05,.03],c.G,.9)
    path([(0,1.3),(0,1.6),(0,2),(0,2.7),(0,2.95)],[.1,.19,.23,.19,.03],c.G,.9);gem(0,2.15,.16,c.g,1.4,-.3)
def sickle(c):
    pole(c,-3.4,2.3);N=26;A=[205-215*i/N for i in range(N+1)]
    path([(1.0+1.25*cos(a),2.1+1.25*sin(a)) for a in A],[.4*math.sin(math.pi*min(1,i/N*.72+.28))**.8*(i<N) for i in range(N+1)],c.M,.3)
    line([(1.0+1.12*cos(a),2.1+1.12*sin(a)) for a in A[2:-4]],.045,T(*GOLD),-.14)
    for i in range(3,24,4):a=A[i];disc(1+1.3*cos(a),2.1+1.3*sin(a),.06,c.g,-.16,.05,False)
    for i in range(7):ring(0,-2.6+i*.55,.24,.045,c.G,y=0)
    lapis(-.35,2.2,.42,40,320);
    for i in range(8):a=i*45;sweep([(0,2.25),(.36*cos(a),2.25+.36*sin(a))],[.09,0],T(*GOLD),.4,-.35)
    gem(0,2.25,.1,c.g,1,-.5)
def pike(c):
    pole(c,-3.6,1.5,.08,T(.35,.25,.2));P,W=curve(2.7,.3,.0,.35,1.3,f=lambda t:.95+.2*math.sin(math.pi*t));path(P,W,c.M,.35)
    for s in(1,-1):
        teeth(P,W,s,8,.33,T(1,.98,.9),a=1,b=-6)
        path([(s*x,z) for x,z in bez((.1,1.3),(.85,1.15),(.75,2.1),10)],[.13*(1-i/11) for i in range(11)],c.M,.6)
    line([(0,1.6),(0,3.2)],.05,c.g,-.16);disc(0,1.55,.13,T(.08,.08,.12),-.2,.08);disc(0,1.55,.06,c.g,-.28,.05,False)
    for i in range(5):z=.95-i*.12;line([(-.13,z),(.13,z+.06)],.035,T(.25,.5,.65),-.1)
    for s in(1,-1):path([(s*x,z) for x,z in bez((.05,.5),(.35,.2),(.28,-.35),8)],[.06*(1-i/9) for i in range(9)],T(.25,.5,.65),.4)
def leigong(c):
    pole(c,-3.2,1.6,.11);
    path([(-1.25,2.2),(-1.05,2.2),(-.5,2.2),(.5,2.2),(1.05,2.2),(1.25,2.2)],[.72,.86,.74,.74,.86,.72],c.M,.8)
    for x in(-.95,.95):path([(x-.07,2.2),(x+.07,2.2)],[.9,.9],c.G,.86)
    drum(0,2.2,.6,-.85);drums(0,2.2,1.85,8,.26,-25,205,.5)
    for s in(1,-1):
        for z in(1.65,1.95,2.25,2.55,2.85):sweep([(s*1.2,z),(s*1.62,z+.05)],[.13,0],T(*OBS),.5)
        P=bez((.1,1.2),(.7,.9),(.6,.2),10);path([(s*x,z) for x,z in P],[.12*(1-i/11) for i in range(11)],T(*BONE),.6)
        for i in(3,5,7):sweep([(s*P[i][0],P[i][1]),(s*(P[i][0]+.24),P[i][1]-.05)],[.07,0],T(1,.98,.9),.5)
    bolt((-1.1,3.4),(-.3,2.9),c.g,2);bolt((1.1,3.4),(.3,2.9),c.g,5);path([(0,3.0),(0,3.4),(0,3.75)],[.16,.13,0],c.G,.7)
def ygg(c):
    P=[(.12*math.sin(i*.75),-3.7+i*.27) for i in range(20)];path(P,[.13+.03*(i%2) for i in range(20)],c.M,.9);path([(-.1*math.sin(i*.75)+.03,-3.6+i*.27) for i in range(19)],[.05]*19,T(.3,.17,.09),.9,-.1)
    for s in(1,-1):
        for b,e in(((1.2,1.6),(.5,2.95)),((1.7,1.8),(1.25,3.0)),((1.1,1.1),(1.6,1.75))):
            Q=bez((0,1.3),b,e,12);path([(s*x,z) for x,z in Q],[.13*(1.1-i/12) for i in range(13)],c.M,.8);orn("leaf",Q[-1][0],Q[-1][1],20,.6,T(.3,.8,.25),-.05,s);orn("leaf",Q[8][0],Q[8][1],70,.45,T(.2,.62,.3),-.05,s)
        for i in range(3):orn("leaf",.1,-1.6+i*1.1,50,.4,T(.25,.7,.2),0,s if i%2 else -s)
    disc(0,2.35,.52,Gl((.1,.55,.4)),-.1,.2,False,28);disc(-.08,2.42,.34,c.g,-.2,.05,False,24);ring(0,2.35,.6,.05,c.G,y=-.15);ring(0,2.35,.95,.025,c.g,20,160,y=-.3,line=False)
    for i in range(4):z=-2.9+i*.8;line([(0,z),(0,z+.42)],.03,c.g,-.3);line([(0,z+.38),(.13,z+.22)],.03,c.g,-.3)
def keris(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(23),s*.95,-.1,s];N=36;P=[(.17*math.sin(i*.72)*(1-.3*i/N),3.3*i/N) for i in range(N+1)];W=[.25*(1.35-.75*i/N)*min(1,(N-i)/9) for i in range(N+1)];path(P,W,c.M)
        for d in(-.07,.07):line([(x+d*(1-i/N),z) for i,(x,z) in enumerate(P[1:-6])],.018,c.g,-.13)
        path([(-.5,.12),(-.2,-.02),(.3,0),(.62,.22),(.72,.5)],[.03,.13,.15,.11,0],c.G,.8)
        disc(.38,.16,.05,c.g,-.22,.05,False);orn("claw",.45,.1,60,.45,c.G,.05,1)
        path(bez((0,-.1),(.22,-.8),(-.28,-1.3),10),[.12,.13,.13,.12,.12,.12,.13,.15,.18,.17,.07],c.H,.9)
    TF[:]=[1,0,0,0,1]
def tengu(c):
    P,W=curve(4.7,.2,.75,.18);path(P,W,c.M,.4);line([(x-.09+.05*math.sin(i*1.7),z) for i,(x,z) in enumerate(P[1:-3])],.04,c.g,-.12)
    for i in range(9):orn("leaf",.0,-.05,abs(-88+22*i),1.15,T(.1,.45,.25) if i%2 else T(.16,.6,.32),.12+.02*i,1 if i>=4 else -1)
    disc(0,.02,.36,T(*RED),-.25,.2);sweep([(0,.05),(.0,-.02),(.42,-.12),(.8,-.08)],[.09,.11,.09,.05],T(*RED),.9,-.5)
    for s in(1,-1):sweep([(s*.07,.14),(s*.3,.27)],[.05,.03],T(1,1,1),.5,-.45);disc(s*.15,.09,.055,c.g,-.45,.05,False)
    hold(c,-2.1,-.3,.115);[path(bez((0,-2.1),(s*.5,-2.3),(s*.35,-2.8),8),[.05]*8+[0],T(1,.95,.8),.8) for s in(1,-1)];disc(0,-2.15,.13,T(1,.95,.8),-.15,.2)
def houyi(c):
    for s in(1,-1):
        P=[(x+.13*math.sin(i*.9)*(i/22),s*z) for i,(x,z) in enumerate(bez((.6,0),(1.45,1.7),(-.45,3.2),22))];path(P,[.23*(1-.6*i/22) for i in range(23)],c.M,.6)
        line(P[2:-3],.045,c.G,-.15);x,z=P[-1];lapis(x+.1,z+s*.05,.42,100 if s>0 else -20,300 if s>0 else 200)
        orn("claw",.95,.75,60,.7,c.G,.05,1) if s>0 else None;sweep([(-.42,s*3.15),(-1.55,0)],[.02,.02],c.g,.9,0,False)
        for k in range(4):sun(*P[5+4*k],.17,0,6)
    sun(.62,0,.3,-.5,10);rod(-.55,.55,.16,c.H,.6)
    sweep([(-1.55,0),(2.1,0)],[.045,.045],T(1,.95,.8),.9,-.2);sweep([(1.9,0),(2.1,0),(2.95,0)],[.03,.26,0],c.G,.5,-.2)
    for k in(.18,-.18):sweep([(-1.0,0),(-1.5,k*1.7)],[.09,.03],T(*RED),.4,-.2)
def volva(c):
    pg=T(.96,.9,.74)
    for s in(1,-1):
        q=lambda P,m,y,l=True:quad([(s*x,z) for x,z in P],m,y,.1,l)
        q([(0,-1.05),(1.7,-.75),(1.7,1.45),(0,1.1)],c.H,-.1);q([(.03,-.88),(1.55,-.6),(1.55,1.33),(.03,1.0)],pg,-.35)
        for i in range(3):
            for j in range(3):
                x=.35+.42*j;z=.55-.5*i+.12*j;line([(s*x,z),(s*x,z+.34)],.03,c.g,-.5);line([(s*x,z+(.3 if (i+j)%2 else .12)),(s*x+.13,z+(.12 if (i+j)%2 else .28))],.03,c.g,-.5)
        for i in range(4):orn("leaf",1.5,1.1-.55*i,55+18*i,.85,T(.1,.45,.25) if i%2 else T(.16,.6,.32),.1,s)
        P=bez((0,-1.05),(1.2,-1.6),(1.95,-.5),12);path([(s*x,z) for x,z in P],[.13*(1.1-i/14) for i in range(13)],T(*WOOD),.9,-.2);P=bez((1.95,-.5),(2.3,.6),(1.7,1.7),12);path([(s*x,z) for x,z in P],[.1*(1.1-i/13) for i in range(13)],T(*WOOD),.9,-.2);line([(s*x,z) for x,z in P[1:10]],.025,Gl((.35,1,.4)),-.33)
    path([(0,-1.3),(0,1.2),(0,1.75),(0,2.35)],[.1,.1,.13,0],T(*STEEL),.6,-.35);disc(0,1.25,.2,T(*RED),-.5,.1)
    ring(0,.35,2.45,.035,c.g,line=False);ring(0,.35,2.2,.02,c.g,line=False)
    for i in range(12):a=i*30;x,z=2.32*cos(a),.35+2.32*sin(a);line([(x,z-.12),(x,z+.12)],.022,c.g,.1);line([(x,z+.1),(x+.09,z)],.022,c.g,.1)
    disc(0,2.75,.3,T(.95,.98,1),-.3,.1);disc(0,2.75,.16,c.g,-.38,.05,False);disc(0,2.75,.07,T(.05,.05,.1),-.45,.04,False)
def bakunawa(c):
    N=30;X=lambda t:.42*math.sin(t*5.2)*(1-.25*t);P=[(X(i/N),4.1*i/N) for i in range(N+1)];W=[.5+.16*math.sin(math.pi*i/N)-.08*i/N for i in range(N+1)];path(P,W,c.M,.28)
    F=T(.75,.93,.98);fin=T(.05,.55,.62)
    for i in range(3,28,4):
        L=.75+.35*math.sin(math.pi*i/N)
        for s in(1,-1):sweep([(P[i][0]+s*W[i]*.7,P[i][1]-.15),(P[i][0]+s*(W[i]+L*.5),P[i][1]+.12),(P[i][0]+s*(W[i]+L*.8),P[i][1]+.62)],[.24,.17,0],fin,.3,.05)
    line(P[1:-2],.13,F,-.16);line(P[2:-3],.045,c.g,-.24)
    hx,hz=P[-1];mz=hz+1.05
    ring(hx,mz,.78,.1,F,y=.05);disc(hx,mz,.74,Gl((.8,.9,1)),.0,.05,False,30)
    for a,q in((40,.14),(200,.1),(130,.07)):disc(hx+.4*cos(a),mz+.4*sin(a),q,Gl((.6,.72,.95)),-.06,.03,False)
    for s in(1,-1):
        J=[(hx+s*x,hz+z) for x,z in bez((.0,-.25),(1.75,.35),(.55,2.05),14)];path(J,[.36*(1-i/15)+.05 for i in range(15)],c.M,.7,-.15)
        for i in(5,7,9,11):x,z=J[i];sweep([(x-s*.1,z-.05),(x-s*.42,z+.08)],[.11,0],T(1,1,1),.6,-.35)
        disc(hx+s*.42,hz-.0,.13,c.g,-.5,.05,False);disc(hx+s*.42,hz,.05,T(.02,.05,.15),-.58,.04,False)
        for q,a in((1.1,70),(.8,100)):sweep([(hx+s*.75,hz+.25),(hx+s*(.75+q*.5*sin(a)),hz+.25+q*.5*cos(a)+.1),(hx+s*(.75+q*sin(a)),hz+.35+q*cos(a))],[.15,.12,0],F,.5,.1)
        sweep([(s*.2,-.05),(s*.8,-.12),(s*1.25,.15),(s*1.3,.55)],[.2,.2,.13,0],F,.6);sweep([(s*.2,-.2),(s*.7,-.42),(s*1.05,-.3)],[.14,.12,0],fin,.6,.08)
    gem(0,-.1,.28,c.g,1.2,-.45);hold(c,-2.7,-.35,.16);sweep([(0,-2.65),(0,-2.95),(0,-3.3)],[.12,.3,0],fin,.4)
def hfist(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(13),s*1.45,.4,s];fist(c,c.M,T(.93,.96,1),None,s)
        for i in range(4):
            x=-.42+.28*i;P=[(x+.045*math.sin(j*1.5),1.45+j*.16) for j in range(8)];path(P,[.1*(1-j/7) for j in range(8)],T(*STEEL),.6,-.12);line(P[1:-2],.015,Gl((.3,1,.6)),-.25)
        haetae(0,.25,.72,-.55)
        ring(0,-1.05,.42,.1,T(.9,.92,1),y=-.5);disc(0,-1.05,.36,Gl((.75,.88,1)),-.55,.05,False,24);[sweep([(k*.5,-1.45),(k*.62,-1.0),(k*.3,-.68)],[.09,.1,0],T(.05,.5,.55),.7,-.6) for k in(1,-1)]
        for i in range(3):orn("wave",.5,-1.6+.5*i,50,.95,(c.G,T(.93,.96,1))[i%2],.1,1);orn("wave",.5,-1.6+.5*i,50,.6,T(.93,.96,1),.1,-1)
    TF[:]=[1,0,0,0,1]
# id: (draw, name, type, tier, place, story, metal, trim, grip, glow, motif, recipe)
D={
"talos":(talos,"Talos Shard","Sword",1,"Greece","Broken from the bronze giant. One vein of molten life still runs in it.",BRZ,(.62,.36,.14),(.3,.12,.06),(1,.45,.08),"spark",()),
"firebird":(firebird,"Firebird Knives","Daggers",1,"Russia","Two burning feathers that light a whole orchard at night.",RED,GOLD,(.4,.1,.06),(1,.75,.2),"feather",()),
"anansi":(anansi,"Anansi Threads","Gauntlets",1,"Ghana","Hand wraps of the spider who owns every story.",(.62,.3,.12),GOLD,(.16,.1,.14),(1,.7,.15),"web",()),
"simurgh":(simurgh,"Simurgh Saber","Sword",2,"Persia","A curved blade wearing the feathers of the wise giant bird.",(.93,.66,.3),GOLD,(.05,.3,.36),(1,.6,.15),"feather",("talos","firebird")),
"butterfly":(butterfly,"Obsidian Butterfly","Axe",2,"Mexico","Wings of the star goddess Itzpapalotl, edged with volcanic glass.",(.5,.12,.42),TUR,(.24,.1,.14),(1,.4,.75),"shard",()),
"maui":(maui,"Sunsnare Hook","Sword",3,"Polynesia","Maui, the great fisherman, roped the sun so the days would last longer.",(.93,.72,.42),TUR,(.32,.16,.08),(1,.78,.2),"web",("simurgh","anansi")),
"sickle":(sickle,"Seven Gates Sickle","Scythe",3,"Iraq (Sumer)","Seven rings for the seven gates of the queen below.",LAP,GOLD,(.12,.1,.26),(.4,.7,1),"moon",()),
"pike":(pike,"Pike-Jaw Spear","Spear",3,"Finland","Carved from the jaw of the giant pike in the Kalevala songs.",BONE,(.25,.5,.65),(.3,.2,.15),(.3,.9,1),"shard",()),
"xibalba":(xibalba,"Xibalba Edge","Sword",4,"Guatemala (Maya)","The hero twins beat the death lords, then became sun and moon.",(.16,.5,.4),TUR,(.2,.08,.1),(.35,1,.55),"shard",("maui","butterfly")),
"leigong":(leigong,"Thunder Duke's Drum","Warhammer",4,"China","Lei Gong beats his drums and the sky answers.",(.2,.3,.62),GOLD,(.4,.08,.08),(.55,.75,1),"bolt",("butterfly","pike")),
"barque":(barque,"Night Barque Khopesh","Sword",5,"Egypt","The boat that carries the sun through twelve hours of night.",(.95,.72,.26),GOLD,LAP,(.35,.7,1),"moon",("xibalba","sickle")),
"ygg":(ygg,"World Tree Branch","Staff",5,"Iceland (Norse)","A living branch that holds a small world in its leaves.",WOOD,GOLD,(.3,.17,.09),(.45,1,.55),"leaf",()),
"keris":(keris,"Naga Keris","Daggers",5,"Indonesia","Wavy blades that move like the serpent sleeping inside them.",(.35,.4,.46),GOLD,(.36,.15,.08),(.3,1,.6),"wave",()),
"impundulu":(impundulu,"Lightning Bird Edge","Sword",6,"South Africa","Impundulu: thunder from its wings, lightning from its claws.",(.8,.85,1),(.2,.2,.4),(.14,.12,.28),(.4,.65,1),"bolt",("barque","leigong")),
"tengu":(tengu,"Tengu Gale","Katana",6,"Japan","One wave of the mountain goblin's leaf fan starts a storm.",STEEL,(.85,.65,.25),(.5,.06,.06),(.4,1,.75),"leaf",()),
"houyi":(houyi,"Nine Suns Bow","Bow",6,"China","Hou Yi shot nine of the ten suns out of the sky.",RED,GOLD,(.3,.06,.06),(1,.55,.1),"sun",("sickle","keris")),
"caladbolg":(caladbolg,"Caladbolg","Sword",7,"Ireland","Its swing draws a rainbow and cuts the tops off hills.",(.85,.93,.9),GOLD,(.1,.35,.2),(.5,1,.6),"rainbow",("impundulu","ygg")),
"volva":(volva,"Seeress's Prophecy","Book",7,"Iceland (Norse)","The seeress told Odin how the world would end.",(.3,.12,.16),GOLD,(.42,.12,.14),(1,.4,.08),"page",("ygg","tengu")),
"bakunawa":(bakunawa,"Bakunawa, Moon Eater","Greatsword",7,"Philippines","The sea serpent that rose to swallow the moons.",(.08,.4,.6),(.6,.85,.95),(.06,.12,.32),(.55,.85,1),"wave",()),
"cave":(cave,"Heaven's Cave Tachi","Sword",8,"Japan","A mirror tricked the sun out of hiding and light came back.",(.9,.94,1),GOLD,(.55,.08,.1),(1,.85,.4),"sun",("caladbolg","houyi")),
"hfist":(hfist,"Haetae Guardians","Gauntlets",8,"Korea","The fire-eating guardian beasts who watch the palace gate.",(.16,.42,.82),GOLD,(.08,.16,.4),(.6,.9,1),"wave",("bakunawa","keris")),
"surtr":(surtr,"Surtr's Twilight","Sword",9,"Iceland (Norse)","The flaming blade, brighter than the sun, that ends the age.",(.14,.1,.17),(.3,.25,.35),(.2,.05,.06),(1,.4,.05),"flame",("cave","volva")),
"samjogo":(samjogo,"Samjogo, Crow of the First Sun","Sword",10,"Korea","The three-legged crow that lives inside the sun.",(.12,.09,.2),GOLD,(.45,.05,.07),(1,.5,.08),"crow",("surtr","hfist")),
}
