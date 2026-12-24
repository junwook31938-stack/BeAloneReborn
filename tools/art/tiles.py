from ink import *
import sys
from multiprocessing import Pool
A=OUT
def hexa(R): return curve([(512+R*math.sin(math.radians(60*i)),512-R*math.cos(math.radians(60*i)),1) for i in range(6)])
def mix(a,b,t):
    f=lambda c:[int(c[i:i+2],16) for i in(1,3,5)]; return tuple(round(x*(1-t)+y*t) for x,y in zip(f(a),f(b)))
def blob(r,x,y,rx,ry,n=9,j=.22,rot=0):
    p=[]
    for i in range(n):
        t=2*math.pi*i/n; k=1+r.uniform(-j,j); px,py=math.cos(t)*rx*k,math.sin(t)*ry*k; p.append((x+px*math.cos(rot)-py*math.sin(rot),y+px*math.sin(rot)+py*math.cos(rot)))
    return curve(p)
def ground(p,base,lo,hi,n=9):
    r=p.rnd; p.fill(hexa(452),base); p.c.save(); p.c.clipPath(hexa(452),True)
    for i in range(n):
        c=r.choice([lo,hi]); q=blob(r,r.uniform(120,900),r.uniform(120,900),r.uniform(80,210),r.uniform(50,130),10,.3)
        p.fill(q,c,r.randint(60,110),blur=9); e=p._p(c,70,Style=skia.Paint.kStroke_Style,StrokeWidth=5,MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle,2)); p.c.drawPath(q,e)
def spots(r,n,rmin,rmax,gap,ok=lambda x,y:True):
    o=[]
    for _ in range(900):
        if len(o)>=n: break
        a,d=r.uniform(0,6.283),r.uniform(rmin,rmax); x,y=512+math.cos(a)*d,512+math.sin(a)*d
        if ok(x,y) and all(math.hypot(x-u,y-v)>gap for u,v in o): o.append((x,y))
    return sorted(o,key=lambda q:q[1])
def tuft(p,x,y,c,s=1,n=5):
    for i in range(n):
        t=(i-(n-1)/2)/n; p.tick(x+t*26*s,y,t*46*s,-(40-abs(t)*34)*s*p.rnd.uniform(.8,1.2),9*s,c,235)
def flower(p,x,y,c):
    for a in range(5): p.fill(oval(x+8*math.cos(a*1.257),y+8*math.sin(a*1.257),6),c)
    p.fill(oval(x,y,4),(232,170,40))
def rock(p,x,y,s,c='#b9bcc0'):
    p.fill(oval(x+4*s,y+20*s,46*s,14*s),(60,60,50),60,4)
    p.shape(curve([(x-44*s,y+18*s),(x-36*s,y-14*s),(x-8*s,y-32*s),(x+26*s,y-22*s),(x+44*s,y+6*s),(x+38*s,y+22*s)]),c,6,18*s); p.line([(x-4*s,y-28*s),(x+6*s,y-6*s),(x-2*s,y+10*s)],4,INK,150)
def pine(p,x,y,s,c):
    k=max(1.8,6*min(1,s)) if s<2 else 14
    p.fill(oval(x+8*s,y+4*s,52*s,15*s),(30,40,20),70,4); p.shape(box(x,y-10*s,16*s,34*s,3),'#7d5534',k*.8,6)
    for i,(w,t) in enumerate(((58,0),(47,-40),(34,-78))):
        yy=y-22*s+t*s; p.shape(curve([(x-w*s,yy+3*s,1),(x-w*.45*s,yy-34*s),(x,yy-72*s,1),(x+w*.45*s,yy-34*s),(x+w*s,yy+3*s,1),(x+w*.35*s,yy+10*s),(x-w*.35*s,yy+10*s)]),c,k,16*s)
