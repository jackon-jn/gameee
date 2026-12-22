"""The 10 weapons of the Quetzalcoatl tree, drawn like the first three trees. x across, z along the blade, y depth."""
from designs3 import *

JADE=(.08,.62,.42);TEAL=(.05,.5,.58);PINK=(1,.36,.55);COPPER=(.86,.42,.22);OAK=(.36,.62,.16);ANTLER=(.9,.8,.62)

def coin(x,z,r,y=-.5):
    """an old round coin with a square hole"""
    disc(x,z,r,T(*GOLD),y,.09);h=r*.34;quad([(x-h,z-h),(x+h,z-h),(x+h,z+h),(x-h,z+h)],T(.12,.1,.2),y-.07,.03,False)

def lantern(x,z,k,m,g,y=-.2):
    """a small ghost lantern on its ring"""
    ring(x,z+k*1.05,k*.2,k*.07,m,y=y);path([(x,z+k*.9),(x,z+k*.72),(x,z+k*.6)],[k*.1,k*.42,k*.5],m,.9,y)
    path([(x,z+k*.6),(x,z),(x,z-k*.5)],[k*.36,k*.44,k*.34],Gl(g),.8,y);path([(x,z-k*.5),(x,z-k*.62)],[k*.48,k*.4],m,.9,y)
    for q in(-1,0,1):line([(x+q*k*.4,z+k*.55),(x+q*k*.46,z),(x+q*k*.38,z-k*.5)],k*.05,m,y-k*.42)

def serp(x,z,a,k,m,trim,g,y=0,s=1,low=None):
    """a serpent's head seen from the side, looking along a (degrees from up, to the right)"""
    a=math.radians(a);ux,uz=math.sin(a),math.cos(a);nx,nz=-uz,ux
    f=lambda P:[(s*(x+k*(u*ux+v*nx)),z+k*(u*uz+v*nz)) for u,v in P]
    def cv(p,q,r,w,mm,yy,fn,N=14):path(f(bez(p,q,r,N)),[k*w*fn(i/N) for i in range(N+1)],mm,.7,y+yy)
    cv((-.25,-.12),(.35,-.42),(.98,-.3),.15,low or m,.04,lambda t:(1-t)**.45*.9+.1)  # lower jaw
    cv((-.45,.02),(.25,.34),(1.12,.1),.27,m,0,lambda t:min(1,.55+t*1.6)*(1-t**3)**.6)  # skull and snout
    cv((.98,.16),(1.22,.34),(1.02,.46),.07,trim,-.05,lambda t:1-t*.8,8)  # the curl of its nose
    cv((.02,.28),(.3,.46),(.6,.26),.07,trim,-.12,lambda t:math.sin(math.pi*(t*.9+.05)),10)  # brow
    for u,l in((.88,.26),(.62,.16)):cv((u,-.02),(u+.02,-l*.6),(u-.07,-l),.05,T(*IVORY),-.1,lambda t:1-t,6)
    px=f([(.34,.18)])[0];disc(px[0],px[1],k*.085,g,y-.36,.05,False)

def dokkae(c):
    pole(c,-3.0,.7,.12);blue=c.g;N=20
    path([(0,.45+2.75*i/N) for i in range(N+1)],[.26+.46*swell(i/N,.74,.1,.8) for i in range(N+1)],c.M,1.0)
    for j,z in enumerate((1.2,1.72,2.24,2.76)):
        for x in((-.4,0,.4) if j%2 else(-.22,.22)):disc(x*(.8+.14*j),z,.14,c.G,-.62,.16);disc(x*(.8+.14*j)-.03,z+.03,.06,T(1,.9,.55),-.76,.05,False)
        for s in(1,-1):disc(s*(.5+.06*j),z+.2,.12,c.G,-.1,.3)
    for s in(1,-1):
        for i in range(3):orn("flame",.42,1.2+.62*i,34+8*i,1.15-.12*i,blue,.3,s)
    orn("flame",0,3.05,0,1.0,blue,.1);path([(-.34,.72),(0,.68),(.34,.72)],[.1,.11,.1],c.G,1.05)
    thread(((.12,.55),(.75,.4),(.62,-.35)),.035,T(.85,.12,.12),-.3)
    for i,(x,z) in enumerate(((.58,-.05),(.72,-.4),(.5,-.62))):coin(x,z,.21,-.3-.06*i)
    disc(0,-3.05,.2,c.G,-.1,.2)

