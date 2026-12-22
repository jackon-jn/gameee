"""The 10 weapons of the Dojigiri tree, drawn like the first two trees. x across, z along the blade, y depth."""
from designs2 import *

ICE=(.72,.9,1);WHEAT=(.93,.7,.28);SNOW=(.95,.98,1);SHELL=(.2,.12,.34)

def maple(x,z,r,m,a=0,y=-.3,s=1):
    """a five-fingered maple leaf on its stem"""
    for k,L in((-105,.62),(-52,.9),(0,1),(52,.9),(105,.62)):orn("ray",x,z,a+k,r*L*1.15,m,y+.01*abs(k)/52,s)
    disc(x,z,r*.3,m,y-.02,.06,False);t=math.radians(a+180);line([(x,z),(x+s*r*.7*math.sin(t),z+r*.7*math.cos(t))],r*.05,m,y)

def snow(x,z,r,m,y=-.3,w=.03):
    for a in range(0,180,60):line([(x-r*cos(a),z-r*sin(a)),(x+r*cos(a),z+r*sin(a))],w,m,y)
    for a in range(0,360,60):
        for d in(-32,32):line([(x+r*.55*cos(a),z+r*.55*sin(a)),(x+r*.55*cos(a)+r*.34*cos(a+d),z+r*.55*sin(a)+r*.34*sin(a+d))],w*.8,m,y)

def dyrnwyn(c):
    P,W=curve(3.5,.27,0,.34,.1);path(P,W,c.M,.42)
    for s in(1,-1):line([(s*(.06+.045*math.sin(i*.85)),z) for i,(x,z) in enumerate(P[1:-6])],.03,c.g,-.17)  # the fire asleep in the steel
    way(((-1.0,.02),(0,.34),(1.0,.02)),.17,c.G,.8,-.05);[spiral(s*1.0,.12,.17,c.G,s,-.1,.05,1.2,-90) for s in(1,-1)]
    for s in(1,-1):orn("flame",.16,.12,24,.95,c.g,-.02,s)
    hold(c,-1.45,-.1,.12);disc(0,-1.62,.24,c.G,-.15,.3);ring(0,-1.62,.14,.03,c.g,y=-.34)

def stymph(c):
    lt=T(.98,.72,.36)
    for s in(1,-1):
        P=[(x,s*z) for x,z in bez((.45,0),(1.5,1.35),(-.35,2.95),22)];path(P,[.2*(1-.6*i/22) for i in range(23)],c.M,.7)
        for i in range(7):  # the limb is a bronze wing: every feather is an arrow
            x,z=P[4+2*i];quill(x+.02,z,(58-5*i) if s>0 else (122+5*i),1.15-.09*i,c.M if i%2 else lt,T(.4,.2,.08),.12+.02*i,.14,.1)
        disc(P[-1][0],P[-1][1],.12,c.G,-.1,.15);sweep([P[-1],(-1.35,0)],[.02,.02],T(1,.95,.8),.9,0,False)
    path([(.25,.62),(.62,.72),(.98,.6),(1.55,.42)],[.17,.24,.17,0],c.M,.8,-.12);disc(.72,.74,.07,c.g,-.42,.05,False)  # the bird's head and beak
    rod(-.5,.5,.15,c.H,.45)
    sweep([(-1.35,0),(2.2,0)],[.045,.045],c.H,.9,-.2);quill(2.0,0,90,1.15,lt,T(.4,.2,.08),-.2,.17,0)
    for k in(.18,-.18):sweep([(-.8,0),(-1.3,k*1.7)],[.09,.03],lt,.4,-.2)