def tree(p,x,y,s,c):
    r=p.rnd; p.fill(oval(x+8*s,y+4*s,54*s,16*s),(30,40,20),70,4); p.shape(curve([(x-10*s,y+4*s),(x-7*s,y-44*s),(x+8*s,y-44*s),(x+12*s,y+4*s)]),'#80583a',5,6)
    q=oval(x,y-80*s,46*s,38*s)
    for a in range(7): q=skia.Op(q,oval(x+math.cos(a*.9)*38*s,y-80*s+math.sin(a*.9)*28*s,r.uniform(19,25)*s),skia.PathOp.kUnion_PathOp)
    p.shape(q,c,6,26*s); 
    for dx,dy in((-22,-90),(8,-72),(-6,-56)): p.line([(x+dx*s,y+dy*s),(x+(dx+9)*s,y+(dy+7)*s),(x+(dx+19)*s,y+(dy)*s)],4,INK,110)
def plain(p):
    r=p.rnd; ground(p,'#c3d46a',(168,196,84),(222,228,132))
    for x,y in spots(r,9,230,405,95): tuft(p,x,y,r.choice([(104,142,52),(124,160,60)]),r.uniform(.9,1.3))
    for x,y in spots(r,r.randint(4,8),180,390,60): flower(p,x,y,r.choice([(255,250,235),(255,236,150),(244,190,196)]))
    for x,y in spots(r,3,80,300,120): tuft(p,x,y,(150,182,76),.7,3)
    if r.random()<.5: x,y=spots(r,1,300,370,1)[0]; rock(p,x,y,.7,'#c6c5b4')
def forest(p):
    r=p.rnd; ground(p,'#5d9145',(70,118,54),(122,168,84))
    for x,y in spots(r,7,120,380,90): tuft(p,x,y,(48,88,40),.9)
    if r.random()<.6: x,y=spots(r,1,250,340,1,lambda x,y:y>620)[0]; p.shape(box(x,y,12,26,4),'#f0e2c4',4,4); p.shape(curve([(x-20,y-10),(x,y-34),(x+20,y-10)]),'#c84a3a',5,6)
    for x,y in spots(r,15,262,410,84,lambda x,y:y>190): (pine if r.random()<.6 else tree)(p,x,y+30,r.uniform(1.05,1.35),r.choice(['#3f7440','#4c8544','#356848','#5c9448']))
# 언덕과 산은 옆에 있는 땅에 맞춰 두 가지 색으로 그린다: 초원 쪽(풀빛)과 황무지 쪽(흙빛)
GREEN=dict(base='#b9cd68',lo=(156,184,80),hi=(214,224,130),a='#9ab850',b='#7c9c42',shade=(66,84,34),pen=(78,98,40),tuft=(98,136,50),rock=('#b3ad95','#968f79'),stone='#c6c5b4')
DRY=dict(base='#d9b98a',lo=(196,160,112),hi=(236,212,170),a='#d3a873',b='#bd8d5a',shade=(92,58,34),pen=(120,78,42),tuft=(156,136,76),rock=('#b98a66','#9c6d4c'),stone='#c9ab8a')
def hill(p,C=GREEN):
    r=p.rnd; ground(p,C['base'],C['lo'],C['hi'])
    for x,y,w,h in sorted([(300+r.uniform(-30,30),330+r.uniform(-20,20),210,150),(680+r.uniform(-40,40),300+r.uniform(-20,30),240,180),(200,560+r.uniform(-20,40),150,96),(830,600+r.uniform(-40,40),150,104)]+([(520+r.uniform(-80,80),840,190,84)] if r.random()<.7 else []),key=lambda q:q[1]):
        q=curve([(x-w,y+14,1),(x-w*.62,y-h*.55),(x-w*.05,y-h),(x+w*.55,y-h*.6),(x+w,y+14,1),(x+w*.3,y+30),(x-w*.4,y+30)]); p.fill(q,C['shade'],70,8); p.shape(q,mix(C['a'],C['b'],r.random()),7,46)
        for i in range(4): u=r.uniform(-.45,.4); p.tick(x+u*w,y-h*(.75-abs(u)*.8),w*.12,h*.22,6,C['pen'],170)
        tuft(p,x+w*.3,y+18,C['tuft'],.9)
    for x,y in spots(r,5,140,380,100,lambda x,y:y>520): tuft(p,x,y,C['tuft'],.9)
