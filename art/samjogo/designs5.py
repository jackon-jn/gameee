"""The 10 weapons of the Monkey King tree, drawn like the first four trees. x across, z along the blade, y depth."""
from designs4 import *

PINE=(.78,.55,.3);BARK=(.4,.24,.13);SHELL=(.2,.42,.26);NIGHT=(.09,.08,.14);LION=(.95,.66,.22);MOON=(.92,.94,1);RUST=(.62,.1,.06)

def cloud(x,z,k,m,s=1,y=-.3):
    """a rolled cloud, as on old Chinese gold"""
    spiral(x,z,k,m,s,y,k*.2,1.3);way(((x,z-k),(x+k*1.5,z-k*1.1),(x+k*2.1,z-k*.2)),k*.24,m,.7,y,s,12,lambda t:(1-t)**.6)

def shellplate(x,z,k,m,edge,y):
    """a turtle's shell: one plate in the middle, six round it"""
    disc(x,z,k,edge,y,.2);disc(x,z,k*.88,m,y-.12,.12)
    ring(x,z,k*.4,k*.06,edge,y=y-.24,line=False)
    for a in range(0,360,60):line([(x+k*.4*sin(a),z+k*.4*cos(a)),(x+k*.84*sin(a),z+k*.84*cos(a))],k*.06,edge,y-.24)

def kalevi(c):
    f=lambda t:1+.05*math.sin(t*9);P,W=curve(5.1,.62,0,.14,0,f=f);path(P,W,c.M,.34)  # a plank, still a plank
    for x,a,b in((-.34,.5,4.3),(-.12,.9,4.7),(.14,.4,4.0),(.36,1.1,4.5)):line([(x+.04*math.sin(i*.9+x*9),a+(b-a)*i/14) for i in range(15)],.022,T(*BARK),-.2)
    for x,z in((-.2,3.4),(.24,1.9)):spiral(x,z,.13,T(*BARK),1,-.22,.03,1.8)
    line([(.5,.5),(.51,2.5),(.5,4.4)],.045,c.g,-.18)  # the edge the hedgehog told him to use
    for z in(.42,.62,4.35):path([(-.68,z),(0,z-.04),(.68,z)],[.07,.08,.07],T(.72,.62,.42),1.0,-.02)
    for i in range(13):orn("ray",0,-.05,-96+16*i,1.0-.12*(i%2),T(*BARK) if i%2 else T(.78,.62,.42),.02+.03*(i%2))  # the hedgehog
    path([(-.45,-.22),(0,-.1),(.45,-.22)],[.16,.28,.14],T(.85,.68,.46),.8,-.25);path([(.4,-.2),(.62,-.27),(.72,-.29)],[.13,.08,.05],T(.85,.68,.46),.7,-.3)
    disc(.74,-.29,.06,T(*NIGHT),-.35,.12);disc(.4,-.1,.055,T(*NIGHT),-.6,.06,False)
    hold(c,-1.9,-.4,.17,T(*BARK));path([(-.2,-2.0),(0,-1.95),(.2,-2.0)],[.12,.17,.12],c.M,.9)

def kappa(c):
    P,W=curve(4.3,.24,.62,.2,z0=.15);path(P,W,c.M,.4)
    line([(x+.02+.07*math.sin(i*.8),z) for i,(x,z) in enumerate(P[1:-3])],.04,c.g,-.15)
    shellplate(0,.1,.52,T(*SHELL),T(.72,.62,.25),-.05)
    disc(0,.1,.2,T(.9,.85,.6),-.36,.1);disc(0,.1,.15,Gl((.45,.9,1)),-.45,.06,False)  # the bowl of water he must not spill
    for i in range(9):orn("leaf",0,.06,-100+25*i,.78,T(.35,.6,.2),.14) if abs(-100+25*i)>30 else None  # reeds round the bowl
    hold(c,-2.0,-.4,.12,None,T(.55,.75,.4))
    path([(0,-2.0),(0,-2.25)],[.15,.12],T(.72,.62,.25),.95)
    way(((0,-2.2),(.55,-2.35),(.4,-2.95)),.035,T(.85,.15,.12),.6,.02,1,12,lambda t:1)
    path([(.38,-2.9),(.4,-3.2),(.44,-3.62)],[.05,.13,.03],T(.35,.7,.25),.95,0);orn("leaf",.38,-2.92,120,.3,T(.25,.5,.2),-.1)  # a cucumber, his price

