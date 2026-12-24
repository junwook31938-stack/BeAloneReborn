"""지형 타일과 강, 길 조각. 실행: python tiles.py 장수 [종류]"""
from watercolor import *
O=OUT
def hexa(R): return curve([(512+R*math.sin(math.radians(60*i)),512-R*math.cos(math.radians(60*i)),1) for i in range(6)])
def blob(r,x,y,rx,ry,n=9,j=.22,rot=0):
    p=[]
    for i in range(n):
        t=2*math.pi*i/n; k=1+r.uniform(-j,j); px,py=math.cos(t)*rx*k,math.sin(t)*ry*k; p.append((x+px*math.cos(rot)-py*math.sin(rot),y+px*math.sin(rot)+py*math.cos(rot)))
    return curve(p)
def spots(r,n,rmin,rmax,gap,ok=lambda x,y:True):
    o=[]
    for _ in range(900):
        if len(o)>=n: break
        a,d=r.uniform(0,6.283),r.uniform(rmin,rmax); x,y=512+math.cos(a)*d,512+math.sin(a)*d
        if ok(x,y) and all(math.hypot(x-u,y-v)>gap for u,v in o): o.append((x,y))
    return sorted(o,key=lambda q:q[1])
def pine(p,x,y,s,c=None): fir(p,x,y,150*s,'#768b62','#3c5239',2.6)
def tuft(p,x,y,c=None,s=1,n=5): grass(p,x,y,2.2*s,(88,94,52),2.2)
def rock(p,x,y,s,c=None): boulder(p,x,y,44*s,u=2.6)
# 강과 길: 끝이 육각형 꼭짓점에 닿는다
V={'d':(512,934+60),'u':(512,90-60),'ur':(877+52,301-30),'ul':(147-52,301-30),'dr':(877+52,723+30)}
F=dict(cap=['d'],straight=['d','u'],curve_wide=['d','ur'],curve_sharp=['d','dr'],hub=['d','ul','ur'])
def hash_(k): return sum(ord(c)*(i+3) for i,c in enumerate(k))
# 비슷한 지형은 같은 계열: 초원(올리브), 황무지(모래), 폐허·마을(회색)
GR=dict(base='#c3bf83',lo=(164,164,98),hi=(222,214,160)); DR=dict(base='#d5bd92',lo=(186,154,112),hi=(234,216,180)); GY=dict(base='#c0b8a8',lo=(152,146,138),hi=(222,214,200))
def ground(p,C,n=16,pens=34):
    r=p.rnd; H=hexa(452); p.fill(H,C['base']); K=p.c; K.save(); K.clipPath(H,True)
    for i in range(n):
        x,y=r.uniform(90,930),r.uniform(90,930); q=smooth([(x+math.cos(t*.785)*r.uniform(70,190),y+math.sin(t*.785)*r.uniform(40,110)) for t in range(8)],True); c=r.choice([C['lo'],C['hi']]); p.fill(q,c,r.randint(45,95),r.choice([6,22,40]))
        e=p._p(C['lo'],60,Style=skia.Paint.kStroke_Style,StrokeWidth=5,MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle,2)); K.drawPath(q,e) if r.random()<.5 else 0
    for i in range(pens): x,y=r.uniform(120,860),r.uniform(130,900); l=r.uniform(24,80); p.pen([(x,y),(x+l*.5,y-l*.12),(x+l,y+l*.04)],3.6,mix(C['lo'],SEP,.55),105)
    K.restore()
IN=lambda x,y,m=400:abs(x-512)*.866+abs(y-512)*.5<m*.90 and abs(y-512)<m*1.02
def tufts(p,n,s=2.6,a=150,b=410,c=((88,94,52),(112,112,64)),gap=80):
    for x,y in spots(p.rnd,n,a,b,gap): grass(p,x,y,s*p.rnd.uniform(.8,1.3),p.rnd.choice(c),2.2)
def plain(p):
    r=p.rnd; ground(p,GR); tufts(p,13)
    k=r.random()
    if k<.35: x,y=spots(r,1,280,350,1)[0]; boulder(p,x,y,r.uniform(34,50),u=3)
    elif k<.6: x,y=spots(r,1,290,360,1)[0]; bush(p,x,y,r.uniform(40,56),u=3)