def carn(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(23),s*.95,-.1,s]
        P,W=curve(2.5,.3,.18,.55,z0=.15,f=lambda t:.8+.3*math.sin(math.pi*t));path(P,W,c.M,.3)
        line([(p[0],p[1]) for p in P[2:-4]],.055,T(.1,.08,.2),-.17);line([(p[0]+w*.62,p[1]) for p,w in zip(P[1:-3],W[1:-3])],.03,c.g,-.18)
        for i in range(3):orn("ink",.18,.35+.5*i,30+6*i,.75-.1*i,T(.13,.1,.26),.12,-1)  # shadow comes off its back
        for q in(1,-1):way(((0,.08),(q*.5,.02),(q*.72,.38)),.13,T(*IVORY),.75,-.04,1,12,lambda t:1-.6*t);disc(q*.7,.42,.09,c.G,-.2,.2)
        disc(0,.08,.2,c.G,-.3,.15);gem(0,.08,.11,c.g,1.2,-.46)
        path(bez((0,-.1),(.05,-.7),(0,-1.25),10),[.12,.13,.14,.15,.15,.14,.13,.13,.14,.16,.13],T(*IVORY),.95)
        for z in(-.35,-.65,-.95):ring(.02,z,.15,.035,c.G,y=0)
        disc(0,-1.35,.17,c.G,-.1,.25)
    TF[:]=[1,0,0,0,1]

def grendel(c):
    for s in(1,-1):
        TF[:]=[1,math.radians(13),s*1.45,.4,s];fist(c,c.H,c.M,None,s)
        for i in range(4):  # each finger ends in a long hooked nail
            x=-.42+.28*i;way(((x,1.35),(x*1.35-.12,2.15),(x*1.1+.22,2.75-.12*abs(i-1.5))),.15,c.G,.8,-.1,1,14,lambda t:(1-t)**.65)
            thread(((x-.03,1.5),(x*1.3-.14,2.1),(x*1.1+.1,2.5)),.025,c.g,-.42)
        way(((-.72,.9),(-1.15,1.3),(-.8,1.75)),.14,c.G,.8,0,1,12,lambda t:(1-t)**.65)
        for i in range(4):way(((-.4+.27*i,.85-.55*(i%2)*.4),(-.38+.27*i,.4),(-.4+.27*i,-.02)),.17,c.M,.6,-.36-.02*i,1,10,lambda t:math.sin(math.pi*(t*.8+.15))**.6)
        for q in(1,-1):
            for i in range(4):orn("petal",.34,-.55-.32*i,128+6*i,.72-.05*i,T(.2,.32,.16),.12+.04*i,q)  # wet fur and weed
        for z in(-1.72,-.35):path([(-.5,z),(0,z-.05),(.5,z)],[.07,.08,.07],T(.45,.36,.2),1.05,-.1)
        disc(0,.45,.17,c.g,-.6,.05,False)
    TF[:]=[1,0,0,0,1]

def antler(x,z,L,m,s=1,q=1,y=0,g=None):
    """one antler growing out and up (q -1: down), three tines"""
    B=[(s*(x+L*u),z+q*L*v) for u,v in bez((0,0),(.62,.1),(.42,1),18)];path(B,[L*.075*(1-i/19)**.6+.015 for i in range(19)],m,.9,y)
    for i,(u,v) in((4,(.3,.3)),(8,(.3,.32)),(12,(.24,.26))):
        X,Z=B[i];way(((X,Z),(X+s*L*u*.8,Z+q*L*v*.3),(X+s*L*u,Z+q*L*v)),L*.055,m,.9,y+.02,1,10,lambda t:(1-t)**.6)
        if g:orn("ray",*((X+s*L*u*1.05,Z+q*L*v*1.12)),0,.2,g,y-.1);disc(X+s*L*u*1.05,Z+q*L*v*1.12,.06,g,y-.12,.05,False)