def serket(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(23),s*.95,-.1,s]
        A=bez((0,.25),(-.55,1.7),(.1,2.35),6)  # a scorpion's tail, joint by joint, and the sting is the blade
        for i,(x,z) in enumerate(A[:-1]):
            X,Z=A[i+1];k=.33-.028*i;path([(x,z),(x+(X-x)*.45,z+(Z-z)*.45),(X,Z)],[k*.72,k,k*.62],c.M,.85,-.02*i);line([(x-k*.5,z+.08),(x+k*.5,z+.08)],.03,c.G,-k*.85)
        way(((.0,2.2),(.75,2.95),(1.05,1.75)),.3,c.G,.55,-.08,1,18,lambda t:min(1,t*4+.5)*(1-t)**.6);thread(((.1,2.35),(.72,2.72),(.98,2.0)),.03,c.g,-.3)
        for q in(1,-1):  # pincers are the guard
            way(((.1*q,.2),(.75*q,.15),(.72*q,.75)),.15,c.M,.7,0,1,12,lambda t:.55+.45*t);way(((.68*q,.6),(1.02*q,1.05),(.55*q,1.4)),.17,c.G,.6,-.04,1,12,lambda t:(1-t)**.6);way(((.6*q,.62),(.42*q,.9),(.5*q,1.25)),.09,c.G,.6,-.04,1,10,lambda t:(1-t)**.6)
        disc(0,.18,.26,c.M,-.2,.2);gem(0,.18,.14,c.g,1.2,-.42)
        path(bez((0,-.1),(.1,-.8),(0,-1.35),10),[.12]*9+[.1,.08],c.H,.9)
        for z in(-.45,-.8,-1.15):ring(.05,z,.15,.045,c.G,y=0)
    TF[:]=[1,0,0,0,1]

def yuki(c):
    P,W=curve(4.6,.2,.7,.18);path(P,W,c.M,.4);line([(x-.07+.05*math.sin(i*.95),z) for i,(x,z) in enumerate(P[1:-3])],.035,c.g,-.13)
    for i,a in enumerate((-82,-48,-16,16,48,82)):orn("crystal",0,.02,abs(a),.72-.12*(i%2),T(*ICE),.1,1 if a>0 else -1)  # frost for a guard
    disc(0,.0,.4,T(*SNOW),-.16,.14);snow(0,.0,.34,T(.3,.55,.85),-.36,.035)
    hold(c,-2.1,-.3,.115,None,T(*SNOW))
    for s,e in((1,1.1),(-1,.8)):way(((0,-2.05),(s*.7,-2.3),(s*.35*e,-3.2)),.09,T(*SNOW),.3,.05,1,14,lambda t:.5+.5*(1-t));snow(s*.35*e,-3.3,.14,c.g,-.1,.025)

def vasilisa(c):
    pole(c,-3.7,1.35,.09)
    for s in(1,-1):  # two birch arms hold the skull up
        way(((0,1.1),(s*1.3,1.3),(s*.95,2.75)),.13,c.H,.8,.1,1,16,lambda t:.45+.55*(1-t));way(((s*.98,2.1),(s*1.5,2.3),(s*1.45,2.95)),.08,c.H,.8,.1,1,10,lambda t:(1-t)**.7)
    N=20;path([(0,1.75+1.35*i/N) for i in range(N+1)],[(.3+.42*min(1,i/N*2.6)) *min(1,(1-(i/N))/.45+.12)**.5 for i in range(N+1)],c.M,.85)
    for s in(1,-1):
        disc(s*.27,2.42,.2,T(.1,.06,.05),-.62,.08,False);disc(s*.27,2.42,.13,c.g,-.7,.06,False)
        for i in range(3):orn("flame",.27,2.45,14+20*i,.75-.12*i,c.g,-.52+.05*i,s)
        for i in range(3):orn("petal",.12+.14*i,3.02,18+28*i,.42,T(.82,.12,.1),.1,s)  # a kerchief of red flowers
    way(((0,2.05),(.05,2.15),(0,2.27)),.07,T(.1,.06,.05),.3,-.66);[line([(x,1.76),(x,1.98)],.018,T(.1,.06,.05),-.5) for x in(-.18,-.06,.06,.18)]
    for z in(1.4,1.2,-1.5,-1.75):ring(0,z,.19,.06,c.G,y=0)
    way(((0,-3.6),(.05,-3.9),(-.12,-4.2)),.12,c.H,.8,0,1,8,lambda t:1-t)