def forest(p):
    r=p.rnd; ground(p,dict(base='#a3a56c',lo=(122,130,82),hi=(182,182,124))); K=p.c
    L=spots(r,19,235,430,72,lambda x,y:y>170 and IN(x,y,455))
    for x,y in L:
        if y<540: fir(p,x,y+70,r.uniform(230,310),r.choice(['#7f936b','#748a66','#879668']),r.choice(['#3e5646','#45593f']),2.7,255,.9)
    p.fill(oval(512,470,330,60),(226,226,204),85,34)
    for x,y in L:
        if y>=540: fir(p,x,min(930,y+70),r.uniform(240,330),r.choice(['#768b62','#6c8260','#7f8f60']),r.choice(['#354c3f','#3c5239']),2.9,255,1)
    tufts(p,5,2.4,60,240)
def knoll(p,x,y,w,h,light,mid,shade,foot):
    """둥근 언덕: 부드러운 등성이와 비탈을 따라 흐르는 빗금"""
    r=p.rnd; pk=r.uniform(-.18,.12); top=[(x-w,y+4),(x-w*.72,y-h*.30),(x-w*.38,y-h*.82),(x+pk*w,y-h),(x+w*.34,y-h*.78),(x+w*.68,y-h*.34),(x+w,y+6)]; q=curve(top+[(x+w*.4,y+h*.16),(x-w*.4,y+h*.16)],True,.18)
    p.wash(q,light,255,.08,.0,mid,(.4,1),2.8,8); K=p.c; K.save(); K.clipPath(q,True)
    s=curve([(x+pk*w,y-h*1.05,1),(x+w*.06,y-h*.62),(x+w*.02,y-h*.28),(x+w*.16,y+h*.2,1),(x+w*1.1,y+h*.2,1),(x+w,y-h,1)],True,.16); p.fill(s,rgb(shade),150,7); p.hatch(s,52,13,2.6,SEP,105,44,lambda X,Y:r.random()<.62)
    for u in(-.62,-.42,-.22): p.pen([(x+u*w,y-h*(.86+u*.55)),(x+(u-.05)*w,y-h*(.52+u*.4)),(x+(u-.12)*w,y-h*(.2+u*.2))],2.8,SEP,105)
    p.fill(oval(x,y+h*.16,w*1.05,h*.24),rgb(foot),235,13); K.restore(); p.pen(smooth(top),5,SEP,225,.02); grass(p,x+r.uniform(-.5,.3)*w,y-h*.1,2.4,mix(shade,SEP,.35),2.2)
HG=('#cfc78c','#b5ad74','#94905f','#c3bf83'); HD=('#e0c89c','#c9a878','#a88560','#d5bd92')
def hill(p,C=GR,H=HG):
    r=p.rnd; ground(p,C)
    for x,y,w,h in sorted([(330,370,215,r.uniform(125,160)),(700,360,220,r.uniform(130,170)),(512,520,230,r.uniform(110,140)),(270,650,185,r.uniform(95,125)),(765,660,195,r.uniform(100,130)),(520,800,220,r.uniform(95,125))],key=lambda q:q[1]): knoll(p,x+r.uniform(-24,24),y+r.uniform(-14,14),w,h,*H)
    tufts(p,8,2.5,200,410)
def hill_dry(p): hill(p,DR,HD)
MG=('#ddd4c0','#b3ab9d','#86827f','#aeb082'); MD=('#e2cba4','#c39c74','#94735a','#cdb085')
def mountain(p,C=GR,M=MG):
    # 지나갈 수 없는 칸: 가운데까지 바위산으로 채운다
    r=p.rnd; ground(p,C)
    for x,y,w,h in sorted([(300,430,220,250),(735,430,225,265),(512,690,330,470),(235,800,230,290),(790,800,230,290),(512,900,215,170)],key=lambda q:q[1]): peak(p,x+r.uniform(-22,22),y,w,h*r.uniform(.92,1.08),*M,2.9,255,r.uniform(-.12,.12),5,.95)
    if C is GR:
        for x,y in spots(r,9,270,410,85,lambda x,y:y>560): fir(p,x,y+40,r.uniform(110,150),'#768b62','#3c5239',2.2,255,.7)
    else:
        for x,y in spots(r,5,270,400,120,lambda x,y:y>600): boulder(p,x,y+10,r.uniform(28,44),'#d3b690','#94735a',2.6)