def stag(c):
    an=T(*ANTLER)
    for q in(1,-1):
        P=[(x,q*z) for x,z in bez((.45,.2),(1.45,1.45),(-.35,2.95),22)];path(P,[.19*(1-.6*i/22) for i in range(23)],an,.9)
        for i,L in((4,.95),(8,1.0),(12,.85),(16,.6)):  # tines, and a star caught on each
            x,z=P[i];X,Z=x+L*.62,z+q*L*.78;way(((x,z),(x+L*.62,z+q*L*.12),(X,Z)),.12,an,.9,.02,1,12,lambda t:(1-t)**.55)
            for a in range(0,360,90):orn("ray",X,Z+q*.06,a,.26,c.g,-.12)
            disc(X,Z+q*.06,.08,Gl((1,1,1)),-.18,.05,False)
        thread(((.55,q*.35),(1.3,q*1.4),(-.1,q*2.6)),.03,c.G,-.42)
        disc(P[-1][0],P[-1][1],.11,c.G,-.1,.15);sweep([P[-1],(-1.35,0)],[.02,.02],T(.85,.95,1),.9,0,False)
    rod(-.55,.55,.15,c.H,.45)
    for z in(.5,-.5):ring(.45,z,.17,.05,c.G,y=0)
    sweep([(-1.35,0),(2.2,0)],[.045,.045],T(*IVORY),.9,-.2);gem(2.3,0,.16,c.g,1.5,-.2)
    for k in(.18,-.18):sweep([(-.8,0),(-1.3,k*1.7)],[.09,.03],T(.92,.95,1),.4,-.2)

def oakfell(c):
    pole(c,-3.2,2.9,.12);lf=T(*OAK);lf2=T(.72,.68,.16)
    way(((.1,2.0),(.8,2.05),(1.35,2.05)),.42,c.M,.55,0,1,14,lambda t:.7+.8*t*t)  # the cheek of the axe
    way(((1.0,3.55),(2.3,2.1),(.85,.35)),.3,T(1,.72,.45),.4,-.04,1,24,lambda t:math.sin(math.pi*(t*.97+.015))**.45)
    thread(((1.12,3.1),(1.85,2.1),(1.02,.85)),.045,c.g,-.26);spiral(.72,2.05,.24,c.G,1,-.4,.045,1.6)
    way(((-.1,2.0),(-.6,2.15),(-.95,1.75)),.3,c.M,.6,0,1,12,lambda t:1-.55*t)
    disc(0,2.05,.34,c.G,-.35,.2);coin(0,2.05,.25,-.55)  # a goblin's coin holds the head
    for x,z,a,L in((-.15,2.75,-28,1.0),(-.3,2.5,-62,.85),(.2,2.8,20,.95),(-.2,1.45,-120,.8)):orn("leaf",abs(x),z,abs(a),L,lf if L<.96 else lf2,.05,1 if x>0 else -1)
    for s,z in((1,-.55),(-1,-.95)):orn("leaf",.08,z,70,.5,lf,-.1,s)
    for x in(-.32,-.5):path([(x,1.2),(x,1.08),(x,.9)],[.1,.12,.04],T(.75,.5,.2),.9,-.2);path([(x,1.24),(x,1.16)],[.08,.13],T(.4,.25,.1),1,-.2)  # acorns
    for z in(1.45,1.25,-1.9,-2.15):ring(0,z,.2,.06,c.M,y=0)
    path([(0,2.9),(0,3.1),(0,3.3)],[.17,.13,0],c.G,.8);disc(0,-3.25,.2,c.M,-.1,.2)