def ear(x,z,a,L,m,y=0,s=1):
    """an ear of wheat"""
    r=math.radians(a);u,v=math.sin(r),math.cos(r);line([(s*x,z),(s*(x+u*L),z+v*L)],.025,m,y)
    for i in range(5):
        p=.42+.12*i
        for d in(-28,28):orn("petal",x+u*L*p,z+v*L*p,a+d,L*.26,m,y-.04,s)
    orn("petal",x+u*L,z+v*L,a,L*.3,m,y-.04,s)

def noon(c):
    pole(c,-3.4,2.6);wh=T(*WHEAT)
    A=((.0,2.5),(1.75,3.35),(2.9,1.1));way(A,.42,c.M,.3,0,1,24,lambda t:min(1,t*8+.35)*(1-t)**.55)
    thread(((.3,2.5),(1.65,3.0),(2.6,1.5)),.04,c.g,-.2);thread(((.35,2.72),(1.7,3.35),(2.7,1.75)),.03,wh,-.2)
    disc(0,2.5,.5,c.G,-.1,.18);disc(0,2.5,.36,Gl((1,.86,.42)),-.24,.12)
    for i in range(12):orn("ray",.5*sin(30*i),2.5+.5*cos(30*i),30*i,.42 if i%2 else .62,c.G,.05)  # the sun at its highest
    for a,L in((-150,1.35),(-128,1.5),(-106,1.35)):ear(.1,2.2,-a,L,wh,.1,-1)
    for s in(1,-1):way(((0,1.7),(s*.42,1.3),(s*.2,.4)),.08,T(.95,.95,.9),.4,0,1,12,lambda t:.4+.6*(1-t))
    for z in(1.75,1.55,-1.6,-1.85):ring(0,z,.17,.05,c.G,y=0)
    orn("flame",0,-3.35,180,.6,c.G)

def sedna(c):
    pole(c,-3.8,1.7,.095);iv=T(*IVORY)
    N=22;path([(.04*math.sin(i),1.55+2.75*i/N) for i in range(N+1)],[.3*min(1,(1-i/N)/.55)**.75 for i in range(N+1)],iv,.55)  # a tusk
    for i in range(4):
        z=2.0+.42*i
        for s in(1,-1):way(((s*.18,z+.3),(s*.55,z+.12),(s*(.62-.06*i),z-.28)),.1,iv,.5,0,1,10,lambda t:(1-t)**.6)
    line([(0,1.9),(0,3.7)],.045,c.g,-.22);[ring(0,z,.09,.025,c.M,y=-.26) for z in(2.1,2.6,3.1)]
    for s in(1,-1):  # a whale's tail for a guard
        way(((0,1.15),(s*.75,1.75),(s*1.5,1.6)),.34,c.M,.55,.02,1,18,lambda t:min(1,.45+t*1.5)*(1-t)**.5);way(((0,1.2),(s*.6,1.35),(s*1.05,1.2)),.16,c.M,.55,.02,1,12,lambda t:(1-t)**.5);thread(((s*.12,1.3),(s*.75,1.78),(s*1.3,1.63)),.03,c.g,-.24)
    disc(0,1.28,.2,c.G,-.3,.12)
    for s,L in((1,1.5),(-1,1.15)):way(((0,.75),(s*.55,.1),(s*.22,.75-L*1.1)),.055,iv,.6,0,1,14,lambda t:.6);disc(s*.22,.75-L*1.1,.1,c.G,-.05,.1)
    for z in(.85,.65,-1.7,-1.95):ring(0,z,.18,.055,c.G,y=0)
    way(((0,-3.7),(0,-3.95),(0,-4.25)),.12,iv,.8,0,1,8,lambda t:1-t)