def hill_dry(p): hill(p,DRY)
def mountain(p,C=GREEN):
    # 지나갈 수 없는 칸이라 가파른 바위산으로 가운데까지 채운다. 아래는 옆 땅과 같은 색이고 위는 맨바위다
    r=p.rnd; ground(p,C['base'],C['lo'],C['hi']); u=lambda v,d=26: v+r.uniform(-d,d)
    P=[(u(290),340,185,u(190)),(u(735),340,185,u(190)),(u(512,40),320,180,u(220)),(u(170),545,180,u(215)),(u(860),545,180,u(215)),(u(512,34),660,290,u(420,24)),(u(240),745,200,u(220)),(u(790),745,200,u(220)),(u(512,60),880,225,u(200))]
    for x,y,w,h in sorted(P,key=lambda q:q[1]):
        j=r.uniform(-.08,.08)*w; t=w*r.uniform(.10,.16)
        ridge=[(x-w,y+20,1),(x-w*.74,y-h*.22),(x-w*.52,y-h*.50,1),(x-w*.36,y-h*.62,1),(x+j-t,y-h*.96,1),(x+j+t*.6,y-h,1),(x+w*.30,y-h*.70,1),(x+w*.50,y-h*.54,1),(x+w*.70,y-h*.24),(x+w,y+20,1)]
        q=curve(ridge+[(x,y+38)],True,.06); p.fill(q,C['shade'],70,10); p.shape(q,mix(C['a'],C['b'],r.uniform(.3,1)),0,24,hi=.12); p.c.save(); p.c.clipPath(q,True)
        crag=curve([(x-w,y-h*1.2,1),(x-w*.62,y-h*.36,1),(x-w*.40,y-h*.24,1),(x-w*.26,y-h*.42,1),(x-w*.06,y-h*.18,1),(x+w*.12,y-h*.40,1),(x+w*.30,y-h*.22,1),(x+w*.44,y-h*.40,1),(x+w*.66,y-h*.30,1),(x+w,y-h*1.2,1)],True,.04)
        p.shape(crag,mix(*C['rock'],r.random()),6,16,.2,.1)
        p.fill(curve([(x+j+t*.4,y-h*1.05,1),(x+w,y-h*.9,1),(x+w,y+40,1),(x+w*.30,y+40,1),(x+w*.10,y-h*.34,1),(x+w*.16,y-h*.62,1)],True,.03),C['shade'],85)
        for a1,b1,l in((-.30,.56,.18),(-.10,.78,.26),(.06,.60,.20)): p.line([(x+a1*w,y-h*b1),(x+a1*w+w*.05,y-h*(b1-l*.5)),(x+a1*w-w*.01,y-h*(b1-l))],5,INK,170)
        p.fill(oval(x,y+36,w*.95,30),C['hi'],110,12); p.c.restore(); p.line(curve(ridge,False,.06),9)
        for i in range(2): tuft(p,x+r.uniform(-.6,.6)*w,y+6,C['tuft'],.75)
    if C is GREEN:
        for x,y in spots(r,5,250,400,120,lambda x,y:y>520): pine(p,x,y+20,r.uniform(.6,.8),r.choice(['#4c8544','#3f7440']))
    else:
        for x,y in spots(r,5,250,400,120,lambda x,y:y>560): rock(p,x,y+10,r.uniform(.6,.9),C['stone'])
