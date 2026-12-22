"""The 10 new weapons of the Pangu tree, drawn like the first tree in designs.py. x across, z along the blade, y depth."""
from designs import *

IVORY=(.96,.93,.86);INK=(.08,.07,.17)
def swell(t,a=.86,b=.1,p=.7):return math.sin(math.pi*min(1,max(0,t*a+b)))**p
def way(A,W,m,t=.35,y=0,s=1,N=18,f=None):
    """a shape along one curve A of three points, as wide as W in its middle, mirrored by s"""
    path([(s*x,z) for x,z in bez(*A,N)],[W*(f or swell)(i/N)*(i<N) for i in range(N+1)],m,t,y)
def thread(A,w,m,y=-.2,s=1,N=14):line([(s*x,z) for x,z in bez(*A,N)],w,m,y)
def spiral(x,z,r,m,s=1,y=-.3,w=.04,turns=1.6,a0=0):
    N=26;line([(x+s*r*(1-i/N*.88)*cos(a0+turns*360*i/N),z+r*(1-i/N*.88)*sin(a0+turns*360*i/N)) for i in range(N+1)],w,m,y)
def eye(x,z,r,m,s=1,tilt=0,y=-.4,lid=IVORY):
    """an almond eye that looks at you"""
    X,Z=r*cos(tilt),r*sin(tilt);P=[(x+s*X*t,z+Z*t) for t in[i/8-1 for i in range(17)]]
    path(P,[r*.62*(1-(i/8-1)**2)**.8 for i in range(17)],T(*lid),.2,y);disc(x,z,r*.4,m,y-.12,.05,False);disc(x,z,r*.17,T(.03,.02,.06),y-.18,.04,False)

def labrys(c):
    pole(c,-3,2.7)
    for s in(1,-1):
        N=16;path([(s*(.1+1.45*i/N),2) for i in range(N+1)],[.34+.95*(i/N)**2.1 for i in range(N+1)],c.M,.3)
        way(((1.22,3.42),(2.05,2),(1.22,.58)),.24,T(*STEEL),.34,-.02,s,22,lambda t:math.sin(math.pi*(t*.98+.01))**.4)
        thread(((1.28,3.05),(1.72,2),(1.28,.95)),.04,c.G,-.2,s)
        k=.3;w=[(-1,-1),(1,-1),(1,1),(-.55,1),(-.55,-.5),(.5,-.5),(.5,.45),(-.05,.45),(-.05,0)]  # the labyrinth, cut into each blade
        line([(s*(1.0+k*x*1.15),2+k*z*1.35) for x,z in w],.045,c.g,-.22)
        for q in(1,-1):line([(s*.3,2+q*.2),(s*.62,2+q*.3),(s*.62,2+q*.14)],.03,c.G,-.2)
        way(((.08,2.62),(1.0,2.75),(.72,3.75)),.17,T(*IVORY),.7,-.1,s,14,lambda t:(1-t)**.6)
        thread(((.3,2.68),(.6,2.74),(.75,2.95)),.05,c.G,-.42,s,6)
    path([(0,1.5),(0,1.75),(0,2.3),(0,2.6),(0,3.0)],[.12,.23,.23,.27,.1],c.G,.9);gem(0,2,.15,c.g,1.3,-.42)
    for i in range(3):ring(0,-1.0+i*.75,.17,.05,c.G,y=0)

def arash(c):
    for s in(1,-1):
        P=bez((.55,0),(1.25,1.35),(.1,2.65),18)+bez((.1,2.65),(-.3,3.05),(.05,3.45),8)[1:];n=len(P)-1
        path([(x,s*z) for x,z in P],[.2*(1-.72*i/n)+.02 for i in range(n+1)],c.M,.55)
        line([(x,s*z) for x,z in P[2:-6]],.04,c.G,-.16)
        for i,L in((5,.95),(9,.8),(13,.65)):
            x,z=P[i];orn("feather",x-.02,s*z,62 if s>0 else 118,L,c.G if i==9 else T(*TUR),.12)
        path([(x,s*z) for x,z in P[-7:]],[.09,.12,.13,.12,.1,.07,0],c.G,.6,-.02)
        sweep([(-.1,s*2.95),(-1.45,0)],[.018,.018],c.g,.9,0,False)
    disc(.62,0,.34,c.G,-.35,.12);disc(.62,0,.25,T(*LAP),-.45,.08)
    path([(.42,-.08),(.62,.0),(.82,-.08)],[.02,.15,.02],T(1,1,1),.1,-.55)  # Mount Damavand on the boss
    rod(-.5,.5,.15,c.H,.6)
    sweep([(-1.45,0),(2.3,0)],[.04,.04],T(*IVORY),.9,-.25);path([(2.15,0),(2.4,0),(3.25,0)],[.05,.24,0],c.g,.5,-.25)
    for q in(.2,-.2):sweep([(-.85,0),(-1.1,q),(-1.55,q*1.5)],[.05,.1,.02],T(*TUR),.4,-.25)