def catface(x,z,k,fur,g,y):
    path([(x,z+k*.62),(x,z+k*.1),(x,z-k*.5)],[k*.5,k*.72,k*.24],fur,.8,y)
    for s in(1,-1):
        way(((x*s+k*.34,z+k*.4),(x*s+k*.62,z+k*.75),(x*s+k*.66,z+k*1.35)),k*.3,fur,.6,y,s,8,lambda t:(1-t)**.7)
        eye(x+s*k*.32,z+k*.12,k*.24,g,s,20,y-k*.55,NIGHT)
        for q in(-.1,-.28):line([(s*(x*s+k*.25),z+k*q),(s*(x*s+k*.95),z+k*(q*1.5+.04))],k*.03,T(*IVORY),y-k*.5)
    gem(x,z-k*.24,k*.09,T(.95,.6,.6),1,y-k*.6)

def catsith(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(23),s*.95,-.1,s]
        P,W=curve(2.6,.33,.62,.12,z0=.3,f=lambda t:1-.25*t);path(P,W,c.M,.4)
        line([(p[0]+w*.7,p[1]) for p,w in zip(P[1:-3],W[1:-3])],.04,c.g,-.18)
        for i in range(2):  # two more claws beside the long one
            way(((-.12-.12*i,.35),(-.42-.2*i,1.05-.2*i),(-.1-.3*i,1.75-.45*i)),.17-.03*i,c.M,.6,.06+.05*i,1,14,lambda t:(1-t)**.6)
            thread(((-.14-.12*i,.45),(-.42-.2*i,1.05-.2*i),(-.14-.3*i,1.6-.45*i)),.022,c.g,-.1)
        catface(0,.12,.46,T(*NIGHT),c.g,-.25)
        gem(0,-.45,.17,T(1,1,1),1.5,-.2)  # the white spot on its chest
        hold(c,-1.45,-.35,.13);way(((0,-1.4),(.75,-1.7),(.35,-2.35)),.1,T(*NIGHT),.9,0,1,16,lambda t:1-.3*t);disc(.35,-2.36,.09,T(1,1,1),-.05,.2)  # its tail
    TF[:]=[1,0,0,0,1]

def nemea(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(13),s*1.45,.4,s];fist(c,c.H,c.M,None,s)
        for q in(1,-1):
            for i in range(6):orn("flame",.32,.1-.2*i,50+15*i,1.05-.06*i,(T(.5,.22,.08),c.M)[i%2],.14+.04*(i%2),q)  # the mane
        for i in range(4):
            x=-.42+.28*i;way(((x,1.45),(x*1.3,2.1),(x*1.15+.14,2.55-.1*abs(i-1.5))),.13,T(*IVORY),.8,-.12,1,12,lambda t:(1-t)**.6)
            thread(((x,1.55),(x*1.28,2.05),(x*1.15+.08,2.4)),.022,c.g,-.38)
        path([(0,.75),(0,.35),(0,-.2)],[.34,.5,.24],c.M,.7,-.45)  # the lion's face on the back of the hand
        for q in(1,-1):
            disc(q*.42,.72,.15,c.M,-.55,.15);eye(q*.22,.38,.13,c.g,q,18,-.88,LION)
            way(((.02,-.1),(.3,-.08),(.36,.12)),.05,T(.4,.18,.08),.5,-.84,q,8,lambda t:1-.5*t)
            sweep([(q*.13,-.12),(q*.15,-.42)],[.06,0],T(*IVORY),.5,-.82)
        path([(-.13,.08),(0,-.02),(.13,.08)],[.05,.09,.05],T(.3,.12,.08),.6,-.88)
        for z in(-1.72,-1.35):path([(-.56,z),(0,z-.05),(.56,z)],[.07,.08,.07],c.G,1.1,-.1)
        gem(0,-1.05,.17,c.g,1.3,-.62);catface(0,-1.55,.17,T(*NIGHT),Gl((.8,1,.3)),-.75)
    TF[:]=[1,0,0,0,1]