def mountain_dry(p): mountain(p,DRY)
def wasteland(p):
    # 걸어서 지나가지만 거둘 것이 없는 땅. 갈라진 흙과 마른 나무만 있다
    r=p.rnd; ground(p,DRY['base'],DRY['lo'],DRY['hi'])
    for x,y in spots(r,7,40,390,150):
        a=r.uniform(0,6.28); c=[(x,y)]
        for k in range(3):
            b=a+k*2.1+r.uniform(-.4,.4); m=(x+math.cos(b)*r.uniform(34,52),y+math.sin(b)*r.uniform(20,32)); e=(m[0]+math.cos(b+r.uniform(-.7,.7))*r.uniform(28,48),m[1]+math.sin(b+r.uniform(-.7,.7))*r.uniform(16,30))
            p.line([(x,y),m,e],6,(122,84,54),200)
    for x,y in spots(r,4,290,390,170):
        k=r.random()
        if k<.45:
            p.fill(oval(x+6,y+4,40,11),(90,60,36),80,4)
            for q in([(x,y,9),(x-3,y-50,8),(x+6,y-104,5)],[(x-2,y-46,6),(x-32,y-82,3)],[(x+2,y-62,6),(x+36,y-96,3)]): p.shape(limb(*q),'#8d6e55',5,6)
        elif k<.8: rock(p,x,y,r.uniform(.7,1.05),DRY['stone'])
        else:
            p.shape(oval(x,y,26,21),'#f1e6cf',5,8); p.shape(box(x+16,y+13,24,16,5),'#f1e6cf',4,5); p.fill(oval(x-4,y-1,6),INK); p.fill(oval(x+13,y+1,5),INK)
    for x,y in spots(r,5,200,400,120): tuft(p,x,y,DRY['tuft'],.8,4)
def farmland(p):
    r=p.rnd; ground(p,'#dcc658',(198,176,66),(236,222,122)); a=r.choice([-.35,.35,.5,-.5]); dx,dy=math.cos(a),math.sin(a)
    for k in range(-9,10):
        ox,oy=512-dy*k*58,512+dx*k*58
        p.line([(ox-dx*560,oy-dy*560),(ox+dx*560,oy+dy*560)],15,(196,140,48),150)
        for t in range(-13,14):
            x,y=ox+dx*t*42+r.uniform(-8,8),oy+dy*t*42+r.uniform(-6,6); d=math.hypot(x-512,y-512)
            if d<465 and d>170+r.uniform(0,40): p.tick(x,y,r.uniform(-6,6),-34,11,(178,120,30),235); p.tick(x+6,y,r.uniform(4,14),-28,9,(248,212,92),235)
    n=r.randint(0,2)
    if n==0:
        for i in range(6): x=250+i*105; p.shape(box(x,800+(i%2)*4,18,74,4),'#a9764a',5,6)
        p.shape(box(512,784,610,15,4),'#b98554',5,6); p.shape(box(512,814,610,15,4),'#b98554',5,6)
    if n==1:
        for x,y in((250,350),(330,372),(790,650)): p.fill(oval(x,y+34,58,14),(90,60,20),80,4); p.shape(oval(x,y,52,40),'#f0cf6a',6,20); p.line(oval(x-8,y,26,24),4,INK,150); p.line(oval(x-8,y,12,11),4,INK,150)
    if n==2:
        x,y=r.choice([(270,400),(760,390)]); p.shape(box(x,y,14,150,4),'#8b5e3a',5,5); p.shape(box(x,y-30,140,14,4),'#8b5e3a',5,5); p.shape(curve([(x-46,y-44),(x+46,y-44),(x+34,y+40),(x-34,y+40)]),'#6d8fa8',6,12); p.shape(oval(x,y-74,28,28),'#f2dba8',6,10); p.shape(curve([(x-52,y-90),(x,y-104),(x+52,y-90),(x+26,y-98),(x,y-146),(x-26,y-98)]),'#b98343',6,8)