def kama(c):
    pole(c,-3.4,2.7)
    for j,(z,L,m) in enumerate(((2.55,1.0,c.M),(1.95,.82,T(.86,.95,.93)),(1.4,.64,c.M))):  # three weasels, three sickles
        A=((.05,z),(1.6*L,z+.75*L),(2.75*L,z-1.0*L));way(A,.36*L,m,.28,-.05*j,1,22,lambda t:min(1,t*8+.35)*(1-t)**.62)
        thread(((.3,z+.02),(1.5*L,z+.5*L),(2.45*L,z-.62*L)),.03,c.g,-.22-.05*j)
        disc(.0,z,.17,c.G,-.2,.1)
    for i,(a,L) in enumerate(((-38,.95),(-62,1.15),(-88,1.2),(-112,1.0),(-134,.75))):orn("feather",-.03,2.05,a,L,T(*IVORY) if i%2 else T(.72,.5,.3),.05+.02*i)
    spiral(-.62,2.05,.32,c.g,-1,-.35,.035)
    for z in(.55,.3,-1.6,-1.85):ring(0,z,.17,.05,c.G,y=0)
    for s in(1,-1):way(((0,.35),(s*.35,-.1),(s*.18,-.95)),.07,T(.1,.45,.42),.4,0)
    way(((0,-3.35),(.05,-3.6),(.35,-3.95)),.1,c.M,.5,0,1,8,lambda t:1-t)

def xingtian(c):
    pole(c,-3.2,3.0,.11);dk=T(.2,.07,.06)
    N=20;path([(-.25+2.0*i/N,2) for i in range(N+1)],[.62+.75*(i/N)**1.6 for i in range(N+1)],c.M,.42)  # the giant's body is the blade
    way(((1.3,3.62),(2.45,2),(1.3,.38)),.3,T(*STEEL),.4,-.02,1,24,lambda t:math.sin(math.pi*(t*.98+.01))**.4)
    for z,q in((2.62,1),(1.38,-1)):line([(-.1,z),(.6,z+q*.08),(1.35,z+q*.5)],.06,c.G,-.26)
    for x,y in((.28,-.1),(1.1,-.3)):  # eyes where his breast was
        disc(x,2.32,.27,c.G,-.3+y,.12);disc(x,2.32,.2,T(.05,.02,.02),-.4+y,.05,False);disc(x,2.3,.11,c.g,-.46+y,.05,False)
    path([(.0,2.68),(.35,2.62),(.58,2.45)],[.05,.1,.02],dk,.3,-.42);path([(1.42,2.72),(1.07,2.62),(.84,2.45)],[.05,.1,.02],dk,.3,-.68)
    path(bez((.18,1.72),(.7,1.38),(1.25,1.75),12),[.17*swell(i/12,1,0,.5) for i in range(13)],T(.06,.01,.01),.12,-.36)  # and a mouth at his navel
    for i in range(5):x=.36+i*.17;z=1.7-.14*math.sin(math.pi*(i+1)/6);path([(x,z+.09),(x,z-.1)],[.055,.015],T(*IVORY),.1,-.45)
    way(((-.2,2.3),(-1.2,2.75),(-1.55,1.75)),.34,c.M,.5,0,1,16,lambda t:(1-t)**.55);way(((-.2,1.8),(-.8,1.8),(-1.0,1.15)),.2,c.G,.5,.02,1,12,lambda t:(1-t)**.6)
    path([(0,2.7),(0,3.1),(0,3.75)],[.17,.2,0],c.G,.8)
    for i,a in enumerate((160,185,210)):orn("flame",-.02,1.25,a,.85-.1*i,T(*RED),.12)
    for z in(.9,.65,-1.9,-2.15):ring(0,z,.2,.06,c.G,y=0)