def cunei(x,z,k,m,y,d):
    """one sign pressed by a reed: a thin stroke that starts thick"""
    a=(0,90,45)[d%3];u,v=cos(a),-sin(a);sweep([(x,z),(x+u*k*.3,z+v*k*.3),(x+u*k,z+v*k)],[k*.17,k*.1,k*.03],m,.3,y,False)

def destinies(c):
    gd=T(*GOLD);clay=T(.8,.6,.4);rnd=random.Random(11)
    for s in(1,-1):
        q=lambda P,m,y,l=True:quad([(s*x,z) for x,z in P],m,y,.14,l)
        q([(0,-1.2),(1.6,-1.0),(1.75,.2),(1.6,1.35),(0,1.55)],c.M,-.05);q([(.12,-1.02),(1.42,-.85),(1.55,.2),(1.42,1.17),(.12,1.35)],clay,-.3)
        for r in range(6):
            for k in range(5):
                if rnd.random()<.88:cunei(s*(.32+.23*k) if s>0 else -(.32+.23*k)-.1,1.08-.36*r,.2,c.g if rnd.random()<.42 else T(.35,.2,.12),-.46,rnd.randrange(3))
        for i in range(5):quill(1.5,.95-.38*i,62+16*i,1.35-.13*i,c.M if i%2 else gd,T(1,.85,.4),.1+.02*i,.15,.12) if s>0 else sweep([(-1.5,.95-.38*i)]*1+[(-1.5-(1.35-.13*i)*t*math.sin(math.radians(62+16*i)),.95-.38*i+(1.35-.13*i)*t*math.cos(math.radians(62+16*i))) for t in(.25,.6,1)],[.08,.17,.17,0],c.M if i%2 else gd,.3,.1+.02*i)
    path([(0,-1.35),(0,1.2),(0,1.75)],[.13,.13,.05],gd,.7,-.32)
    disc(0,1.95,.36,gd,-.25,.14);[orn("ray",0,1.95,45*i,.62,c.g if i%2 else T(1,.9,.6),-.36) for i in range(8)]  # the eight-pointed star

def hundred(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(13),s*1.45,.4,s];fist(c,c.M,c.G,None,s)
        for i,(a,L) in enumerate(((-64,1.0),(-38,1.2),(38,1.2),(64,1.0))):  # smaller stone hands grow from the wrist
            r=math.radians(a);u,v=math.sin(r),math.cos(r);x0,z0=.42*(1 if a>0 else -1),-1.0+.12*(i%3)
            X,Z=x0+u*L*.75,z0+v*L*.75;path([(x0,z0),(x0+u*L*.4,z0+v*L*.4),(X,Z)],[.17,.13,.14],c.M,.9,.05)
            for f in range(4):
                b=math.radians(a-26+17*f);path([(X,Z),(X+math.sin(b)*.2,Z+math.cos(b)*.2),(X+math.sin(b)*.4,Z+math.cos(b)*.4)],[.09,.07,.03],c.G if f%2 else c.M,.9,0)
        for z in(-1.65,-1.2):path([(-.55,z),(0,z-.04),(.55,z)],[.07,.08,.07],c.G,1.1,-.1)
        disc(0,.5,.3,c.G,-.42,.1);eye(0,.5,.24,c.g,1,0,-.55,(1,1,1))
        for q in(1,-1):line([(q*.3,-1.0),(q*.16,-.6),(q*.3,-.25)],.03,c.g,-.42)
    TF[:]=[1,0,0,0,1]