def mountain_dry(p): mountain(p,DR,MD)
def snag(p,x,y,s):
    p.cast(x+20*s,y+4,60*s,12*s); 
    for q in([(x,y,11*s),(x-4*s,y-60*s,9*s),(x+8*s,y-140*s,4*s)],[(x-2*s,y-60*s,7*s),(x-30*s,y-90*s,5*s),(x-46*s,y-136*s,2*s)],[(x+2*s,y-80*s,6*s),(x+34*s,y-104*s,4*s),(x+56*s,y-146*s,2*s)]): z=limb(*q); p.wash(z,'#9c8268',255,.12,.35,'#6d5745',(1,0),2.4,3); p.pen(z,3.6)
def wasteland(p):
    r=p.rnd; ground(p,DR,16,20)
    for x,y in spots(r,8,30,390,140):
        a=r.uniform(0,6.28)
        for k in range(3): b=a+k*2.1+r.uniform(-.4,.4); L=r.uniform(60,105); q=jag(r,(x,y),(x+math.cos(b)*L,y+math.sin(b)*L*.62),.2,2); p.pen(poly(q,False),5,(104,74,50),190)
    for x,y in spots(r,4,270,390,170): 
        if r.random()<.45: snag(p,x,y,r.uniform(.9,1.2))
        else: boulder(p,x,y,r.uniform(30,52),'#d3b690','#94735a',3)
    tufts(p,5,2.4,200,400,((150,122,74),(130,104,66)))
def broken(p,x,y,w,h,c,sh):
    """모서리가 보이는 무너진 벽"""
    r=p.rnd; d=w*.42; p.cast(x+w*.1,y+6,w*.8,18,110); top=[(x-w*.5,y-h)]+jag(r,(x-w*.5,y-h),(x+w*.12,y-h*r.uniform(.35,.6)),.22,3)[1:]; f=poly([(x-w*.5,y)]+top+[(x+w*.12,y+d*.18)]); s=poly([(x+w*.12,y+d*.18),top[-1]]+jag(r,top[-1],(x+w*.12+d,y-h*r.uniform(.3,.8)),.2,2)[1:]+[(x+w*.12+d,y-d*.10)])
    p.wash(s,sh,255,.12,.3,None,(0,1),2.8,4); p.hatch(s,66,9,2.6,SEP,105,40); p.pen(s,4.2); p.wash(f,c,255,.1,.3,mix(c,sh,.4),(.3,1),2.8,6); K=p.c; K.save(); K.clipPath(f,True)
    for i in range(9): X,Y=x+r.uniform(-.48,.0)*w,y-r.uniform(.05,.8)*h; p.pen([(X,Y),(X+r.uniform(16,34),Y+3)],2.8,SEP,130)
    K.restore()
    if h>110: q=poly([(x-w*.30,y-h*.62),(x-w*.12,y-h*.58),(x-w*.12,y-h*.26),(x-w*.30,y-h*.29)]); p.wash(q,'#5c5048',255,.1,.3,None,(0,1),2,2); p.pen(q,3.4)
    p.pen(f,4.6)
def ruins(p):
    r=p.rnd; ground(p,GY,16,14)
    for x,y in spots(r,9,30,300,110):
        q=poly([(x+a*r.uniform(.8,1.1),y+b*r.uniform(.8,1.1)) for a,b in((-46,-8),(-12,-26),(40,-14),(48,10),(6,26),(-40,18))]); p.wash(q,r.choice(['#cfc7b6','#b3aa9a']),255,.1,.3,None,(0,1),2.6,3); p.pen(q,3,SEP,170)
    for x,y in spots(r,8,275,392,120,lambda x,y:y>230):
        k=r.random()
        if k<.6: broken(p,x,y+40,r.uniform(120,170),r.uniform(90,170),r.choice(['#d8cfbc','#cbc1ae']),'#9a9086')
        else: [boulder(p,x+dx,y+dy+20,s,'#cfc6b4','#918981',2.8) for dx,dy,s in((-26,0,26),(22,-6,32),(4,16,22))]
    tufts(p,6,2.3,180,400)
