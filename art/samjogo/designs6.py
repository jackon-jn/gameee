"""The 10 weapons of the Gan Jiang and Mo Ye tree, drawn like the first five trees. x across, z along the blade, y depth."""
from designs5 import *

PIG=(.93,.62,.6);BEAR=(.4,.25,.15);PAPER=(.95,.86,.64);TIGER=(.95,.62,.16);SILVER=(.84,.88,.94);SEA=(.1,.35,.6);CROC=(.3,.46,.2);WINE=(.45,.1,.3)

def boar(x,z,k,skin,snout,g,y,s=1):
    """a boar's head seen from the side, facing s"""
    X=lambda a:x+s*k*a
    path([(X(-.7),z+k*.1),(X(-.1),z+k*.12),(X(.55),z-k*.08),(X(.95),z-k*.16)],[k*.6,k*.62,k*.36,k*.27],skin,.9,y)
    disc(X(1.0),z-k*.16,k*.25,snout,y-.08,.2)
    for q in(-.08,.1):disc(X(1.02),z-k*.16+k*q,k*.05,T(*NIGHT),y-.34,.05,False)
    way(((X(-.35),z+k*.5),(X(-.2),z+k*1.0),(X(-.65),z+k*1.2)),k*.3,skin,.6,y-.12,1,10,lambda t:(1-t)**.6)
    way(((X(.55),z-k*.35),(X(.95),z-k*.45),(X(.85),z+k*.2)),k*.13,T(*IVORY),.6,y-.3,1,10,lambda t:(1-t)**.6)
    disc(X(.1),z+k*.2,k*.1,g,y-.42,.06,False)

def bear(x,z,k,fur,g,y):
    """a bear's face from the front"""
    for s in(1,-1):disc(x+s*k*.62,z+k*.62,k*.26,fur,y+.02,.25);disc(x+s*k*.62,z+k*.62,k*.13,T(.7,.5,.34),y-.2,.06,False)
    path([(x,z+k*.85),(x,z+k*.2),(x,z-k*.6)],[k*.5,k*.82,k*.42],fur,.85,y)
    path([(x,z+k*.12),(x,z-k*.3),(x,z-k*.7)],[k*.2,k*.36,k*.26],T(.72,.52,.36),.7,y-.32)
    disc(x,z+k*.02,k*.16,T(*NIGHT),y-.62,.12);line([(x,z-k*.1),(x,z-k*.42)],k*.04,T(*NIGHT),y-.68)
    for s in(1,-1):eye(x+s*k*.36,z+k*.32,k*.15,g,s,14,y-k*.7,BEAR);sweep([(x+s*k*.16,z-k*.5),(x+s*k*.18,z-k*.9)],[k*.08,0],T(*IVORY),.5,y-.5)

def circe(c):
    wd=T(*WOOD);rod(-3.6,1.5,.11,c.H)
    for s in(1,-1):way(((.0,1.3),(1.25,1.75),(.62,3.05)),.2,c.H,.9,.02,s,20,lambda t:1-.75*t)  # the wand forks and holds her cup
    path([(0,1.55),(0,1.75),(0,2.1),(0,2.45)],[.12,.3,.52,.6],c.M,1.0,-.1)
    path([(-.62,2.45),(0,2.42),(.62,2.45)],[.08,.09,.08],c.G,1.1,-.12);disc(0,2.5,.42,c.g,-.18,.12)
    for x,z,r in((-.2,2.95,.14),(.18,3.25,.1),(-.05,3.6,.07)):disc(x,z,r,c.g,-.15,.12)  # it still bubbles
    boar(-.1,1.95,.3,T(*PIG),T(1,.75,.72),T(*NIGHT),-.55)
    for i in range(5):orn("leaf",.09,.9-.5*i,50+14*(i%2),.42,T(.3,.5,.26),-.12,1 if i%2 else -1)
    P=[(.13*sin(i*36),-2.6+.13*i) for i in range(30)];line(P,.045,T(.35,.55,.28),-.14)
    orn("petal",.0,.95,0,.38,T(1,1,1),-.25);[orn("petal",0,.95,a,.34,T(1,1,1),-.22,s) for a in(48,) for s in(1,-1)];disc(0,1.0,.07,c.G,-.5,.06,False)  # moly, white flower and black root
    path([(0,-3.55),(0,-3.8)],[.17,.1],c.G,.9)