def wall(p,x,y,w,h,c,roof=None):
    r=p.rnd; p.fill(oval(x+6,y+4,w*.62,16),(50,40,34),80,5); t=[(x-w/2,y,1),(x-w/2,y-h*.9,1)]
    if roof: t+=[(x+w/2,y-h*.9,1)]
    else: t+=[(x-w*.25,y-h*r.uniform(.85,1.05),1),(x-w*.1,y-h*r.uniform(.5,.7),1),(x+w*.12,y-h*r.uniform(.6,.85),1),(x+w*.25,y-h*r.uniform(.3,.5),1),(x+w/2,y-h*r.uniform(.3,.5),1)]
    p.shape(curve(t+[(x+w/2,y,1)]),c,7,18)
    for i in range(6): bx,by=x+r.uniform(-.36,.2)*w,y-r.uniform(.1,.42)*h; p.line([(bx,by),(bx+16,by)],4,INK,120)
    return
def ruins(p):
    r=p.rnd; ground(p,'#bdbcb0',(152,152,144),(212,211,200))
    for x,y in spots(r,7,60,330,130): p.shape(blob(r,x,y,52,30,6,.2),r.choice(['#c4c6b0','#a9ad94']),5,8,.2)
    for x,y in spots(r,4,120,330,100): p.line([(x,y),(x+24,y+18),(x+18,y+40),(x+44,y+58)],5,INK,150)
    for x,y in spots(r,8,275,395,120,lambda x,y:y>200):
        k=r.random()
        if k<.4: wall(p,x,y+26,r.uniform(120,165),r.uniform(110,170),r.choice(['#d6d2bc','#c2c0aa','#e2dcc4']))
        elif k<.7:
            h=r.uniform(60,120); p.fill(oval(x+4,y+28,44,13),(50,50,40),80,4); p.shape(box(x,y+20,74,20,4),'#cfcfbd',6,8); p.shape(curve([(x-26,y+12,1),(x-24,y-h,1),(x-6,y-h+16,1),(x+10,y-h-6,1),(x+25,y-h+12,1),(x+26,y+12,1)]),'#dcdac6',6,14)
            for d in(-9,8): p.line([(x+d,y+6),(x+d,y-h+24)],4,INK,120)
        else: rock(p,x,y,1,'#c2c4b0')
        if r.random()<.6: tuft(p,x+40,y+30,(112,140,76),.8)
def city(p):
    r=p.rnd; ground(p,'#93918c',(116,114,110),(166,164,158))
    for i in range(26): x,y=512+r.uniform(-330,330),512+r.uniform(-330,330); p.line([(x,y),(x+30,y),(x+30,y+15)],4,(66,68,74),130)
    for x,y in spots(r,9,270,395,125,lambda x,y:y>230):
        w,h=r.uniform(100,130),r.uniform(90,150); c=r.choice(['#d8d6cc','#bfc0bd','#cbc5b8','#aeb1b2']); up=r.random()<.65; y+=36; wall(p,x,y,w,h,c,up)
        if up: p.shape(curve([(x-w*.62,y-h*.86,1),(x-w*.3,y-h*1.35,1),(x+w*.02,y-h*1.35,1),(x+w*.1,y-h*1.18,1),(x+w*.2,y-h*1.3,1),(x+w*.34,y-h*1.33,1),(x+w*.62,y-h*.86,1)]),r.choice(['#5b6670','#6d7278','#4f5a63']),7,18)
        for i in(-1,1): p.shape(box(x+i*w*.23,y-h*.52,24,30,3),'#4b3a3e',5,4)
        p.shape(box(x,y-18,24,38,4),'#6b4534',5,5) if up else rock(p,x+w*.3,y,.45,c)