def ankou(c):
    pole(c,-3.5,2.7,.1);bn=T(*BONE)
    A=((-.35,2.45),(1.75,3.6),(3.0,1.0));way(A,.42,c.M,.35,0,1,24,lambda t:min(1,t*6+.45)*(1-t)**.55)
    thread(((.2,2.5),(1.6,3.15),(2.65,1.5)),.045,c.g,-.22)
    for i in range(6):  # a rib along its back for every soul of the year
        t=.1+.12*i;x=(1-t)**2*-.35+2*t*(1-t)*1.75+t*t*3;z=(1-t)**2*2.45+2*t*(1-t)*3.6+t*t;way(((x,z+.25),(x+.1,z+.62),(x+.42,z+.72-.05*i)),.08,bn,.6,.06,1,8,lambda t:(1-t)**.6)
    path([(-.42,2.35),(0,2.5),(.42,2.4)],[.2,.26,.18],T(*COPPER),.95,-.05);disc(0,2.45,.2,c.G,-.6,.1);disc(0,2.45,.1,c.g,-.68,.05,False)
    orn("leaf",.1,2.7,24,.75,T(.62,.46,.16),.1,-1);orn("leaf",.12,2.2,125,.6,T(.62,.46,.16),.1,-1)
    way(((-.1,2.1),(-.75,2.2),(-.82,1.72)),.07,c.M,.7,0,1,10,lambda t:1);lantern(-.82,1.05,.52,T(.14,.12,.2),(.5,1,.8))
    way(((.08,1.35),(.55,1.35),(.6,1.0)),.055,c.M,.7,0,1,10,lambda t:1);lantern(.6,.5,.36,T(.14,.12,.2),(.5,1,.8))
    for z in(1.55,1.3,-1.6,-1.85):ring(0,z,.17,.05,c.G,y=0)
    R=.36;ring(0,-3.75,R,.07,c.H,y=0)  # a wheel of his cart
    for a in range(0,180,45):line([(-R*cos(a),-3.75-R*sin(a)),(R*cos(a),-3.75+R*sin(a))],.03,c.H,0)
    disc(0,-3.75,.1,c.G,-.15,.1)

def naga(c):
    pole(c,-3.7,1.2,.09)
    for s in(1,-1):  # two naga wind up the staff and hold the fire between them
        P=[(s*.34*math.sin(i*.42)*(1 if i<22 else 1+(i-22)*.24),-1.2+.125*i) for i in range(27)]
        path(P,[.06+.09*min(1,i/10) for i in range(27)],c.M if s>0 else T(.75,.12,.3),.9,-.1*s)
        X,Z=P[-1];x0=abs(X)
        way(((X,Z),(s*1.25,2.35),(s*.92,3.1)),.17,c.M if s>0 else T(.75,.12,.3),.9,0,1,16,lambda t:1-.15*t)
        thread(((X,Z),(s*1.12,2.35),(s*.8,3.05)),.035,c.G,-.32)
        serp(.95,3.12,-58,.62,c.M if s>0 else T(.75,.12,.3),c.G,c.g,-.05,s)
        for i in range(4):orn("flame",1.05+.03*i,3.35-.3*i,18+22*i,.95-.13*i,c.G,.12+.04*i,s)  # crest
        antler(.75,1.35,.85,T(*ANTLER),s,1,.2)
    disc(0,2.45,.5,Gl((1,.25,.3)),-.1,.35,False);disc(0,2.45,.34,Gl((1,.62,.5)),-.35,.2,False);disc(-.06,2.52,.16,Gl((1,.95,.85)),-.5,.1,False)
    for a in range(0,360,60):orn("flame",.44*sin(a),2.45+.44*cos(a),a+20,.5,Gl((1,.3,.4)),.1)
    for i in range(3):coin(0,.95-.36*i,.17,-.45)
    for z in(1.3,-1.5,-1.75):ring(0,z,.18,.055,c.G,y=0)
    way(((0,-3.6),(.12,-3.9),(-.15,-4.2)),.1,c.M,.8,0,1,8,lambda t:1-t)