def skofnung(c):
    f=lambda t:1+.04*math.sin(t*7);P,W=curve(5.0,.6,0,.3,0,f=f);path(P,W,c.M,.32)
    path([(0,.4),(0,2.2),(0,4.1)],[.2,.17,0],T(.3,.32,.4),.5,-.12)
    for i in range(12):  # twelve berserkers live in the blade: twelve marks
        z=.65+.27*i;line([(-.1,z),(.0,z+.12),(.1,z)],.03,c.g,-.42)
    for s in(1,-1):
        line([(s*w*.82,p[1]) for p,w in zip(P[1:-3],W[1:-3])],.03,T(.95,.97,1),-.18)
        way(((.2,.0),(.95,-.02),(1.35,.35)),.25,T(*BEAR),.95,0,s,14,lambda t:1-.25*t)  # the guard is two bear paws
        for i in range(4):way(((1.12+.14*i,.3-.1*i),(1.35+.16*i,.62-.12*i),(1.28+.2*i,.95-.2*i)),.1,T(*IVORY),.6,-.2,s,8,lambda t:(1-t)**.6)
    bear(0,.12,.46,T(*BEAR),c.g,-.32)
    hold(c,-1.95,-.45,.16,T(*BARK));path([(-.32,-2.05),(0,-2.0),(.32,-2.05)],[.12,.2,.12],c.G,1.0);disc(0,-2.25,.2,T(.8,.82,.78),-.05,.25)  # the healing stone
    way(((.1,-.35),(.5,-.7),(.42,-1.3)),.13,T(*BEAR),.7,.1,1,10,lambda t:1-.6*t)

def sibyl(c):
    pap=T(*PAPER);ink=T(.35,.1,.12);rnd=random.Random(9)
    for s in(1,-1):
        q=lambda P,m,y,l=True:quad([(s*x,z) for x,z in P],m,y,.14,l)
        q([(0,-1.3),(1.6,-1.1),(1.68,1.25),(0,1.45)],c.M,.02)
        q([(.1,-1.1),(1.42,-.95),(1.35,-.2),(1.5,.35),(1.3,.7),(1.44,1.08),(.1,1.28)],pap,-.25)  # the edge has been eaten by fire
        for r in range(7):
            z=.98-.29*r;x=.2
            while x<1.15:
                w=.08+.14*rnd.random();line([(s*x,z),(s*(x+w),z-.01)],.03,ink,-.42);x+=w+.07
        for i in range(6):orn("flame",1.36,-.95+.36*i,68-4*i,.55+.2*(i%2),c.g if i%2 else T(.95,.3,.1),-.38,s)
        for i in range(3):  # three rolls that are left; three times three were offered
            z=1.62+.24*i;path([(s*(.12),z),(s*.7,z+.04),(s*(1.25-.12*i),z+.02)],[.11,.12,.11],T(.86,.74,.5),1.0,.06+.05*i);spiral(s*(1.27-.12*i),z+.02,.1,T(.5,.32,.18),s,-.3+.05*i,.025,1.6)
    path([(0,-1.45),(0,1.5)],[.13,.13],c.G,.7,-.3);line([(0,-1.2),(0,1.2)],.04,c.g,-.55)
    for s in(1,-1):orn("leaf",0,1.6,28,.85,T(.35,.5,.2),-.42,s);orn("leaf",0,1.45,62,.7,T(.3,.45,.18),-.4,s)  # laurel of Apollo
    way(((0,-1.4),(.25,-1.8),(-.05,-2.25)),.1,T(*WINE),.6,-.2,1,10,lambda t:1-.4*t);disc(-.05,-2.3,.15,c.G,-.3,.14)

def nue(c):
    P,W=curve(4.5,.25,.62,.2,z0=.15);path(P,W,c.M,.4)
    for i in range(3,len(P)-6,3):  # tiger stripes break off the temper line
        (x,z),w=P[i],W[i];way(((x+w*.9,z),(x+w*.1,z+.06),(x-w*.6,z+.28)),.07,T(*TIGER),.5,-.2,1,8,lambda t:(1-t)**.7)
    line([(p[0]+w*.85,p[1]) for p,w in zip(P[1:-3],W[1:-3])],.035,c.g,-.18)
    for s in(1,-1):cloud(.3,.12,.27,T(.2,.16,.3),s,-.05);cloud(.5,-.12,.18,T(.32,.26,.44),s,-.14)  # the black cloud that sat on the palace
    path([(0,.5),(0,.15),(0,-.2)],[.3,.4,.22],T(.5,.26,.16),.85,-.3);path([(0,.32),(0,.08),(0,-.16)],[.2,.27,.15],T(.95,.55,.45),.6,-.62)  # a monkey's face
    for s in(1,-1):eye(s*.13,.18,.1,c.g,s,20,-.92,NIGHT);orn("flame",.26,.3,55,.5,T(.32,.16,.1),-.25,s)
    line([(-.12,-.04),(0,-.09),(.12,-.04)],.03,T(*NIGHT),-.92)
    hold(c,-2.05,-.45,.12,None,T(*TIGER))
    way(((0,-2.05),(.95,-2.35),(.35,-3.15)),.13,T(.25,.5,.25),.95,0,1,22,lambda t:1-.35*t)  # its tail is a snake
    path([(.42,-3.05),(.25,-3.3),(.1,-3.5)],[.1,.17,.07],T(.25,.5,.25),.9,-.05);disc(.2,-3.25,.045,c.g,-.5,.05,False);line([(.08,-3.5),(-.08,-3.68),(-.16,-3.64)],.02,T(1,.2,.2),-.05)