def thoth(c):
    gd=T(*GOLD);pap=T(.95,.85,.6);lp=T(*LAP);ink=T(.12,.2,.5);rnd=random.Random(5)
    for s in(1,-1):
        q=lambda P,m,y,l=True:quad([(s*x,z) for x,z in P],m,y,.14,l)
        q([(0,-1.3),(1.65,-1.1),(1.72,1.3),(0,1.5)],c.M,.02);q([(.1,-1.1),(1.45,-.92),(1.52,1.15),(.1,1.32)],pap,-.25)
        for k in range(4):  # columns of signs: ripple, reed, sun, ankh
            for r in range(4):
                x,z=.32+.32*k,.98-.52*r;m=c.g if rnd.random()<.45 else ink;t=rnd.randrange(4)
                if t==0:line([(s*(x-.1+.05*i),z+.05*(i%2)) for i in range(5)],.025,m,-.42)
                elif t==1:orn("leaf",x,z-.16,8,.34,m,-.42,s)
                elif t==2:disc(s*x,z,.09,m,-.42,.05,False)
                else:ring(s*x,z+.08,.07,.022,m,y=-.42,line=False);line([(s*x,z),(s*x,z-.18)],.025,m,-.42);line([(s*(x-.09),z-.04),(s*(x+.09),z-.04)],.025,m,-.42)
        for z in(-1.02,1.26):gem(s*1.5,z,.12,c.g,1,-.3)
        spread(1.45,.35,1.75,s,[T(.95,.95,1),T(.95,.95,1),T(*NIGHT)],T(.6,.75,1),8,46,132,.2,.16)  # the ibis opens its wings
    path([(0,-1.45),(0,1.4),(0,1.75)],[.13,.13,.08],gd,.7,-.3)
    way(((0,1.55),(-.55,2.1),(-.05,2.55)),.15,T(*NIGHT),.9,-.3,1,14,lambda t:1-.25*t);disc(-.02,2.55,.2,T(*NIGHT),-.45,.3)
    way(((.1,2.6),(.75,2.7),(.9,2.0)),.08,gd,.8,-.45,1,14,lambda t:1-.75*t);disc(.03,2.6,.05,c.g,-.85,.05,False)  # head and long beak
    ring(-.05,3.1,.38,.09,gd,150,390,y=-.35,taper=True);disc(-.05,3.18,.23,Gl((.85,.93,1)),-.35,.12)  # the moon he won time from
    way(((0,-1.4),(.3,-1.8),(0,-2.2)),.07,lp,.6,-.2,1,10,lambda t:1-.4*t);catface(0,-2.3,.26,T(*NIGHT),Gl((.8,1,.3)),-.2)