def marsh(p):
    r=p.rnd; ground(p,dict(base='#a9ad7c',lo=(126,138,96),hi=(190,192,146)))
    for x,y in spots(r,6,90,340,180):
        q=smooth([(x+math.cos(t*math.tau/9)*r.uniform(88,122),y+math.sin(t*math.tau/9)*r.uniform(38,52)) for t in range(9)],True); p.wash(q,'#8fa9a0',255,.12,.5,'#5f7f7e',(0,1),3,7); p.pen(q,3.6); [p.pen([(x-40+i*24,y-10+i*11),(x-10+i*24,y-13+i*11),(x+24+i*24,y-10+i*11)],2.8,(228,234,216),180) for i in(0,1)]
        for i in range(5): X=x+r.uniform(-110,110); h=r.uniform(60,110); p.tick(X,y+r.uniform(20,44),r.uniform(-12,12),-h,6,(78,84,50),240); p.fill(oval(X+r.uniform(-8,8),y-h*.62,6,17),(96,64,40),240) if r.random()<.6 else 0
    tufts(p,8,2.8,150,400)
def house(p,x,y,w,h,c,sh,rf):
    """잿빛 마을의 집: 앞면, 옆면, 기울어진 지붕. 더러는 무너져 있다"""
    r=p.rnd; d=w*.62; k=h*.62; p.cast(x+w*.2,y+8,w*.95,20,115); f=poly([(x-w*.5,y),(x-w*.5,y-h),(x,y-h-k*.75),(x+w*.12,y-h+d*.02),(x+w*.12,y+d*.16)]); f=poly([(x-w*.5,y-4),(x-w*.5,y-h),(x-w*.19,y-h-k),(x+w*.12,y-h+8),(x+w*.12,y+14)]); s=poly([(x+w*.12,y+14),(x+w*.12,y-h+8),(x+w*.12+d,y-h-8),(x+w*.12+d,y-10)])
    p.wash(s,sh,255,.12,.3,None,(0,1),2.8,4); p.hatch(s,66,10,2.6,SEP,100,40); p.pen(s,4.2); p.wash(f,c,255,.1,.3,mix(c,sh,.45),(.3,1),2.8,5); p.pen(f,4.4)
    R=poly([(x-w*.19,y-h-k),(x+w*.12+d*.62,y-h-k-14),(x+w*.12+d+10,y-h+2),(x+w*.12+4,y-h+20)]); p.wash(R,rf,255,.14,.35,mix(rf,SEP,.4),(0,1),2.8,6); p.hatch(R,58,14,2.8,SEP,120,60); p.pen(R,4.6); p.pen([(x-w*.56,y-h+10),(x-w*.19,y-h-k)],7)
    if r.random()<.45: q=smooth([(x+w*.2,y-h-k*.5),(x+w*.36,y-h-k*.66),(x+w*.5,y-h-k*.4),(x+w*.34,y-h-k*.2)],True); p.fill(q,(58,48,44)); p.pen(q,3.4)
    q=poly([(x-w*.40,y-h*.72),(x-w*.24,y-h*.70),(x-w*.24,y-h*.36),(x-w*.40,y-h*.38)]); p.wash(q,'#4d4642',255,.1,.3); p.pen(q,3.4); q=poly([(x-w*.12,y+4),(x-w*.12,y-h*.60),(x+w*.04,y-h*.57),(x+w*.04,y+10)]); p.wash(q,'#5c4a3e',255,.1,.3); p.pen(q,3.4)