def sampo(c):
    pole(c,-3.2,1.0,.14);st=T(.2,.22,.34)
    path([(-1.7,1.7),(-1.45,1.7),(-.6,1.7),(0,1.7),(.6,1.7),(1.45,1.7),(1.7,1.7)],[.62,.72,.55,.5,.55,.72,.62],c.M,1.05,-.05)
    for s in(1,-1):
        for x in(.75,1.58):path([(s*x,1.02),(s*x,1.7),(s*x,2.38)],[.06,.08,.06],c.G,1.3,-.06)
        for i in range(8):a=45*i;line([(s*1.17+.1*sin(a),1.7+.1*cos(a)),(s*1.17+.25*sin(a),1.7+.25*cos(a))],.035,c.g,-.78)
        orn("feather",.3,2.5,42,.9,T(1,1,1),.05,s);orn("feather",.25,2.45,62,.75,T(.9,.94,1),.0,s)  # the tip of a swan's feather
    for a in range(0,360,30):path([(.78*sin(a),1.7+.78*cos(a)),(1.0*sin(a),1.7+1.0*cos(a))],[.14,.1],c.G,.9,-.4)  # the mill wheel
    disc(0,1.7,.84,c.G,-.5,.25);disc(0,1.7,.7,st,-.7,.1,False)  # the lid, bright with stars
    for r,a,q in((.0,0,.12),(.32,20,.07),(.32,140,.09),(.36,255,.06),(.55,75,.06),(.55,200,.08),(.55,318,.06)):
        x,z=r*sin(a),1.7+r*cos(a)
        for t in(0,90):line([(x-q*1.5*cos(t),z-q*1.5*sin(t)),(x+q*1.5*cos(t),z+q*1.5*sin(t))],.03,c.g,-.84)
    for i,(m) in enumerate((T(1,.85,.4),T(1,1,1),T(.95,.7,.2))):  # flour, salt and gold run out of it
        thread(((-.18+.18*i,.92),(-.34+.34*i,.55),(-.2+.2*i,.12)),.05,m,-.35)
    for z in(.0,-.2,-1.7,-1.9):ring(0,z,.2,.06,c.G,y=0)
    path([(0,-3.15),(0,-3.42)],[.22,.14],c.G,.95)
    bear(0,-.75,.24,T(*BEAR),c.g,-.28)

def knot(x,z,k,m,y,w=.09):
    """a Celtic triquetra"""
    for a in(0,120,240):
        P=[]
        for i in range(17):
            t=-60+120*i/16;r=k*(.28+.72*math.cos(math.radians(t*1.5)));P.append((x+r*sin(a+t),z+r*cos(a+t)))
        line(P,k*w,m,y)
    ring(x,z,k*.52,k*w*.8,m,y=y-.03,line=False)