def baize(c):
    pg=T(1,.97,.88);g2=T(*GOLD)
    for s in(1,-1):
        q=lambda P,m,y,l=True:quad([(s*x,z) for x,z in P],m,y,.1,l)
        q([(0,-1.15),(1.75,-.85),(1.75,1.45),(0,1.15)],c.M,-.08);q([(.03,-.95),(1.58,-.68),(1.58,1.3),(.03,1.02)],pg,-.33)
        eye(s*.8,.55,.36,c.g,s,12,-.5,(1,1,1));eye(s*.55,-.25,.2,c.g,s,14,-.5,(1,1,1));eye(s*1.2,-.12,.2,c.g,s,14,-.5,(1,1,1))
        for i in range(3):line([(s*.3,-.52-.11*i),(s*(1.35-.2*i),-.33-.11*i)],.022,T(.35,.3,.45),-.46)
        for i in range(6):orn("flame",1.55,1.35-.42*i,48+19*i,1.15-.07*abs(i-2),T(*IVORY) if i%2 else c.G,.08,s)  # the mane
        way(((.2,1.3),(.55,2.35),(1.35,2.55)),.17,g2,.6,-.15,s,14,lambda t:(1-t)**.6);way(((.45,1.75),(.35,2.35),(.65,2.75)),.1,g2,.5,-.12,s,10,lambda t:(1-t)**.6)
        path([(s*1.72,1.42),(s*1.78,.3),(s*1.72,-.82)],[.07,.07,.07],g2,.5,-.2)
    path([(0,-1.3),(0,1.2),(0,1.6)],[.11,.11,.03],g2,.7,-.35);eye(0,1.75,.3,c.g,1,90,-.4,(1,1,1))
    for i in(-1,0,1):orn("flame",0,-1.2,180+24*i,.75,T(.55,.75,1),.1)

def hound(x,z,a,k,c,y,s=1):
    """a snarling hound's head that looks along a (degrees from up, to the right)"""
    a=math.radians(a);ux,uz=math.sin(a),math.cos(a);nx,nz=uz,-ux;P=lambda pts:[(s*(x+k*(ux*p+nx*q)),z+k*(uz*p+nz*q)) for p,q in pts]
    path(P([(-.75,.12),(-.2,.02),(.2,-.05),(.55,-.08),(.95,-.05)]),[k*w for w in(.2,.3,.27,.15,.06)],c.M,.7,y)
    path(P([(0,.2),(.35,.3),(.72,.27)]),[k*w for w in(.16,.12,.03)],c.M,.6,y+.02)
    for p in(.4,.58,.74):sweep(P([(p,.02),(p+.02,.2)]),[k*.05,0],T(1,1,.95),.3,y-.12)
    path(P([(-.15,-.22),(-.45,-.5),(-.72,-.5)]),[k*w for w in(.13,.12,0)],c.G,.5,y-.03)
    X,Z=P([(.2,-.12)])[0];disc(X,Z,k*.09,c.g,y-.4,.05,False)

def scylla(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(23),s*.95,-.1,s];N=30
        P=[(.1*math.sin(i*.5)*(1-.5*i/N),.35+3.0*i/N) for i in range(N+1)];W=[.27*(1.15-.55*i/N)*min(1,(N-i)/9) for i in range(N+1)];path(P,W,c.M)
        line([(x+.02,z) for x,z in P[1:-5]],.035,c.g,-.15)
        for i in(6,11,16):x,z=P[i];path([(x-.2,z-.05),(x-.42,z+.1),(x-.5,z+.38)],[.1,.09,0],c.G,.4,.03)
        hound(0,.15,0,.62,c,-.12);hound(.22,-.02,62,.68,c,0);hound(-.22,-.02,-62,.68,c,0)  # three heads a blade, six in all
        path(bez((0,-.1),(.12,-.8),(0,-1.3),10),[.12]*9+[.1,.08],c.H,.9)
        way(((0,-1.25),(-.3,-1.6),(-.05,-1.95)),.11,c.G,.5,0,1,10,lambda t:1-t);way(((0,-1.25),(.35,-1.5),(.4,-1.8)),.08,c.G,.5,.02,1,10,lambda t:1-t)
    TF[:]=[1,0,0,0,1]