def city(p):
    r=p.rnd; ground(p,dict(base='#a19b91',lo=(126,121,114),hi=(182,176,164)),16,6)
    for x,y in spots(r,16,20,390,70): q=poly([(x-26,y-8),(x+20,y-12),(x+28,y+8),(x-20,y+12)]); p.wash(q,r.choice(['#b3ada2','#8f8a82']),230,.1,.25,None,(0,1),2.4,2); p.pen(q,2.6,SEP,140)
    for x,y in spots(r,8,265,370,150,lambda x,y:y>280): house(p,x-14,y+44,r.uniform(118,142),r.uniform(74,100),r.choice(['#c6bfb1','#b5afa5','#bcb09f']),'#87817b',r.choice(['#6a6e70','#5d6063','#75706b']))
    tufts(p,4,2.2,150,300,((98,98,72),(112,108,82)))
def farmland(p):
    r=p.rnd; ground(p,dict(base='#cbb573',lo=(170,146,84),hi=(222,206,146)),12,6); a=r.choice([-.42,.42,.55,-.55]); dx,dy=math.cos(a),math.sin(a); K=p.c; K.save(); K.clipPath(hexa(452),True)
    for k in range(-8,9):
        ox,oy=512-dy*k*62,512+dx*k*62; p.fill(limb((ox-dx*560,oy-dy*560,11),(ox+dx*560,oy+dy*560,11)),(150,118,72),110,3); p.pen([(ox-dx*560,oy-dy*560),(ox+dx*200,oy+dy*200+4),(ox+dx*560,oy+dy*560)],3,(112,84,52),130,.06)
    K.restore()
    for k in range(-8,9):
        for t in range(-13,14):
            x,y=512-dy*k*62+dx*t*40+r.uniform(-7,7),512+dx*k*62+dy*t*40-10+r.uniform(-5,5); d=math.hypot(x-512,y-512)
            if IN(x,y,440) and d>150+r.uniform(0,60):
                for _ in range(3): p.tick(x+r.uniform(-9,9),y,r.uniform(-9,9),-r.uniform(28,44),5,r.choice([(146,112,54),(178,142,72),(116,94,50)]),230)
    k=r.random()
    if k<.4:
        y=790; [ (p.wash(q,'#93745a'),p.pen(q,3.6)) for i in range(6) for q in[box(270+i*98,y+(i%2)*5,15,78,2)]]; [(p.wash(q,'#a1805f'),p.pen(q,3.4)) for yy in(-18,14) for q in[box(512,y+yy,560,12,2)]]
    elif k<.7:
        for x,y in((270,370),(338,392),(770,640)): p.cast(x+6,y+40,60,14); q=oval(x,y,52,42); p.wash(q,'#cfb272',255,.12,.4,'#a58850',(1,1),3,5); p.pen(q,4.4); [p.pen(oval(x-6,y,u,u*.85),2.8,SEP,150) for u in(30,18,8)]
    else:
        x,y=r.choice([(290,430),(750,420)]); q=box(x,y,12,190,2); p.wash(q,'#7d614a'); p.pen(q,3.4); q=box(x,y-46,140,12,2); p.wash(q,'#7d614a'); p.pen(q,3.4); q=poly([(x-50,y-56),(x+50,y-56),(x+34,y+36),(x+10,y+22),(x-8,y+44),(x-36,y+28)]); p.wash(q,'#76766a',255,.12,.3,'#575850'); p.pen(q,3.8); q=oval(x,y-80,22,25); p.wash(q,'#cbb68c'); p.pen(q,3.6); q=curve([(x-46,y-92),(x,y-104),(x+46,y-92),(x+22,y-104),(x+4,y-140),(x-20,y-106)]); p.wash(q,'#8d6e4a'); p.pen(q,3.8)
def ripples(p,n,ok):
    r=p.rnd
    for x,y in spots(r,n,10,400,72,ok): l=r.uniform(34,74); p.pen([(x-l,y),(x-l*.3,y-6),(x+l*.3,y+2),(x+l,y-3)],3.4,r.choice([(244,248,240),(66,98,112),(66,98,112)]),180)