def rabbit(c):
    pole(c,-3.2,1.0,.13);wd=T(*PINE)
    disc(0,1.95,1.45,T(*MOON),.5,.12);disc(-.5,2.4,.24,T(.78,.82,.95),.42,.05,False);disc(.62,2.6,.16,T(.78,.82,.95),.42,.05,False);ring(0,1.95,1.45,.06,c.G,y=.4)
    N=22;f=lambda t:.42+.2*abs(2*t-1)**2.2  # the pounding head, waisted like a rice mallet
    path([(-1.75+3.5*i/N,1.7) for i in range(N+1)],[f(i/N) for i in range(N+1)],wd,1.05,-.05)
    for k in(-.16,.05,.22):line([(-1.6+3.2*i/12,1.7+k*(1+.5*abs(i/6-1))) for i in range(13)],.022,T(*BARK),-.72)
    for s in(1,-1):
        for x in(.62,1.3):path([(s*x,1.18-.06*(x>1)),(s*x,1.7),(s*x,2.22+.06*(x>1))],[.07,.08,.07],c.G,1.3,-.05)
        path([(s*1.72,1.12),(s*1.76,1.7),(s*1.72,2.28)],[.09,.12,.09],T(1,1,1),1.2,-.05)  # pounded rice still on it
        way(((.16,2.55),(.5,3.4),(.28,4.15)),.2,T(1,1,1),.7,-.25,s,16,lambda t:math.sin(math.pi*min(1,t*.72+.24))**.7);way(((.19,2.7),(.46,3.35),(.29,3.9)),.09,T(1,.7,.78),.5,-.42,s,14,lambda t:math.sin(math.pi*min(1,t*.74+.2))**.7)
        disc(s*.17,2.24,.075,T(.75,.08,.15),-.84,.06,False);disc(s*.15,2.27,.025,T(1,1,1),-.89,.03,False);disc(s*.27,2.08,.06,T(1,.72,.78),-.78,.05,False)
        orn("wave",.2,.75,62,.85,c.g,.0,s)  # the river
    path([(0,1.86),(0,2.05),(0,2.3),(0,2.55)],[.26,.4,.38,.2],T(1,1,1),.85,-.5);disc(0,2.1,.045,T(1,.45,.55),-.86,.05,False)
    shellplate(0,1.32,.36,T(*SHELL),T(.72,.62,.25),-.72);disc(0,1.32,.1,c.g,-1.05,.05,False)
    for z in(.7,.5,-1.6,-1.8):ring(0,z,.2,.06,T(.72,.62,.42),y=0)
    path([(0,-3.15),(0,-3.4)],[.2,.13],c.G,.95)

def kronos(c):
    pole(c,-3.6,2.0,.1)
    A=((-.2,2.75),(1.95,3.75),(3.05,.75));way(A,.5,c.M,.35,0,1,28,lambda t:min(1,t*7+.4)*(1-t)**.5)
    thread(((.3,2.8),(1.8,3.3),(2.75,1.25)),.05,c.g,-.22);P=bez((.1,3.0),(1.95,4.05),(3.0,1.35),24)
    for i in range(3,22,3):x,z=P[i];orn("ray",x,z,20+5*i,.42,c.G,.05)  # the hours along its back
    way(((-.1,2.75),(-.8,3.0),(-1.05,2.35)),.26,c.M,.6,0,1,14,lambda t:(1-t)**.6)
    ring(0,2.15,.95,.075,c.G,y=.2)  # the ring of the year, the hourglass hangs in it
    for a in range(0,360,30):line([(.86*sin(a),2.15+.86*cos(a)),(1.04*sin(a),2.15+1.04*cos(a))],.035,c.g if a%90==0 else c.G,.0)
    N=16;path([(0,1.55+1.2*i/N) for i in range(N+1)],[.07+.3*abs(math.cos(math.pi*i/N))**.7*(1 if 0<i<N else .9) for i in range(N+1)],T(.6,.75,.95),.95,-.35)
    path([(0,1.6),(0,1.78),(0,1.95)],[.26,.2,0],Gl((1,.75,.25)),.9,-.68);path([(0,2.2),(0,2.38),(0,2.5)],[0,.17,.2],Gl((1,.75,.25)),.9,-.68);line([(0,1.8),(0,2.25)],.025,Gl((1,.85,.4)),-.75)
    for z in(1.5,2.8):path([(-.34,z),(0,z),(.34,z)],[.08,.1,.08],c.G,1.1,-.35)
    for s in(1,-1):spread(.12,1.2,1.15,s,[T(.95,.95,1),T(*NIGHT)],T(.6,.75,1),5,84,142,.18,.15)  # the ibis
    ring(0,.95,.26,.07,c.G,150,390,y=-.15,taper=True);disc(0,1.0,.12,c.g,-.2,.08)
    for z in(.55,-1.6,-1.85):ring(0,z,.17,.05,c.G,y=0)
    way(((0,-3.5),(.5,-3.85),(.15,-4.35)),.13,c.M,.6,0,1,14,lambda t:(1-t)**.6)