def dagda(c):
    # One end of the club kills, the other gives life back: iron and bone on the left, a living tree on the right.
    pole(c,-3.3,1.2,.13);lf=T(.2,.66,.26);lf2=T(.5,.86,.3);ir=T(.17,.16,.24)
    N=20;path([(0,.85+2.75*i/N) for i in range(N+1)],[.24+.5*swell(i/N,.72,.12,.8) for i in range(N+1)],c.M,1.0)
    path([(-.32,1.35),(-.42,2.0),(-.45,2.8),(-.3,3.5)],[.16,.26,.3,.14],ir,.95,-.06)
    for z,x in((1.55,-.55),(2.05,-.72),(2.6,-.78),(3.15,-.68)):path([(x,z),(x-.22,z+.03),(x-.66,z+.16)],[.19,.14,0],T(*IVORY),.7,-.05)
    for z,x in((1.8,-.38),(2.35,-.42),(2.9,-.42)):disc(x,z,.09,T(*STEEL),-.62,.1)
    for z,a,L in((1.45,82,.8),(1.95,66,1.05),(2.5,56,1.2),(3.0,38,1.15),(3.35,18,.95)):orn("leaf",.42,z,a,L,lf if L<1.1 else lf2,.0)
    for z,a in((1.75,75),(2.3,60),(2.85,48)):orn("petal",.6,z,a,.42,Gl((1,.8,.45)),-.35)
    for x,b in((.14,.5),(.34,.62)):thread(((x,1.1),(x+b*.35,2.1),(x*.7,3.3)),.035,c.g,-.6)
    ring(0,2.35,.42,.075,c.G,y=-.68)
    for a in(90,210,330):spiral(.2*cos(a),2.35+.2*sin(a),.17,c.G,1,-.72,.035,1.25,a+180)  # triskele
    for z in(1.02,3.5):path([(-.42,z),(0,z-.03),(.42,z)],[.09,.1,.09],c.G,1.05)
    for z in(.7,.45,-2.0,-2.25):ring(0,z,.22,.06,c.G,y=0)
    path([(0,3.55),(0,3.85),(0,4.05)],[.22,.16,0],c.G,.7);disc(0,-3.4,.2,c.G,-.1,.1)

def gae(c):
    pole(c,-3.8,1.4,.085);N=26
    P=[(0,1.2+3.4*i/N) for i in range(N+1)];path(P,[.3*(.55+.6*math.sin(math.pi*(i/N)**.7))*min(1,(N-i)/12) for i in range(N+1)],c.M,.4)
    path([(0,1.4),(0,3.0),(0,4.2)],[.07,.05,0],c.g,.6,-.2)
    for s in(1,-1):
        for j,(z,L) in enumerate(((3.55,.62),(3.0,.84),(2.42,1.05),(1.85,1.22))):  # the barbs that open inside the foe
            way(((.08,z),(.62*L,z+.12),(.86*L,z-.95*L)),.15*L**.5,c.M if j%2 else T(*IVORY),.35,.03*j,s,14,lambda t:min(1,t*5+.5)*(1-t)**.65)
            thread(((.2,z-.02),(.56*L,z+.04),(.76*L,z-.62*L)),.022,c.g,-.16+.03*j,s,8)
        way(((.05,1.2),(.5,1.05),(.42,.35)),.1,c.G,.6,0,s,10,lambda t:(1-t)**.6)
    path([(0,.75),(0,1.05),(0,1.4)],[.15,.2,.12],c.G,.9);gem(0,1.1,.12,c.g,1.4,-.35)
    for i in range(4):z=.55-i*.14;line([(-.13,z),(.13,z+.06)],.035,T(*RED),-.1)
    path([(0,-3.7),(0,-3.95),(0,-4.4)],[.12,.15,0],T(*IVORY),.7)