def nuada(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(13),s*1.45,.4,s];fist(c,c.H,c.M,None,s)
        path([(0,.82),(0,.3),(0,-.3)],[.42,.5,.4],c.M,.75,-.42);knot(0,.3,.42,c.g,-.86)
        for i in range(4):  # fingers of jointed silver
            x=-.42+.28*i
            for z,w in((.98,.13),(1.28,.115),(1.55,.095)):path([(x*1.02,z-.13),(x*1.02,z),(x*1.02,z+.13)],[w*.8,w,w*.7],c.M,.8,-.3);
            for z in(1.13,1.42):line([(x*1.02-.06,z),(x*1.02+.06,z)],.03,c.g,-.42)
        for z,w in((-.62,.52),(-1.05,.56),(-1.5,.62)):path([(-w,z),(0,z-.06),(w,z)],[.19,.22,.19],c.M,.7,-.5);line([(-w*.7,z+.0),(0,z-.05),(w*.7,z+.0)],.035,c.G,-.9)
        gem(0,-1.08,.17,c.g,1.2,-.95)
        for q in(1,-1):
            way(((.42,-.4),(1.0,-.55),(.95,-1.35)),.15,c.M,.6,.05,q,14,lambda t:math.sin(math.pi*(.15+.85*t))**.7)
            spiral(q*.86,-1.4,.17,c.G,q,-.05,.035,1.6)
        disc(0,-1.8,.24,T(*GOLD),-.62,.2);[line([(.08*sin(a),-1.8+.08*cos(a)),(.19*sin(a),-1.8+.19*cos(a))],.025,Gl((.4,1,.85)),-.85) for a in range(0,360,60)]  # the small mill that drives the fingers
    TF[:]=[1,0,0,0,1]

def nuhoko(c):
    pole(c,-4.0,1.6,.1)
    f=lambda t:.55+.9*math.sin(math.pi*min(1,t*1.15))**.8;P,W=curve(2.9,.36,0,.55,1.75,f=f);path(P,W,c.M,.45)
    thread(((0,1.9),(.16,2.9),(0,4.1)),.05,c.g,-.3);thread(((0,1.9),(-.16,2.9),(0,4.1)),.05,c.g,-.3)
    for s in(1,-1):
        way(((.12,1.75),(1.15,1.95),(.82,3.2)),.2,c.M,.6,0,s,18,lambda t:(1-t)**.55)
        P2=bez((.15,1.45),(1.5,1.0),(1.25,2.2),18);path([(s*x,z) for x,z in P2],[.15*(1-i/21) for i in range(19)],T(*SEA),.8,.08)  # the sea lifts with it
        spiral(s*1.1,2.2,.2,T(.9,.97,1),s,-.02,.05,1.5);orn("wave",.2,1.35,70,.75,c.g,-.1,s)
        for z,r in((1.05,.12),(.72,.09)):disc(s*.62,z,r,T(.92,.98,1),-.1,.12)
    for i,(x,z,r) in enumerate(((.02,4.95,.12),(-.03,5.25,.085),(.02,5.48,.055))):disc(x,z,r,c.g,-.1,.14)  # the drops that turned into land
    ring(0,1.6,.34,.09,c.G,y=-.05);gem(0,1.6,.17,T(*JADE),1.1,-.3)
    for i in range(5):a=-60+30*i;way(((.32*sin(a),1.3+.0*a),(.45*sin(a),1.05),(.55*sin(a),.72+.1*abs(i-2))),.09,T(*JADE),.7,-.25,1,8,lambda t:math.sin(math.pi*(.25+.7*t)))  # curved jade beads
    for z in(.35,.15,-1.7,-1.9):ring(0,z,.17,.05,c.G,y=0)
    way(((0,-3.9),(.3,-4.3),(-.02,-4.75)),.14,c.M,.7,0,1,12,lambda t:(1-t)**.6)