def durandal(c):
    f=lambda t:1+.12*math.sin(math.pi*t**1.4);P,W=curve(5.8,.6,0,.34,0,f=f);path(P,W,c.M,.3)
    for s in(1,-1):line([(s*w*.8,p[1]) for p,w in zip(P[1:-3],W[1:-3])],.04,c.G,-.18)
    path([(0,.5),(0,1.6),(0,3.6),(0,4.6)],[.17,.15,.1,0],T(.12,.2,.55),.5,-.12)
    line([(0,1.0),(0,4.2)],.04,c.g,-.4)
    for z in(1.35,2.05,2.75):  # lilies down the blade
        orn("petal",0,z,0,.42,c.G,-.42);[orn("petal",.02,z,38,.34,c.G,-.4,s) for s in(1,-1)];line([(-.12,z),(.12,z)],.035,c.G,-.5)
    line([(.62,3.0),(.36,3.12),(.42,3.3),(.2,3.42)],.04,c.g,-.24)  # the rock broke, not the sword
    for s in(1,-1):  # the guard is his horn, cut in two
        way(((.2,.0),(1.15,-.35),(1.75,.75)),.27,T(*IVORY),.85,0,s,20,lambda t:.55+.55*t)
        for x,z,a in((.62,-.1,.23),(1.2,.05,.25),(1.62,.5,.28)):disc(s*x,z,a*.95,c.G,-.12,.3)
        disc(s*1.76,.82,.3,c.G,-.05,.18);disc(s*1.76,.82,.19,T(.15,.08,.05),-.22,.06,False)
        for i in range(4):orn("flame",.2,.1-.1*i,58+24*i,.8,(T(.5,.22,.08),T(*LION))[i%2],-.1-.03*i,s)  # the lion's mane
    path([(0,.42),(0,.1),(0,-.35)],[.24,.38,.2],T(*LION),.8,-.42)
    for s in(1,-1):eye(s*.16,.13,.1,c.g,s,18,-.86,LION);disc(s*.3,.4,.11,T(*LION),-.45,.15);sweep([(s*.1,-.22),(s*.12,-.46)],[.05,0],T(*IVORY),.4,-.8)
    path([(-.1,-.08),(0,-.15),(.1,-.08)],[.04,.07,.04],T(.3,.12,.08),.6,-.86)
    hold(c,-2.4,-.5,.16);path([(0,-1.1),(0,-1.7)],[.19,.19],T(*PINE),.95)
    disc(0,-2.6,.3,c.G,-.1,.3);disc(0,-2.6,.18,c.g,-.32,.08,False)

def centipede(P,k,shell,edge,leg,y=0,w=.24):
    """a centipede laid along P: a plate and two legs at every step"""
    n=len(P)
    for i in range(n-1):
        (x,z),(u,v)=P[i],P[i+1];L=math.hypot(u-x,v-z) or 1;ux,uz=(u-x)/L,(v-z)/L;nx,nz=-uz,ux;t=i/(n-1);r=k*w*(.45+.55*math.sin(math.pi*min(1,t*.62+.38)))
        path([(x-ux*L*.15,z-uz*L*.15),(x+ux*L*.45,z+uz*L*.45),(x+ux*L*1.05,z+uz*L*1.05)],[r*.72,r,r*.8],shell if i%2 else edge,.8,y-.02*(i%2))
        for q in(1,-1):
            a=(x+nx*q*r*.8,z+nz*q*r*.8);b=(x+nx*q*r*2.1+ux*L*.35,z+nz*q*r*2.1+uz*L*.35);d=(x+nx*q*r*2.9-ux*L*.55,z+nz*q*r*2.9-uz*L*.55)
            sweep([a,b,d],[k*.055,k*.045,0],leg,.6,y+.05)