WA=dict(base='#94b6bc',lo=(110,150,164),hi=(178,204,204))
def lake_open(p): ground(p,WA,14,0); ripples(p,22,lambda x,y:IN(x,y,410))
def lake(p):
    r=p.rnd; ground(p,GR); tufts(p,10,2.4,360,420,gap=60); q=[]
    for i in range(24): t=i/24*6.283; d=330/max(math.cos(((t+math.pi/6)%(math.pi/3))-math.pi/6),.8)*.985+r.uniform(-16,12); q.append((512+math.sin(t+math.pi/6)*d,512-math.cos(t+math.pi/6)*d))
    B=curve([(512+(x-512)*1.06,518+(y-512)*1.06) for x,y in q]); p.wash(B,'#b39a6e',250,.13,.35,'#957a54',(0,1),2.8,10); p.hatch(B,80,13,2.6,SEP,90,30); p.pen(B,4.2); P=curve(q); p.wash(P,'#9dbcc0',255,.08,.6,'#7ba1ad',(0,1),3.4,14,blot=['#b9d0cd','#84aab4','#8db3ba']); p.pen(P,3.8,(50,66,76),230); ripples(p,14,lambda x,y:math.hypot(x-512,y-512)<270)
    for x,y in spots(r,4,340,366,160): boulder(p,x,y,r.uniform(20,34),u=2.5)
TT=dict(plain=plain,forest=forest,hill=hill,hill_dry=hill_dry,mountain=mountain,mountain_dry=mountain_dry,wasteland=wasteland,ruins=ruins,marsh=marsh,city=city,farmland=farmland,lake=lake,lake_open=lake_open)
# 강과 길
def flow(p,kind,ends):
    r=p.rnd; river=kind=='river'; W=60 if river else 42; C=(512,512); ln=lambda a,b,t:(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t); L=[]
    if len(ends)==2:
        a,b=V[ends[0]],V[ends[1]]; m=C if ends[1]!='dr' else (560,430); wob=r.uniform(24,44)*r.choice([-1,1]); L=[[]]
        for i in range(21): t=i/20; x=(1-t)**2*a[0]+2*t*(1-t)*m[0]+t*t*b[0]; y=(1-t)**2*a[1]+2*t*(1-t)*m[1]+t*t*b[1]; f=math.sin(t*math.pi*2)*wob*math.sin(t*math.pi); L[0].append((x+f,y+f*.4))
    else:
        for e in ends: v=V[e]; o=r.uniform(-20,20); L.append([ln(v,C,i/12) if i in(0,12) else (ln(v,C,i/12)[0]+o*math.sin(i/12*math.pi*2)*.8,ln(v,C,i/12)[1]+o*math.sin(i/12*math.pi*2)*.5) for i in range(13)])
    def band(w,ex=0,wob=.10,sd=0):
        rr=random.Random(sd+p.seed); U=skia.Path()
        for l in L:
            a,b=[],[]
            for i,(x,y) in enumerate(l):
                q,s=l[max(0,i-1)],l[min(len(l)-1,i+1)]; dx,dy=s[0]-q[0],s[1]-q[1]; d=math.hypot(dx,dy) or 1; e=0 if i<2 or i>len(l)-3 else 1; h=w*(1+rr.uniform(-wob,wob)*e); g=w*(1+rr.uniform(-wob,wob)*e); a.append((x-dy/d*h,y+dx/d*h)); b.append((x+dy/d*g,y-dx/d*g))
            U=skia.Op(U,curve([(*z,0) for z in a]+[(*z,0) for z in b[::-1]],True,.15),skia.PathOp.kUnion_PathOp)
        if len(ends)!=2: U=skia.Op(U,oval(512,512,w*(1.0 if len(ends)>1 else 1.25)),skia.PathOp.kUnion_PathOp)
        return U
    if river:
        bk=band(W+20,sd=1,wob=.09); p.wash(bk,'#b39a6e',250,.13,.35,'#957a54',(0,1),2.8,14); p.hatch(bk,80,12,2.6,SEP,95,30); p.pen(bk,4.6)
        wt=band(W,sd=2,wob=.07); p.wash(wt,'#9dbcc0',255,.08,.6,None,(0,1),3,14,blot=['#b9d0cd','#84aab4','#8db3ba','#7ba1ad']); p.pen(wt,3.8,(50,66,76),230); K=p.c; K.save(); K.clipPath(wt,True)
        for l in L:
            for k in range(26):
                i=r.randrange(len(l)-1); x,y=ln(l[i],l[i+1],r.random()); a=math.atan2(l[i+1][1]-l[i][1],l[i+1][0]-l[i][0]); o=r.uniform(-46,46); x-=math.sin(a)*o; y+=math.cos(a)*o; z=r.uniform(20,48); ca,sa=math.cos(a)*z,math.sin(a)*z; p.pen([(x-ca,y-sa),(x-sa*.12,y+ca*.12),(x+ca,y+sa)],3.4,r.choice([(244,248,240),(62,94,108)]),190)
        K.restore()
        if len(ends)<3:
            for _ in range(2): l=L[0]; i=r.randrange(4,len(l)-4); s=r.choice([-1,1]); a=math.atan2(l[i+1][1]-l[i][1],l[i+1][0]-l[i][0]); boulder(p,l[i][0]-math.sin(a)*70*s,l[i][1]+math.cos(a)*70*s,r.uniform(16,26),u=2.4)
    else:
        sh=band(W+16,sd=1,wob=.2); p.fill(sh,(190,164,112),150,8); rd=band(W,sd=2,wob=.13); p.wash(rd,'#dcc293',250,.09,.3,None,(0,1),2.8,14); p.pen(rd,3.6,(112,84,56),205,.12)
        for l in L:
            for k in range(20):
                i=r.randrange(len(l)-1); x,y=ln(l[i],l[i+1],r.random()); a=math.atan2(l[i+1][1]-l[i][1],l[i+1][0]-l[i][0]); o=r.choice([-20,20,r.uniform(-30,30)]); x-=math.sin(a)*o; y+=math.cos(a)*o; z=r.uniform(14,40); p.pen([(x-math.cos(a)*z,y-math.sin(a)*z),(x+math.cos(a)*z,y+math.sin(a)*z)],2.8,(140,106,70),130)
    for l in L:
        for _ in range(3): i=r.randrange(2,len(l)-2); s=r.choice([-1,1]); a=math.atan2(l[i+1][1]-l[i][1],l[i+1][0]-l[i][0]); o=(W+(28 if river else 12))*s; grass(p,l[i][0]-math.sin(a)*o,l[i][1]+math.cos(a)*o+10,2.4,(84,92,52),2.2)