def marsh(p):
    r=p.rnd; ground(p,'#86a865',(98,134,82),(158,184,108)); S=spots(r,5,120,340,185)
    for x,y in S:
        q=blob(r,x,y,r.uniform(80,125),r.uniform(42,62),9,.18); p.shape(q,'#3f7f8a',6,14,.28,.1); p.c.save(); p.c.clipPath(q,True); p.fill(oval(x-16,y-14,60,12),(168,214,208),150,4); p.line([(x-30,y+14),(x+10,y+10),(x+36,y+16)],4,(190,226,220),200); p.c.restore()
        if r.random()<.6: p.shape(curve([(x+20,y+4,1),(x+46,y-10),(x+62,y+4),(x+44,y+16),(x+16,y+14)]),'#8dbb58',5,6)
    for x,y in spots(r,9,240,400,95):
        for i in range(r.randint(2,4)):
            dx=(i-1)*17; h=r.uniform(64,100); p.tick(x+dx,y+20,dx*.5,-h,9,(72,104,48),255)
            if i!=1: p.shape(limb((x+dx*1.4,y+20-h*.7,7),(x+dx*1.55,y-h*1.02+20,7)),'#7d4e2c',4,4)
        tuft(p,x,y+22,(84,128,60),1.1)
def waves(p,n,rm=370):
    r=p.rnd
    for x,y in spots(r,n,20,rm,105): w=r.uniform(34,60); p.line([(x-w,y),(x-w*.4,y-13),(x,y),(x+w*.5,y-11),(x+w,y+2)],7,(226,244,250),210)
    for x,y in spots(r,n//2,20,rm,120): p.line([(x-30,y),(x,y-9),(x+30,y)],5,(44,104,150),170)
def lake_open(p): ground(p,'#5ba4d6',(66,138,194),(126,190,226),12); waves(p,11,400)
def lake(p):
    r=p.rnd; ground(p,'#c3d46a',(168,196,84),(222,228,132)); q=[]
    for i in range(18): t=i/18*6.283; d=347/max(math.cos(((t+math.pi/6)%(math.pi/3))-math.pi/6),.8)*.985+r.uniform(-16,12)-6; q.append((512+math.sin(t+math.pi/6)*d,512-math.cos(t+math.pi/6)*d))
    P=curve(q); p.line(P,46,(236,212,160)); p.line(P,54,INK,0); p.shape(P,'#5ba4d6',7,0,0,0); p.c.save(); p.c.clipPath(P,True)
    p.line(P,60,(150,206,232),200)
    for i in range(7): p.fill(blob(r,r.uniform(250,770),r.uniform(250,770),130,70),r.choice([(66,138,194),(116,184,224)]),90,12)
    waves(p,7,260); p.c.restore(); p.line(P,7)
    for x,y in spots(r,5,372,410,120): tuft(p,x,y+6,(104,142,52),.9)
def tile_river(p):
    plain(p)
T=dict(plain=plain,forest=forest,hill=hill,mountain=mountain,mountain_dry=mountain_dry,hill_dry=hill_dry,wasteland=wasteland,farmland=farmland,ruins=ruins,city=city,marsh=marsh,lake=lake,lake_open=lake_open)
# 강과 길: 끝이 육각형 꼭짓점에 닿는다
V={'d':(512,934+60),'u':(512,90-60),'ur':(877+52,301-30),'ul':(147-52,301-30),'dr':(877+52,723+30)}
def flow(p,kind,ends):
    r=p.rnd; river=kind=='river'; W=62 if river else 48; C=(512,512); L=[]
    j=lambda a:(a[0]+r.uniform(-16,16),a[1]+r.uniform(-16,16))
    ln=lambda a,b,t:(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t)
    if len(ends)==1: e=V[ends[0]]; L=[[C,j(ln(C,e,.3)),j(ln(C,e,.55)),ln(C,e,.84),e]]
    elif len(ends)==2:
        a,b=V[ends[0]],V[ends[1]]; m=(C[0]*.76+(a[0]+b[0])/2*.24,C[1]*.76+(a[1]+b[1])/2*.24) if ends!='d dr'.split() else (590,560)
        L=[[a,ln(a,C,.18),j(ln(a,m,.62)),m,j(ln(b,m,.62)),ln(b,C,.18),b]]
    else: L=[[V[e],ln(V[e],C,.18),j(ln(V[e],C,.6)),C] for e in ends]
    if len(ends)==2:
        a,b=V[ends[0]],V[ends[1]]; m=(512,512) if ends[1]!='dr' else (560,430); wob=r.uniform(-26,26); n=14; L=[[]]
        for i in range(n+1):
            t=i/n; x=(1-t)**2*a[0]+2*t*(1-t)*m[0]+t*t*b[0]; y=(1-t)**2*a[1]+2*t*(1-t)*m[1]+t*t*b[1]; f=math.sin(t*math.pi*2)*wob*(math.sin(t*math.pi)); L[0].append((x+f,y+f*.4))
    def stroke(w,c,a=255,ex=0):
        for l in L: p.line(l,w,c,a)
        if len(ends)==1: p.fill(oval(512,512,w*.5+W*.42),c,a)
    if river:
        stroke(W*2+44,INK); stroke(W*2+30,'#ecd4a0'); stroke(W*2+4,INK); stroke(W*2-8,'#5ba4d6'); stroke(W*1.2,(126,190,226),150); stroke(W*.5,(70,142,198),120)
        for l in L:
            for k in range(9):
                i=r.randrange(len(l)-1); x,y=ln(l[i],l[i+1],r.random()); a=math.atan2(l[i+1][1]-l[i][1],l[i+1][0]-l[i][0]); o=r.uniform(-30,30); x-=math.sin(a)*o; y+=math.cos(a)*o; dx,dy=math.cos(a)*38,math.sin(a)*38; p.line([(x-dx,y-dy),(x-dy*.2,y+dx*.2),(x+dx,y+dy)],6,(232,246,250),220)
    else:
        stroke(W*2+14,INK,190); stroke(W*2,'#d9b47c'); stroke(W*1.45,'#ecd0a0')
        for l in L:
            for o in(-20,20): p.line([(x+o*(abs(l[0][1]-l[-1][1])>abs(l[0][0]-l[-1][0])*.8),y+o*(abs(l[0][1]-l[-1][1])<=abs(l[0][0]-l[-1][0])*.8)) for x,y in l],6,(190,144,90),150)
            for k in range(8): i=r.randrange(len(l)-1); x,y=ln(l[i],l[i+1],r.random()); x+=r.uniform(-34,34); p.shape(oval(x,y+r.uniform(-20,20),r.uniform(6,11),r.uniform(5,8)),'#c9a274',3,3)
    for l in L:
        i=1 if len(l)>3 else 0
        for s in(-1,1):
            x,y=ln(l[1],l[2],r.random()); a=math.atan2(l[2][1]-l[1][1],l[2][0]-l[1][0]); o=(W+(26 if river else 10))*s; tuft(p,x-math.sin(a)*o,y+math.cos(a)*o+10,(104,142,52),.8)
F=dict(cap=['d'],straight=['d','u'],curve_wide=['d','ur'],curve_sharp=['d','dr'],hub=['d','ul','ur'])
def job(a):
    k,i=a
    if k in T: p=Pic(hash_(k)+i*7,ss=1); T[k](p); p.save(f'{A}tiles/tile_{k}_v4_{i:02d}.png',(512,512),1.5)
    else:
        kind,s=k.split('_',1); p=Pic(hash_(k)+i*7,ss=1); flow(p,kind,F[s]); p.save(f'{A}overlays/{k}_v4_{i:02d}.png',(512,512),1.5)
def hash_(k): return sum(ord(c)*(i+3) for i,c in enumerate(k))
if __name__=='__main__':
    n=int(sys.argv[1]); keys=sys.argv[2:] or list(T)+[f'{a}_{b}' for a in('river','road') for b in F]
    with Pool(4) as P: P.map(job,[(k,i) for k in keys for i in range(1,(n if k in T else max(3,n//2) if n>2 else n)+1)],1)