def doji(c):
    # Clean on purpose: one long quiet blade, a line of red along the edge, and the horns of the demon it beheaded.
    P,W=curve(5.6,.235,1.05,.16,0,30);path(P,W,c.M,.42)
    line([(x+.1+.045*math.sin(i*.8),z) for i,(x,z) in enumerate(P[1:-3])],.04,c.g,-.14);line([(x-.1,z) for x,z in P[1:-9]],.022,T(.35,.38,.5),-.16)
    for s in(1,-1):way(((s*.16,.02),(s*1.05,.05),(s*.82,.95)),.15,T(*IVORY),.75,-.02,1,16,lambda t:(1-t)**.6);path([(s*.2,-.02),(s*.36,.05)],[.17,.14],c.G,.8,-.06)
    disc(0,0,.4,T(.16,.05,.08),-.12,.2);ring(0,0,.4,.05,c.G,y=-.2);maple(0,-.04,.5,Gl((1,.2,.14)),0,-.42)
    path([(0,.1),(.0,.42)],[.2,.17],c.G,.6,-.05)
    hold(c,-2.35,-.3,.125);disc(0,-2.42,.16,c.G,-.1,.25)
    for s,L in((1,1.15),(-1,.85)):way(((0,-2.4),(s*.6,-2.6),(s*.3,-2.45-L)),.05,T(.85,.1,.1),.6,.02,1,14,lambda t:.6);maple(s*.3,-2.55-L,.24,T(.92,.13,.1),180,-.05)

D.update({
"dyrnwyn":(dyrnwyn,"Dyrnwyn","Sword",1,"Wales","Drawn by a worthy hand it bursts into flame, from the hilt to the point.",STEEL,GOLD,(.12,.2,.4),(.4,.72,1),"flame",()),
"stymph":(stymph,"Stymphalian Bow","Bow",2,"Greece","The birds of the lake had bronze feathers and shot them like arrows. Now you do.",(.72,.4,.15),GOLD,(.25,.12,.1),(1,.72,.3),"feather",()),
"serket":(serket,"Serket's Stings","Daggers",3,"Egypt","The scorpion goddess can stop a throat or let it breathe again. Pincers first, then the tail.",SHELL,GOLD,(.12,.08,.16),(.78,.35,1),"claw",("firebird",)),
"yuki":(yuki,"Yuki-onna's Breath","Katana",3,"Japan","The snow woman breathes once on a sleeping traveller, and the night is quiet.",(.82,.92,1),STEEL,(.2,.3,.55),(.55,.88,1),"crystal",("dyrnwyn",)),
"vasilisa":(vasilisa,"Vasilisa's Lantern","Staff",4,"Russia","She carried fire home from the witch's fence in a skull, and its eyes burned everyone who had been cruel.",IVORY,(.75,.5,.2),(.5,.42,.36),(.7,1,.25),"flame",("dyrnwyn","stymph")),
"noon":(noon,"Lady Midday","Scythe",5,"Poland","She walks the wheat when the sun stands highest and asks questions. Wrong answers cost a head.",(.98,.93,.8),GOLD,(.5,.33,.16),(1,.78,.2),"ray",("sickle","vasilisa")),
"sedna":(sedna,"Sedna's Harpoon","Spear",6,"The Arctic","Her fingers became the seals and the whales. When she is angry she keeps them all below.",(.1,.2,.4),(.7,.85,.88),(.35,.24,.2),(.5,.95,1),"wave",("pike","yuki")),
"destinies":(destinies,"Tablet of Destinies","Book",7,"Mesopotamia","Whoever holds the tablet writes what will happen, and it does.",LAP,GOLD,(.3,.2,.12),(1,.76,.25),"ray",("baize","noon")),
"hundred":(hundred,"The Hundred-Handed","Gauntlets",9,"Greece","Three brothers with a hundred arms each threw three hundred rocks at once and buried the Titans.",(.42,.4,.5),GOLD,(.2,.16,.2),(1,.55,.3),"claw",("destinies","hfist")),
"doji":(doji,"Dojigiri, Oni-Cutter","Katana",10,"Japan","It took the head of the demon king of Mount Oe in one cut. The head bit back.",(.9,.92,.97),GOLD,(.3,.05,.08),(1,.16,.2),"leaf",("tengu","sedna","hundred")),
})