def job(a):
    k,i=a; p=Pic(hash_(k)+i*7,ss=1)
    if k in TT: TT[k](p); f=f'{O}tiles/tile_{k}_v4_{i:02d}.png'
    else: kd,s=k.split('_',1); flow(p,kd,F[s]); f=f'{O}overlays/{k}_v4_{i:02d}.png'
    p.save(f,(512,512),.7,.5)
def singles():
    """번호 없는 기본 그림: v4_01의 복사본, 강 타일은 평지 위에 강 조각을 얹는다"""
    from PIL import Image
    c=lambda a,b: Image.open(O+a).save(O+b)
    for k in('forest','lake'): c(f'tiles/tile_{k}_v4_01.png',f'tiles/tile_{k}.png')
    for k in('river','road'):
        for s in F: c(f'overlays/{k}_{s}_v4_01.png',f'overlays/{k}_{s}.png')
    a=Image.open(O+'tiles/tile_plain_v4_01.png').convert('RGBA'); v=Image.open(O+'overlays/river_straight_v4_01.png').convert('RGBA'); m=a.getchannel('A').copy(); a.alpha_composite(v); a.putalpha(m); a.save(O+'tiles/tile_river.png')
if __name__=='__main__':
    from multiprocessing import Pool as MP
    n=int(sys.argv[1]); keys=sys.argv[2:] or list(TT)+[f'{a}_{b}' for a in('river','road') for b in F]
    with MP(4) as P: P.map(job,[(k,i) for k in keys for i in range(1,(n if k in TT else min(n,5))+1)],1)
    if len(sys.argv)<3: singles()