def ammit(c):
    pole(c,-3.6,2.0,.11);cr=T(*CROC);pl=T(.86,.84,.55);iv=T(*IVORY)
    A=((-.1,2.55),(1.9,3.6),(3.0,.8));way(A,.42,c.M,.35,.04,1,28,lambda t:min(1,t*7+.4)*(1-t)**.5);thread(((.4,2.75),(1.8,3.2),(2.75,1.2)),.045,c.g,-.2)
    U=bez((-.7,2.75),(1.1,3.9),(2.5,2.45),24);path(U,[.5-.32*i/24 for i in range(25)],cr,.85,-.12)  # the long upper jaw lies on the blade
    Lw=bez((-.55,2.3),(.75,2.75),(1.75,1.85),20);path(Lw,[.26-.17*i/20 for i in range(21)],pl,.7,-.02)
    for i in range(4,23,3):(x,z)=U[i];a=30+3.6*i;h=.42-.008*i;b=.42-.3*i/24;sweep([(x-b*.55*sin(20),z-b*.9),(x-b*.3,z-b*.9-h)],[.085,0],iv,.6,-.4)
    for i in range(4,19,3):(x,z)=Lw[i];sweep([(x,z+.14),(x+.04,z+.42)],[.07,0],iv,.6,-.3)
    for i in range(1,20,2):(x,z)=U[i];orn("ray",x,z+.36-.012*i,8+4*i,.3,T(.2,.32,.14),-.05)  # the ridges on its back
    eye(.05,3.35,.17,c.g,1,14,-.92,CROC);disc(2.38,2.62,.055,T(*NIGHT),-.62,.05,False)
    for i in range(7):orn("flame",-.55,2.7-.22*i,-70-13*i,1.15-.08*i,(T(*LION),T(.62,.36,.12))[i%2],.06+.03*(i%2))  # a lion's mane behind it
    ring(0,1.45,.26,.07,c.G,y=-.15)
    line([(-.62,1.05),(.62,1.05)],.05,c.G,-.2)  # the scales: a heart against a feather
    for s in(1,-1):
        for d in(.2,-.2):line([(s*.6,1.05),(s*.6+d,.6)],.02,c.G,-.2)
        path([(s*.6-.24,.6),(s*.6,.54),(s*.6+.24,.6)],[.03,.09,.03],c.G,.9,-.2)
    disc(-.66,.74,.1,T(.9,.15,.2),-.3,.12);disc(-.54,.74,.1,T(.9,.15,.2),-.3,.12);path([(-.6,.74),(-.6,.58)],[.13,0],T(.9,.15,.2),.6,-.3);orn("feather",.6,.6,4,.42,T(1,1,1),-.35)
    for z in(-1.6,-1.85):ring(0,z,.18,.05,c.G,y=0)
    knot(0,-.35,.2,T(*SILVER),-.25,.14);path([(0,-3.5),(0,-3.8),(0,-4.1)],[.13,.2,0],c.G,.9)

def kunpeng(c):
    # one edge is the fish, the other the bird
    f=lambda t:1+.22*math.sin(math.pi*t**1.2);P,W=curve(5.9,.62,0,.32,0,f=f);path(P,W,c.M,.3)
    path([(p[0]-w*.45,p[1]) for p,w in zip(P[2:-4],W[2:-4])],[w*.42 for w in W[2:-4]],T(.08,.2,.42),.6,-.08)
    for r in range(9):  # scales on the left
        for k in range(2):x,z=-.2-.26*k-.04*(r%2),.75+.44*r+.2*k;ring(x,z,.17,.03,T(.45,.75,1),90,270,y=-.34,line=False)
    for i in range(9):orn("feather",.18,.7+.46*i,24-1.2*i,1.05-.05*i,(T(1,1,1),c.G)[i%2],-.12-.015*i)  # feathers on the right
    line([(0,.5),(.05,2.6),(0,4.9)],.045,c.g,-.42)
    s=1;spread(.25,.12,1.75,1,[T(1,1,1),c.G],c.g,7,42,118,.24,.05)  # its wing on one side of the guard
    for a,b,k in(((-1.1,.1),(-1.75,.95),.3),((-1.05,-.35),(-1.85,-.75),.27)):way(((-.2,-.05),a,b),k,T(.12,.3,.55),.8,.02,1,16,lambda t:.45+.55*math.sin(math.pi*min(1,.2+t*.8)))  # the great tail on the other
    for a,b in(((-.95,.1),(-1.6,.8)),((-.9,-.3),(-1.7,-.68))):thread(((-.3,-.05),a,b),.03,c.g,-.3)
    disc(0,.05,.42,c.G,-.22,.22);disc(0,.05,.31,T(.06,.14,.3),-.45,.1,False);spiral(0,.05,.25,c.g,1,-.56,.05,2)
    hold(c,-2.45,-.5,.16,T(.1,.2,.4));way(((0,-2.4),(.5,-2.7),(.1,-3.15)),.17,c.M,.8,0,1,12,lambda t:(1-t)**.6);ring(0,-2.45,.22,.06,c.G,y=-.1)
    bear(0,-.98,.2,T(*BEAR),c.g,-.28)