def calibur(c):
    P,W=curve(4.9,.46,0,.22,f=lambda t:1-.16*math.sin(math.pi*t));path(P,W,c.M,.28)
    path([(0,.2),(0,1.4),(0,3.3),(0,3.9)],[.15,.13,.09,0],T(.35,.6,.9),.36,-.02)
    for s in(1,-1):
        line([(s*w*.78,p[1]) for p,w in zip(P[1:-2],W[1:-2])],.03,T(1,1,1),-.17)
        thread(((.06,.45),(.42,1.5),(.05,2.5)),.04,c.g,-.2,s);thread(((.05,2.5),(.3,3.2),(0,4.0)),.03,c.g,-.2,s)  # the lake still runs on it
        way(((0,-.05),(.85,-.45),(1.2,.35)),.2,c.G,.85,0,s,18,lambda t:1-.25*t)  # two gold serpents are the guard
        for i in range(5):disc(s*(.3+.17*i),-.15-.03*i+.02*i*i,.05,T(1,.9,.5),-.5,.05,False)
        serp(1.16,.42,18,.62,c.G,T(1,.86,.4),Gl((.6,.95,1)),-.08,s)
        orn("flame",1.42,1.02,30,.7,Gl((1,.55,.12)),.05,s)
        way(((.5,-.4),(.62,-.95),(.2,-1.15)),.1,T(.16,.24,.2),.8,.05,s,12,lambda t:(1-t)**.6)  # a claw of the marsh under each
    disc(0,-.02,.36,c.G,-.35,.2);gem(0,-.02,.22,c.g,1.3,-.6)
    hold(c,-2.1,-.35,.15,T(*IVORY));disc(0,-2.25,.27,c.G,-.1,.3);disc(0,-2.25,.14,c.g,-.32,.08,False)

def gungnir(c):
    pole(c,-3.6,2.2,.1)
    N=22;path([(0,2.15+2.75*i/N) for i in range(N+1)],[.12+.42*math.sin(math.pi*min(1,(i/N)*.78+.22))**1.4*(1 if i<N else 0) for i in range(N+1)],c.M,.4)
    line([(0,2.6),(0,4.3)],.05,c.g,-.26)
    for i,z in enumerate((2.75,3.15,3.55)):  # runes
        q=1 if i%2 else -1;line([(0,z),(q*.2,z+.17)],.035,c.g,-.27);line([(0,z+.16),(-q*.17,z+.02)],.035,c.g,-.27)
    for s in(1,-1):
        spread(.12,2.15,1.55,s,[T(.14,.13,.22),T(.24,.24,.38)],T(.5,.6,.8),7,32,122,.18,.14)  # Huginn and Muninn
        way(((.1,2.05),(.42,2.5),(.8,2.42)),.17,T(.12,.11,.19),.8,-.12,s,12,lambda t:1-.45*t);way(((.76,2.44),(.98,2.44),(1.1,2.26)),.075,c.G,.7,-.16,s,8,lambda t:1-t);disc(s*.66,2.5,.045,c.g,-.42,.05,False)
        antler(.1,1.35,.8,T(*ANTLER),s,-1,.1)
    disc(0,2.1,.27,c.G,-.35,.15);disc(0,2.1,.14,c.g,-.46,.06,False)
    lantern(0,-3.95,.3,T(.2,.2,.3),(.5,.85,1),0)
    for z in(1.65,1.4,.9,-1.7,-1.95):ring(0,z,.18,.055,c.G,y=0)