def omukade(c):
    sh=T(.16,.07,.1);ed=T(*RUST);lg=T(1,.55,.12)
    for q in(1,-1):
        P=[(x,q*z) for x,z in bez((.35,.45),(1.75,1.3),(-.3,3.05),17)];centipede(P,1.0,sh,ed,lg,0,.25)
        thread(((.42,q*.6),(1.45,q*1.4),(-.05,q*2.75)),.035,c.g,-.42)
        x,z=P[-1];path([(x+.12,z-q*.1),(x-.08,z+q*.12),(x-.3,z+q*.3)],[.24,.3,.17],ed,.85,-.1)  # a head at either end
        for s in(1,-1):
            way(((x-.25,z+q*(.3+.12*s)),(x-.55-.1*s,z+q*(.55+.35*s)),(x-.78,z+q*(.42+.1*s))),.08,lg,.7,-.12,1,10,lambda t:(1-t)**.6)
            way(((x-.05,z+q*.3),(x-.1+.35*s,z+q*1.0),(x+.1+.75*s,z+q*(1.15-.1*s))),.03,lg,.6,0,1,12,lambda t:1-.7*t)
        disc(x-.15,z+q*.32,.06,c.g,-.42,.05,False)
        sweep([(x+.05,z),(-1.35,0)],[.022,.022],T(1,.9,.7),.9,0,False)
    rod(-.5,.5,.16,c.H,.36);shellplate(.36,0,.33,T(*SHELL),c.G,-.2);disc(.36,0,.12,Gl((.5,.9,1)),-.5,.06,False)  # the dragon king's pearl
    for z in(.5,-.5):ring(.36,z,.2,.06,c.G,y=0)
    ring(.95,0,.42,.05,c.G,y=.15);[line([(.95+.36*sin(a),.36*cos(a)),(.95+.47*sin(a),.47*cos(a))],.03,c.G,.05) for a in range(0,360,45)]  # hours from the scythe
    sweep([(-1.35,0),(2.5,0)],[.045,.045],T(*IVORY),.9,-.25)
    path([(2.35,0),(2.65,0),(3.15,0)],[.1,.2,0],T(*STEEL),.6,-.25);gem(2.6,0,.09,c.g,1.4,-.45)
    for k in(.2,-.2):sweep([(-.75,0),(-1.3,k*1.7)],[.1,.03],T(1,.95,.88),.4,-.25)

def wukong(c):
    # Clean on purpose: one pillar, gold at both ends, and the two long feathers of his crown.
    rd=T(*RUST);gd=c.G
    pole(c,-4.1,3.9,.17)
    for a,b in((-4.35,-3.05),(2.75,4.75)):  # the gold hoops
        path([(0,a),(0,a+.12),(0,b-.12),(0,b)],[.23,.3,.3,.22],gd,1.0)
        for z in(a+.22,b-.22):ring(0,z,.31,.06,T(1,.86,.45),y=0)
    path([(0,4.72),(0,4.95),(0,5.5)],[.21,.26,0],gd,.95);path([(0,4.85),(0,5.0),(0,5.3)],[.08,.13,0],c.g,.6,-.3)
    for i,z in enumerate((3.15,3.55,3.95,4.3)):  # the writing on it: as you wish
        line([(-.13,z),(.13,z)],.035,c.g,-.34);line([(0,z+.13),(0,z-.13)],.035,c.g,-.34);line([(-.13,z-.14+.05*(i%2)),(.13,z-.14)],.03,c.g,-.34) if i%2 else line([(-.1,z+.14),(.1,z+.14)],.03,c.g,-.34)
    centipede([(.0,-1.35+.17*i) for i in range(15)],.62,rd,gd,gd,-.02,.4)  # the centipede's plates bind the grip
    disc(0,2.3,.62,T(*MOON),-.02,.16);ring(0,2.3,.62,.07,gd,y=-.1);disc(0,2.3,.34,gd,-.25,.12);disc(0,2.3,.24,c.g,-.38,.08,False)  # the moon, with his gold eye in it
    for s in(1,-1):
        cloud(.62,2.62,.24,gd,s,-.15);cloud(.5,1.72,.17,gd,s,-.15)
        P=bez((.3,2.7),(1.35,4.6),(2.35,3.1),24);path([(s*x,z) for x,z in P],[.1*(1-i/30) for i in range(25)],rd,.7,.12)  # pheasant feathers
        for i in range(2,24,2):x,z=P[i];orn("ray",x,z,150-4*i,.34,gd if i%4 else T(1,.4,.12),.1,s);orn("ray",x,z,10+4*i,.26,gd if i%4 else T(1,.4,.12),.1,s)
        disc(s*2.36,3.06,.13,c.g,.0,.1,False)
        way(((.18,1.55),(.85,1.4),(.95,.35)),.1,Gl((.95,.16,.1),.9),.4,.12,s,16,lambda t:.5+.5*math.sin(math.pi*t));orn("flame",.95,.42,172,.7,T(.95,.16,.1),.12,s)  # red silk
        way(((.1,1.9),(.62,1.55),(.98,1.95)),.12,T(*IVORY),.85,-.08,s,14,lambda t:.4+.7*t);disc(s*1.0,1.98,.12,T(.2,.35,.9),-.15,.15)  # Roland's horn, blue at the mouth