def moye(c):
    # Clean on purpose: the same short sword twice, once dark and once light, and one small dragon each.
    for s in(1,-1):
        TF[:]=[1,math.radians(23),s*.95,-.1,s]
        dark=s==1;b=T(.12,.11,.2) if dark else T(.95,.97,1);e=c.g if dark else Gl((.5,.4,1));d=T(.95,.97,1) if dark else T(.14,.12,.24)
        f=lambda t:1-.12*math.sin(math.pi*2*t);P,W=curve(3.7,.3,0,.35,z0=.25,f=f);path(P,W,b,.45)  # a straight jian with a waist
        line([(0,.45),(0,3.2)],.045,e,-.24)
        for q in(1,-1):line([(q*w*.84,p[1]) for p,w in zip(P[1:-3],W[1:-3])],.03,c.G if dark else T(.7,.74,.9),-.2)
        D2=[(.34*math.sin(i*.62)*(1-.02*i),.2+.105*i) for i in range(19)]  # the dragon winds up the blade
        path(D2,[.02+.085*math.sin(math.pi*min(1,(i+3)/21)) for i in range(19)],d,.8,-.34);x,z=D2[-1]
        path([(x,z-.05),(x+.03,z+.14),(x+.1,z+.36)],[.1,.15,.05],d,.8,-.4)
        for q in(1,-1):way(((x+q*.06,z+.06),(x+q*.24,z+.0),(x+q*.3,z-.26)),.05,c.G,.6,-.42,1,8,lambda t:(1-t)**.6)
        disc(x+.05,z+.15,.04,e,-.78,.05,False)
        way(((.0,.25),(.62,.15),(.78,.55)),.16,c.G,.9,-.05,1,12,lambda t:1-.65*t);way(((.0,.25),(-.62,.15),(-.78,.55)),.16,c.G,.9,-.05,1,12,lambda t:1-.65*t)
        disc(0,.2,.24,b,-.35,.2);disc(0,.2,.11,e,-.58,.08,False)
        hold(c,-1.45,-.15,.13);ring(0,-1.62,.2,.07,c.G,y=0)
        way(((0,-1.75),(.32,-2.2),(.05,-2.85)),.09,Gl((.95,.2,.25),.8),.5,0,1,14,lambda t:.5+.6*t)  # a red silk cord
    TF[:]=[1,0,0,0,1]

D.update({
"circe":(circe,"Circe's Wand","Staff",1,"Greece","One tap and the sailors were pigs. They kept their minds, which was the cruel part.",(.72,.5,.28),GOLD,WOOD,(.95,.42,.85),"leaf",()),
"skofnung":(skofnung,"Skofnung","Greatsword",2,"Denmark and Iceland","King Hrolf's sword, dug out of his grave mound. His best man fought as a bear.",(.68,.72,.8),COPPER,BARK,(.98,.62,.4),"claw",()),
"sibyl":(sibyl,"The Sibyl's Last Three Books","Book",3,"Rome","She offered nine and the king laughed. She burned three, then three more, and he paid the full price.",WINE,GOLD,(.3,.1,.1),(1,.5,.16),"flame",()),
"nue":(nue,"Bane of the Nue","Katana",4,"Japan","A monkey's face, a tiger's legs, a snake for a tail. It sat on the palace in a black cloud until Yorimasa shot.",(.36,.32,.5),GOLD,NIGHT,(1,.9,.25),"claw",("circe","skofnung")),
"sampo":(sampo,"Hammer of the Sampo","Warhammer",5,"Finland","Ilmarinen forged a mill with a lid of stars. It ground flour, salt and gold, and nobody could share it.",(.42,.5,.6),GOLD,(.82,.78,.68),(.35,1,.78),"star",("skofnung","sibyl")),
"nuada":(nuada,"Nuada's Silver Hand","Gauntlets",6,"Ireland","The king lost his hand and with it his crown. The healer made him one of silver that moved.",SILVER,GOLD,(.2,.3,.28),(.72,1,.86),"ray",("circe","sampo")),
"nuhoko":(nuhoko,"Ame-no-nuhoko","Spear",7,"Japan","Two gods stirred the sea with it from the bridge of heaven. The drops that fell became the first island.",(.62,.88,.95),GOLD,(.1,.2,.36),(.35,.92,1),"wave",("nue","sampo")),
"ammit":(ammit,"Ammit the Devourer","Scythe",8,"Egypt","She waits by the scales. If your heart is heavier than the feather, she eats.",(.6,.66,.4),GOLD,(.2,.16,.08),(.68,1,.3),"claw",("sibyl","nuada")),
"kunpeng":(kunpeng,"Kun and Peng","Greatsword",9,"China","A fish so big nobody knows its size. It turned into a bird, and its wings were clouds across the sky.",(.72,.84,.98),GOLD,(.08,.16,.32),(.3,.62,1),"wave",("skofnung","nuhoko")),
"moye":(moye,"Gan Jiang and Mo Ye","Daggers",10,"China","A husband and wife forged them as a pair. Lost for years, they met again at a river, and two dragons swam away.",(.82,.86,.96),GOLD,(.14,.1,.2),(.78,1,.94),"wave",("nue","ammit","kunpeng")),
})