def gram(c):
    f=lambda t:.95+.22*math.sin(math.pi*t**.7);P,W=curve(5.6,.52,0,.35,0,f=f);path(P,W,c.M,.28)
    for s in(1,-1):line([(s*W[i]*.72,P[i][1]) for i in range(2,20)],.04,T(*GOLD),-.17)
    path([(0,.6),(0,3),(0,4.9)],[.13,.11,0],T(.3,.36,.5),.5,-.14)
    crack=[(-.5,2.55),(-.2,2.8),(-.05,2.6),(.2,2.95),(.5,3.05)];line(crack,.055,c.g,-.24);line([(-.05,2.6),(.02,2.25),(-.1,2.0)],.035,c.g,-.24);line([(.2,2.95),(.12,3.35),(.24,3.65)],.035,c.g,-.24)  # where it was broken and forged again
    dr=T(.12,.42,.3);sc=T(.55,.8,.38);N=60  # Fafnir, wound round the blade he died on
    A=[.4+i/N*13.4 for i in range(N+1)];Q=[(.8*math.sin(A[i]),3.3-3.1*i/N) for i in range(N+1)];w=[.03+.19*(i/N)**.7 for i in range(N+1)]
    for i in range(N):
        y=-.46*math.cos((A[i]+A[i+1])/2);path([Q[i],Q[i+1]],w[i:i+2],dr if i%5 else sc,.75,y)
        if i%5==2 and abs(Q[i][0])>.45:q=1 if Q[i][0]>0 else -1;sweep([(Q[i][0]+q*w[i]*.6,Q[i][1]),(Q[i][0]+q*(w[i]+.22),Q[i][1]+.16)],[.08,0],T(*GOLD),.4,y)
    path([(-.95,-.1),(-.45,-.02),(0,.0),(.45,-.02),(.95,-.1)],[.12,.2,.24,.2,.12],T(*GOLD),.8)
    for s in(1,-1):
        way(((.75,-.08),(1.45,-.2),(1.6,.75)),.17,dr,.6,0,s,14,lambda t:(1-t)**.55);way(((.9,-.12),(1.2,-.5),(1.55,-.42)),.1,T(*GOLD),.5,.03,s,10,lambda t:(1-t)**.6)
    # his head lies on the guard
    path([(0,.62),(0,.28),(0,-.05),(0,-.42)],[.1,.32,.27,.12],dr,.6,-.55);disc(0,.36,.07,sc,-.95,.06)
    for s in(1,-1):disc(s*.17,.2,.075,c.g,-.92,.05,False);way(((.2,.4),(.55,.65),(.5,1.1)),.09,T(*GOLD),.4,-.5,s,10,lambda t:(1-t)**.6);sweep([(s*.1,-.3),(s*.13,-.52)],[.05,0],T(1,1,.95),.3,-.8)
    ring(0,-2.45,.26,.08,T(*GOLD),y=0);gem(0,-2.45,.13,c.g,1,-.2);hold(c,-2.25,-.35,.14)