D.update({
"kalevi":(kalevi,"Kalevipoeg's Board","Greatsword",1,"Estonia","He broke plank after plank on the sorcerer's sons, until a hedgehog called out: use the edge!",PINE,(.72,.62,.42),BARK,(1,.8,.35),"leaf",()),
"kappa":(kappa,"Kappa's Bargain","Katana",2,"Japan","Bow to it, and it bows back and spills its strength. Then it owes you a favour.",(.62,.86,.84),(.72,.62,.25),(.12,.3,.22),(.35,.95,.85),"wave",()),
"catsith":(catsith,"Cat Sìth","Daggers",3,"Scotland","A black cat with one white spot. Do not let it step over the sleeping.",(.2,.18,.3),(.8,.8,.9),NIGHT,(.8,1,.3),"claw",()),
"nemea":(nemea,"Hide of Nemea","Gauntlets",4,"Greece","No blade could cut the lion. In the end only its own claws would do.",LION,GOLD,(.42,.2,.09),(1,.72,.2),"claw",("catsith","kalevi")),
"thoth":(thoth,"Book of Thoth","Book",5,"Egypt","Kept in a box inside a box under the Nile. Read it, and you understand every bird.",LAP,GOLD,(.3,.2,.12),(.4,.75,1),"ray",("catsith",)),
"rabbit":(rabbit,"The Moon Rabbit's Mallet","Warhammer",6,"China and Japan","Look up when the moon is full. Somebody small is still pounding.",MOON,GOLD,BARK,(.7,.85,1),"star",("kappa","kalevi")),
"kronos":(kronos,"Scythe of Cronus","Scythe",7,"Greece","It cut the sky away from the earth, and that is how time got in.",(.5,.52,.66),GOLD,(.16,.13,.24),(.72,.58,1),"ray",("thoth",)),
"durandal":(durandal,"Durandal","Greatsword",8,"France","Roland struck the rock to break it. The rock broke, and the gap is still in the mountain.",(.88,.92,1),GOLD,(.16,.2,.5),(.4,.62,1),"ray",("kalevi","nemea")),
"omukade":(omukade,"Hidesato's Last Arrow","Bow",9,"Japan","The centipede was wrapped seven and a half times round the mountain. Two arrows slid off. He licked the third.",RUST,GOLD,(.2,.08,.1),(1,.4,.12),"claw",("kappa","kronos")),
"wukong":(wukong,"Ruyi Jingu Bang","Spear",10,"China","It held the sea floor still until a monkey asked it to be smaller. It listens to one word: grow.",(.2,.05,.07),GOLD,(.22,.05,.07),(1,.66,.16),"flame",("rabbit","durandal","omukade")),
})