def quetz(c):
    pole(c,-3.9,1.0,.1);gr=T(*JADE);tl=T(*TEAL);lt=T(.3,.85,.55);pk=T(*PINK);sh=T(.85,1,.8)
    P=[(.36*math.sin(i*.4)*min(1,i/6),-2.6+.13*i) for i in range(31)];path(P,[.05+.13*min(1,i/14) for i in range(31)],gr,.95,-.1)
    for i in range(6,30,3):orn("petal",abs(P[i][0]),P[i][1],60,.4,pk if i%2 else lt,-.05,1 if P[i][0]>0 else -1)  # it is feathered all the way up
    X,Z=P[-1];B=[(X,Z),*bez((X,Z),(-1.45,2.15),(-.35,3.0),18)[1:]];path(B,[.19+.09*i/18 for i in range(19)],gr,.95,0)
    line([(x+.1,z-.02) for x,z in B[1:-2]],.05,T(1,.85,.4),-.42)
    for i in range(9):  # the crown: long quetzal feathers streaming back
        a=-112+17*i;L=2.0-.09*abs(i-4);quill(-.32,3.02,a,L,(gr,tl,lt)[i%3],sh,.28+.03*(i%3),.13,.14 if i>4 else -.14)
    for i in range(7):quill(-.3,3.0,-96+19*i,1.05,pk if i%2 else T(1,.62,.2),T(1,.9,.7),.12+.02*(i%2),.15,0)
    serp(-.18,2.98,74,1.35,gr,c.G,Gl((1,.85,.25)),-.25,1,T(.9,.95,.8))
    for i in range(5):disc(-.5+.02*i,2.6+.17*i,.1,c.G,-.5,.1)
    disc(1.62,2.55,.3,Gl((1,.3,.4)),-.2,.25,False);disc(1.62,2.55,.17,Gl((1,.85,.7)),-.42,.1,False)  # the river's fire under its jaws
    disc(0,1.05,.42,T(.95,.75,.25),-.3,.15);disc(0,1.05,.29,T(*TUR),-.42,.08);ring(0,1.05,.35,.04,c.g,y=-.42);disc(0,1.05,.1,c.g,-.5,.05,False)
    for s in(1,-1):
        spread(.2,.95,1.2,s,[gr,tl,lt],sh,5,58,128,.2,.15)
        way(((.1,.72),(.55,.55),(.62,.95)),.09,c.G,.8,-.1,s,12,lambda t:1-.6*t)  # the lake king's gold
    for z in(.55,-2.75,-3.0):ring(0,z,.19,.06,c.G,y=0)
    for s in(1,0,-1):quill(0,-3.8,180+24*s,.8,pk if s==0 else gr,sh,.05*abs(s),.17,0)

D.update({
"dokkae":(dokkae,"Dokkaebi Club","Warhammer",1,"Korea","Goblins strike the ground with it. Gold falls out, or somebody else's supper.",(.32,.24,.3),GOLD,(.3,.17,.12),(.3,.6,1),"flame",()),
"carn":(carn,"Carnwennan","Daggers",2,"Wales","Little White-Hilt, Arthur's knife. It hid him in its shadow and cut a witch in two.",(.72,.76,.9),GOLD,IVORY,(.62,.5,1),"wind",()),
"grendel":(grendel,"Grendel's Claws","Gauntlets",3,"England (Old English)","No sword could bite him, so his arm was torn off at the shoulder. The claws kept their grip.",(.2,.34,.26),(.82,.8,.6),(.13,.2,.16),(.55,1,.45),"claw",()),
"stag":(stag,"The Wonder Stag","Bow",3,"Hungary","Two brothers hunted it for days. It carried the stars in its antlers and led them home.",ANTLER,GOLD,(.4,.2,.12),(.65,.85,1),"star",()),
"oakfell":(oakfell,"Oak-Feller","Axe",4,"Finland","An oak hid the sun. A man of copper, tall as a thumb, came out of the sea and felled it in three blows.",COPPER,GOLD,(.38,.22,.12),(1,.8,.3),"leaf",("dokkae",)),
"ankou":(ankou,"The Ankou's Harvest","Scythe",5,"Brittany","The last to die in the year drives the cart of the dead through the next.",(.42,.46,.56),(.75,.72,.6),(.2,.16,.2),(.45,1,.8),"flame",("oakfell",)),
"naga":(naga,"Naga Fire","Staff",6,"Laos and Thailand","Each autumn red globes of fire rise from the Mekong. The river's naga breathes them out.",(.08,.45,.4),GOLD,(.3,.1,.16),(1,.3,.4),"flame",("dokkae","stag")),
"calibur":(calibur,"Excalibur","Sword",8,"Britain","Two serpents of gold are on its hilt, and when it is drawn fire runs from their jaws.",(.86,.92,1),GOLD,IVORY,(.4,.8,1),"wave",("carn","grendel")),
"gungnir":(gungnir,"Gungnir","Spear",9,"Iceland (Norse)","It never misses. Behind it comes the Wild Hunt, and an eight-legged horse.",(.74,.8,.95),GOLD,(.16,.15,.26),(.5,.7,1),"wind",("stag","ankou")),
"quetz":(quetz,"Quetzalcoatl, Feathered Serpent","Staff",10,"Mexico (Mexica)","He went down among the dead for the bones of the first people, and came back as the morning star.",JADE,GOLD,(.3,.16,.12),(.25,1,.65),"wind",("naga","calibur","gungnir")),
})