def pangu(c):
    # Clean on purpose: one night blade, one day blade, and the seam of the world's egg between them.
    pole(c,-3.4,1.2,.12);nt=T(*INK);dy=T(1,.9,.66);GD=T(*GOLD)
    for s,m,e in((-1,nt,Gl((.45,.35,1))),(1,dy,Gl((1,.72,.25)))):
        N=18;path([(s*(.05+1.6*i/N),2.35+.12*i/N) for i in range(N+1)],[.4+1.0*(i/N)**1.9 for i in range(N+1)],m,.3)
        way(((1.25,4.35),(2.95,2.6),(1.2,.55)),.34,m,.26,0,s,26,lambda t:math.sin(math.pi*(t*.97+.015))**.5)
        edge=bez((1.3,4.32),(3.32,2.6),(1.25,.58),28);line([(s*x,z) for x,z in edge[2:-2]],.05,e,-.1)
        thread(((.45,2.85),(1.2,2.95),(1.5,3.6)),.045,GD,-.26,s);thread(((.45,1.85),(1.2,1.8),(1.5,1.2)),.045,GD,-.26,s)
        way(((.2,1.2),(.85,1.25),(1.2,.35)),.15,GD,.6,0,s,12,lambda t:(1-t)**.55)
    rnd=random.Random(7)
    for i in range(15):  # stars in the night half
        x=rnd.uniform(.75,1.95);z=2.45+rnd.uniform(-.55,.55)*x;disc(-x,z,rnd.choice((.03,.045,.07)),Gl((.85,.9,1)),-.32,.12,False)
    for a in range(3):spiral(1.05+.42*a,2.45+(-.42,.3,-.2)[a],.24,GD,1,-.34,.04,1.4,60*a)  # cloud lines in the day half
    path([(0,1.0),(0,1.6),(0,2.2),(0,2.8),(0,3.2)],[.16,.3,.24,.3,.12],GD,.9)
    N=20;path([(0,1.62+1.25*i/N) for i in range(N+1)],[.44*math.sin(math.pi*(.02+.96*i/N))**.55*(1.08-.22*i/N) for i in range(N+1)],nt,1.0,-.12)
    line([(0,1.72),(-.09,1.95),(.1,2.15),(-.08,2.4),(.05,2.62),(0,2.8)],.07,c.g,-.72);ring(0,2.24,.62,.07,GD,y=-.3)
    path([(0,3.15),(0,3.6),(0,4.0),(0,5.0)],[.13,.17,.13,0],GD,.7);line([(0,3.4),(0,4.7)],.03,c.g,-.26)
    for z in(.75,.5,-2.1,-2.35):ring(0,z,.2,.06,GD,y=0)
    way(((0,-3.3),(0,-3.6),(0,-4.0)),.2,GD,.7,0,1,8,lambda t:1-t)

D.update({
"labrys":(labrys,"Labyrinth Labrys","Axe",2,"Crete","The double axe of the maze. Whoever it hunts keeps turning the wrong way.",BRZ,GOLD,(.4,.1,.08),(1,.42,.16),"maze",("talos",)),
"arash":(arash,"Arash's Border Bow","Bow",2,"Persia","One arrow, shot from a mountain at dawn, flew until noon and drew a country's border.",(.14,.3,.62),GOLD,(.4,.14,.08),(.35,.9,1),"feather",()),
"kama":(kama,"Kamaitachi","Scythe",4,"Japan","Three weasels ride one wind: the first trips you, the second cuts, the third heals the wound.",(.55,.74,.76),(.75,.55,.25),(.18,.14,.12),(.45,1,.78),"claw",("sickle","arash")),
"xingtian":(xingtian,"Xingtian's Defiance","Axe",5,"China","He lost his head to a god, made eyes of his breast and a mouth of his navel, and fought on.",(.6,.2,.12),GOLD,(.16,.09,.08),(1,.3,.08),"flame",("labrys","butterfly")),
"baize":(baize,"Bai Ze Codex","Book",5,"China","The white beast told an emperor the name of every spirit there is. This is what he wrote down.",IVORY,GOLD,(.3,.3,.5),(.3,.65,1),"wave",()),
"scylla":(scylla,"Scylla's Hounds","Daggers",6,"Greece","Six heads wait in the cliff over the strait, and each takes one sailor.",(.12,.45,.52),(.8,.55,.35),(.1,.12,.2),(.35,1,.85),"claw",("keris","kama")),
"dagda":(dagda,"The Dagda's Club","Warhammer",7,"Ireland","One end kills nine men in a blow. The other end wakes them again.",(.46,.28,.15),GOLD,(.2,.13,.08),(.5,1,.35),"leaf",("xingtian","ygg")),
"gae":(gae,"Gae Bulg","Spear",8,"Ireland","Cut from the bones of a sea monster. It goes in as one point and opens into thirty.",(.55,.05,.12),GOLD,(.16,.08,.1),(1,.12,.25),"claw",("pike","scylla")),
"gram":(gram,"Gram, the Reforged","Greatsword",9,"Norway","Odin broke it, a dwarf forged it again, and it opened the dragon Fafnir from below.",(.62,.71,.86),GOLD,(.3,.12,.08),(1,.62,.15),"flame",("dagda","baize")),
"pangu":(pangu,"Pangu, Splitter of Heaven and Earth","Axe",10,"China","Before there was a sky there was an egg. He woke inside it, and swung.",INK,GOLD,(.16,.1,.2),(.75,.6,1),"ray",("gram","gae")),
})
