"""틀, 단추, 로고, 카드, 주사위, 전투 표시. 실행: python ui.py [이름 일부]"""
from watercolor import *
from scenery import *
O=OUT; WD='#8a6340'; WD2='#64442c'; PA='#f3e7c9'; BR='#c9a158'; BR2='#8d6832'
def rr(x,y,w,h,r): p=skia.Path(); p.addRoundRect(skia.Rect.MakeXYWH(x,y,w,h),r,r); return p
def wood(p,out,inn,u,w,h,band):
    ringp=skia.Op(out,inn,skia.PathOp.kDifference_PathOp); r=p.rnd; p.fill(out,WD); K=p.c; K.save(); K.clipPath(ringp,True)
    p.fill(skia.Path().addRect(skia.Rect.MakeLTRB(0,0,w,h*.5)),(178,134,88),60,h*.1)
    for i in range(int((w+h)/(26*u))+14):
        hz=r.random()<w/(w+h); l=r.uniform(40,160)*u
        if hz: x,y=r.uniform(0,w),r.choice([r.uniform(0,band),h-r.uniform(0,band)]); q=[(x,y),(x+l*.5,y+r.uniform(-1,1)*u),(x+l,y)]
        else: y,x=r.uniform(0,h),r.choice([r.uniform(0,band),w-r.uniform(0,band)]); q=[(x,y),(x+r.uniform(-1,1)*u,y+l*.5),(x,y+l)]
        p.pen(q,r.uniform(.8,1.5)*u,r.choice([(70,44,28),(70,44,28),(196,152,104)]),r.randint(90,170))
    e=p._p((60,36,24),150,Style=skia.Paint.kStroke_Style,StrokeWidth=5*u,MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle,1.6*u)); K.drawPath(inn,e); K.restore()
    p.line(out,2.1*u,(56,38,28)); p.line(inn,1.5*u,(56,38,28))
def parch(p,q,w,h,u,c=PA,a=120):
    r=p.rnd; p.fill(q,c); K=p.c; K.save(); K.clipPath(q,True)
    for i in range(10): p.fill(oval(r.uniform(0,w),r.uniform(0,h),w*r.uniform(.1,.3),h*r.uniform(.1,.3)),r.choice([mix(c,(200,160,104),.35),mix(c,'#fffaf0',.6)]),80,min(w,h)*.1)
    e=p._p((150,104,58),a,Style=skia.Paint.kStroke_Style,StrokeWidth=22*u,MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle,8*u)); e.setBlendMode(MUL); K.drawPath(q,e); K.restore()
def brass(p,w,h,s,u,m=0):
    for fx,fy in((1,1),(-1,1),(1,-1),(-1,-1)):
        p.c.save(); p.c.translate(m if fx>0 else w-m,m if fy>0 else h-m); p.c.scale(fx,fy)
        q=curve([(1,1,1),(s,1,1),(s*.93,s*.20,1),(s*.70,s*.36),(s*.48,s*.48),(s*.36,s*.70),(s*.20,s*.93,1),(1,s,1)],True,.12)
        p.wash(q,BR,255,.12,.4,BR2,(.7,.7),u,5); p.line(q,1.7*u,(60,42,26)); p.pen([(s*.1,s*.85),(s*.1,s*.1),(s*.85,s*.1)],1.2*u,(244,220,160),190)
        p.fill(oval(s*.27,s*.27,s*.095),(238,208,140)); p.line(oval(s*.27,s*.27,s*.095),1.2*u,(70,48,28)); p.c.restore()
def frame(fn,w,h,band,r,u,cs,inner=True,fill=PA,seed=4):
    p=Pic(seed,w,h,1); o=rr(2*u,2*u,w-4*u,h-4*u,r); i=rr(band,band,w-2*band,h-2*band,max(4,r-band*.6)); wood(p,o,i,u,w,h,band); parch(p,i,w,h,u,fill)
    if inner: k=band+7*u; p.line(rr(k,k,w-2*k,h-2*k,4),1*u,(146,108,66),150)
    if cs: brass(p,w,h,cs,u,1)
    p.save(O+fn,(w,h),.25,.25)
def button(fn,w,h,fill,u,edge=WD,socket=None,ink=(120,84,48)):
    p=Pic(6,w,h,1); o=rr(2*u,2*u,w-4*u,h-4*u,12*u); b=5.2*u; i=rr(b+2*u,b+2*u,w-2*b-4*u,h-2*b-4*u,8*u); global WD; k=WD; WD=edge; wood(p,o,i,u*.8,w,h,b+2*u); WD=k; parch(p,i,w,h,u*.8,fill,95)
    p.line(rr(b+5.4*u,b+5.4*u,w-2*b-10.8*u,h-2*b-10.8*u,5*u),.8*u,ink,130)
    for x in(b+4*u,w-b-4*u):
        for y in(b+4*u,h-b-4*u): p.fill(oval(x,y,2.6*u),BR); p.line(oval(x,y,2.6*u),.8*u,(70,48,28))
    if socket: x,s=socket; q=rr(x-s,h/2-s,2*s,2*s,5*u); p.fill(q,(252,245,226)); p.line(q,1.2*u,(110,78,48))
    p.save(O+fn,(w,h),.2,.25)
def pill(fn,w,h,c,edge,arrow=None):
    p=Pic(3,w,h,1); q=rr(5,5,w-10,h-10,h/2-8); parch(p,q,w,h,3,c,60); p.line(q,7,edge); 
    if arrow: up,cc=arrow; pts_=[(118,58),(168,114),(138,114),(138,166),(98,166),(98,114),(68,114)]; z=poly([(x,y if up else h-y) for x,y in pts_]); p.wash(z,cc,255,.1,.3); p.pen(z,5)
    p.save(O+fn,(w,h),.3,.2)
def pointer():
    p=Pic(1,88,74,2); p.fill(poly([(-4,80),(44,8),(92,80)]),WD); p.line([(-6,76,1),(44,8,1),(94,76,1)],6,(56,38,28)); p.fill(poly([(14,90),(44,42),(74,90)]),PA); p.line([(10,84,1),(44,42,1),(78,84,1)],4,(56,38,28)); p.save(O+'ui/hud/slices/popover_pointer.png',(88,74),0,.2)
def glyphs(p,t,cx,y,size,font,sp=0,arc=0,skew=0):
    """휘어진 글자 줄을 한 윤곽으로"""
    f=skia.Font(skia.Typeface.MakeFromFile(font),size); g=f.textToGlyphs(t); w=f.getWidths(g); T=sum(w)+sp*(len(t)-1); x=cx-T/2; o=skia.Path()
    for G,wd in zip(g,w):
        P=f.getPath(G)
        if P: m=x+wd/2; k=(m-cx)/(T/2); mt=skia.Matrix(); mt.setTranslate(-wd/2,0); mt.postRotate(math.degrees(math.atan(2*arc*k/(T/2)))); mt.postTranslate(m,y+arc*k*k); P.transform(mt); o.addPath(P)
        x+=wd+sp
    return o
def logo():
    p=Pic(8,1024,1046,2); r=p.rnd; cy=512; X=lambda R:poly([(512+R*math.sin(math.radians(60*i))*.93,cy-R*math.cos(math.radians(60*i))) for i in range(6)])
    o=X(494); i=X(440); p.fill(i,'#dfe6d6'); K=p.c; K.save(); K.clipPath(i,True)
    g=skia.GradientShader.MakeLinear([skia.Point(0,80),skia.Point(0,620)],[col('#8fb3bb'),col('#cfdcc9'),col('#f2dca4')]); K.drawPaint(skia.Paint(Shader=g))
    for k in range(9): x,y=r.uniform(100,900),r.uniform(130,420); p.fill(oval(x,y,r.uniform(80,170),r.uniform(12,26)),(250,246,230),120,10)
    for k in range(16): x,y=r.uniform(120,820),r.uniform(110,330); p.pen([(x,y),(x+60,y-2),(x+r.uniform(90,160),y+1)],2,(90,120,126),90)
    u=2.3
    for x,y,w,h in((200,640,190,150),(840,640,200,170),(400,640,170,130),(640,645,170,140)): peak(p,x,y,w,h,'#dadbd0','#b7bfbd','#8f9ca4','#bfc49c',u*.7,245,0,4,.7)
    p.wash(curve([(60,650),(300,628),(520,640),(760,622),(980,650),(1000,1000,1),(40,1000,1)]),'#b9b47c',255,.12,.2,'#a39c5c',(0,1),u,12)
    woods(p,80,960,668,90,'#7c927a','#53705f',17,u*.7,245,10,.5)
    for x,y,h in((170,760,250),(255,730,190),(330,712,140),(860,760,260),(775,730,190),(700,712,130),(110,830,240),(925,830,240)): fir(p,x,y,h,'#6d8763','#354c40',u*.85)
    p.wash(curve([(40,800),(300,752),(600,748),(990,800),(1000,1040,1),(40,1040,1)]),'#c3b87c',235,.12,.1,'#9d9558',(0,1),u,10)
    p.c.save(); a_tent(p,452,806,150,u=2.2); p.c.restore(); flame(p,700,800,96,2)
    for k in range(34): grass(p,r.uniform(150,880),r.uniform(800,930),1.2,(96,98,56),2)
    K.restore()
    ringp=skia.Op(o,i,skia.PathOp.kDifference_PathOp); p.wash(ringp,WD,255,.18,.4,WD2,(.3,1),3,16); K.save(); K.clipPath(ringp,True)
    V=[(512+467*math.sin(math.radians(60*k))*.93,cy-467*math.cos(math.radians(60*k))) for k in range(6)]
    for a,b in zip(V,V[1:]+V[:1]):
        d=math.hypot(b[0]-a[0],b[1]-a[1]); nx,ny=-(b[1]-a[1])/d,(b[0]-a[0])/d
        for k in range(16): t=r.uniform(0,.85); q=r.uniform(-24,24); l=r.uniform(.06,.2); p.pen([(a[0]+(b[0]-a[0])*z+nx*q,a[1]+(b[1]-a[1])*z+ny*q) for z in(t,t+l/2,t+l)],r.uniform(1.5,3.2),r.choice([(64,42,28),(64,42,28),(190,146,98)]),150)
    K.restore(); p.pen(o,6,(50,34,26)); p.pen(i,4.5,(50,34,26))
    for k,(x,y) in enumerate(V):
        K.save(); K.translate(x,y); K.rotate(60*k); q=poly([(-74,34),(0,-8-34),(74,34),(58,66),(0,32),(-58,66)]); p.wash(q,BR,255,.14,.4,BR2,(.4,1),3,6); p.pen(q,4.5,(56,40,26)); p.pen([(-62,34),(0,-30),(62,34)],2.4,(246,224,166),200)
        for a,b in((-44,40),(0,6),(44,40)): p.fill(oval(a,b,8),(240,212,146)); p.line(oval(a,b,8),2.4,(70,48,28))
        K.restore()
    # 이름
    t=glyphs(p,'WildCamp',508,330,190,HERE+'fonts/BerkshireSwash-Regular.ttf',3,40); s=skia.Path(t); s.offset(7,11); p.line(s,34,(48,32,22)); p.fill(s,(48,32,22)); p.line(t,28,(62,42,28)); p.line(t,17,(120,80,44)); p.fill(t,(120,80,44)); 
    p.wash(t,'#f3d68e',255,.07,.45,'#cf8f3c',(0,1),1.6,10); q=skia.Path(t); q.offset(-3,-5); d=skia.Op(t,q,skia.PathOp.kDifference_PathOp); p.dim(d,(170,110,60),120,1); q.offset(6,10); d=skia.Op(t,q,skia.PathOp.kDifference_PathOp); p.fill(d,(255,246,212),190,.8)
    # 띠
    for f in(1,-1):
        Z=lambda x:512+f*(x-512); q=poly([(Z(96),826),(Z(6),800),(Z(48),866),(Z(14),930),(Z(150),934),(Z(150),846)]); p.wash(q,'#7d2f2a',255,.14,.35,'#5e2220',(0,1),2.4,5); p.pen(q,4.5); q=poly([(Z(92),906),(Z(150),934),(Z(150),898)]); p.fill(q,(58,24,22)); p.pen(q,3.5)
    b=curve([(90,816,1),(300,852),(512,862),(724,852),(934,816,1),(934,906,1),(724,944),(512,954),(300,944),(90,906,1)],True,.17); p.wash(b,'#a3423a',255,.13,.35,'#87302c',(0,1),2.4,12); p.pen(b,5)
    for dy in(12,78): p.pen([(104,822+dy),(300,854+dy),(512,864+dy),(724,854+dy),(920,822+dy)],2.2,(226,170,130),170)
    t=glyphs(p,'SURVIVE · FORAGE · CAMP',512,927,50,HERE+'fonts/IMFeENsc28P.ttf',4,-34); p.line(t,4,(76,26,24)); p.fill(t,(250,234,198))
    p.save(O+'ui/slices/logo_badge.png',(1024,1046),.25,.35)
def ribbon():
    p=Pic(2,702,161,2); u=2.4
    for f in(0,1):
        X=lambda x:702-x if f else x
        q=poly([(X(6),42),(X(124),42),(X(124),150),(X(6),150),(X(40),97)]); p.wash(q,'#d8c092',255,.12,.4,'#b99764',(0,1),u,6); p.pen(q,1.5*u); q=poly([(X(78),120),(X(126),120),(X(126),150)]); p.fill(q,(108,78,48)); p.pen(q,1.2*u)
    q=curve([(74,12,1),(220,7),(351,9),(490,6),(628,12,1),(630,118,1),(490,122),(351,119),(220,123),(72,118,1)],True,.1); parch(p,q,702,130,u,PA,110); p.pen(q,1.7*u); p.line(rr(88,22,526,86,3),.8*u,(146,108,66),140); p.save(O+'ui/slices/ribbon_badge.png',(702,161),.3,.3)
def boardbg():
    p=Pic(12,1344,756,2); paper(p); r=p.rnd
    for x,y,w,h in((90,150,120,70),(190,162,90,50),(1230,150,130,80),(1130,164,90,46)): peak(p,x,y,w,h,'#e6dabb','#cdbf9d','#b7a98c','#e6d8b4',.8,150,0,4,.5)
    for x,y,h in((40,500,130),(92,520,100),(20,560,120),(1300,500,140),(1250,524,104),(1326,566,120)): fir(p,x,y,h,'#b9b48c','#97987a',.9,150)
    f=skia.Path().addRect(skia.Rect.MakeWH(1344,756)); p.fill(f,(243,230,200),70); hexes(p,46,62); orn(p); p.save(O+'combat/combat_hex_bg.png',(1920,1080),.4,.3)
RED='#a3423a'
def bracket(fn,fx,fy):
    p=Pic(3,200,200,2); p.c.translate(100,100); p.c.scale(fx,fy); p.c.translate(-100,-100); q=curve([(14,14,1),(150,14),(168,32),(150,54),(62,58),(56,150),(34,170),(14,150)],True,.12)
    p.wash(q,RED,255,.12,.35,'#7a2d29',(.6,.6),3,5); p.pen(q,6); p.fill(oval(36,36,9),(240,212,146)); p.line(oval(36,36,9),3,SEP); p.save(O+'combat/slices/'+fn,(200,200),.4,.3)
def square():
    p=Pic(5,512,514,2)
    for x,y,a,b in((0,0,1,1),(512,0,-1,1),(0,514,1,-1),(512,514,-1,-1)): q=curve([(x+a*u,y+b*v,1) for u,v in((14,14),(150,14),(170,34),(150,56),(58,58),(56,150),(34,170),(14,150))],True,.05); p.wash(q,RED,255,.12,.35,'#7a2d29',(0,1),3,5); p.pen(q,6)
    p.save(O+'combat/slices/target_bracket.png',(512,514),.4,.3)
def ring_hex(fn,c,d,w=512,h=590,gems=False):
    p=Pic(4,w,h,2); X=lambda R:poly([(w/2+R*math.sin(math.radians(60*i))/.866,h/2-R/.866*math.cos(math.radians(60*i))*(h/w*.866)) for i in range(6)]); r=skia.Op(X(w/2-22),X(w/2-46),skia.PathOp.kDifference_PathOp)
    p.wash(r,c,255,.12,.4,d,(.4,1),3,12); p.pen(X(w/2-22),6); p.pen(X(w/2-46),4.4)
    if gems:
        for i in range(6): a=math.radians(60*i); x,y=w/2+(w/2-34)*math.sin(a)/.866,h/2-(w/2-34)/.866*math.cos(a)*(h/w*.866); x=min(max(x,26),w-26); p.wash(oval(x,y,17),BR,255,.12,.4,BR2,(.6,.6),2,3); p.pen(oval(x,y,17),4)
    p.save(O+'combat/'+fn,(w,h),.4,.3)
def die(n):
    p=Pic(20+n,1024,1024,1); u=5; p.cast(530,930,400,44,90); b=box(512,524,820,820,130); p.wash(b,'#b39a6e',255,.12,.4,'#7d6240',(.3,1),u,8); p.pen(b,13); f=box(505,492,776,752,118); p.wash(f,'#f3e7c9',255,.07,.3,'#dcc79c',(.6,.8),u,10); p.pen(f,8); d=205
    for i in range(7): x,y=p.rnd.uniform(160,780),p.rnd.uniform(160,800); p.pen([(x,y),(x+50,y+5),(x+100,y)],4,SEP,60)
    P={1:[(0,0)],2:[(-1,-1),(1,1)],3:[(-1,-1),(0,0),(1,1)],4:[(-1,-1),(1,-1),(-1,1),(1,1)],5:[(-1,-1),(1,-1),(-1,1),(1,1),(0,0)],6:[(-1,-1),(1,-1),(-1,0),(1,0),(-1,1),(1,1)]}[n]
    for x,y in P: q=oval(505+x*d,492+y*d,80 if n>1 else 118); p.wash(q,RED if n==1 else '#4f6b5c',255,.14,.5,'#6e2925' if n==1 else '#33493f',(.6,.8),u,5); p.pen(q,9)
    p.save(O+f'ui/dice/die_d6_{n}.png',(512,512),.5,.4)
def card(k,edge,fill):
    global WD; w,h=845,1184; p=Pic(9,w,h,1); g=(.055,.045,.89,.91) if k=='standard' else (.095,.062,.81,.876); x,y,W_,H_=g[0]*w,g[1]*h,g[2]*w,g[3]*h; o=rr(x+7,y+7,W_-14,H_-14,34); i=rr(x+36,y+36,W_-72,H_-72,18); K0=WD; WD=edge; wood(p,o,i,4,w,h,110); WD=K0; parch(p,i,w,h,4,fill)
    q=rr(x+58,y+58,W_-116,H_*.56,10); p.fill(q,(232,214,172),150); p.line(q,3.6,(126,92,58),190); p.pen([(x+90,y+H_*.67),(x+W_/2,y+H_*.668),(x+W_-90,y+H_*.67)],4,(126,92,58),200)
    p.c.save(); p.c.translate(x+4,y+4); brass(p,W_-8,H_-8,92,4); p.c.restore(); p.save(O+f'cards/frame_card_{k}.png',(w,h),.3,.25)
J=[(scene,()),(logo,()),(ribbon,()),(boardbg,()),(pointer,()),
 (frame,('ui/slices/panel_record.png',675,857,30,20,2.6,88)),(frame,('ui/hud/slices/panel_parchment.png',878,650,26,18,2.9,84)),(frame,('ui/hud/slices/popover_body.png',1011,679,24,18,3.1,66)),(frame,('ui/hud/slices/popover_frame.png',1011,725,24,18,3.1,66)),(frame,('ui/hud/slices/ribbon_navy.png',2404,238,30,20,3.4,84,False)),
 (pill,('ui/hud/slices/chip_effect.png',431,128,'#f6ead0',(150,112,68))),(pill,('ui/hud/slices/delta_up.png',735,222,'#e3e8c8',(110,130,78),(1,'#6f8f58'))),(pill,('ui/hud/slices/delta_down.png',735,222,'#f1dccb',(160,86,66),(0,'#a8483c')))]
for d,w,h,u in(('ui/slices/',740,196,4.3),('ui/hud/slices/',752,202,4.5)): J+=[(button,(d+'button_normal.png',w,h,'#f3e7c9',u)),(button,(d+'button_hover.png',w,h,'#e3b65c',u,'#7a5630')),(button,(d+'button_pressed.png',w,h,'#b98d58',u,WD2))]
for n,c in(('normal','#f3e7c9'),('hover','#e3b65c'),('pressed','#b98d58')): J.append((button,(f'ui/hud/slices/dock_{n}.png',1624,364,c,6.0,WD,(192,88))))
J+=[(bracket,(f'bracket_{n}.png',x,y)) for n,x,y in(('tl',1,1),('tr',-1,1),('bl',1,-1),('br',-1,-1))]+[(square,()),(ring_hex,('slices/reticle_hex.png','#d8aa48','#a8782c',510,585,True)),(ring_hex,('slices/target_reticle.png',RED,'#7a2d29',512,519))]+[(die,(i,)) for i in range(1,7)]+[(card,('standard',WD,PA)),(card,('gold','#b98a3c','#f6e4b4'))]
def go(j): j[0](*j[1])
if __name__=='__main__':
    from multiprocessing import Pool as MP
    L=[j for j in J if len(sys.argv)<2 or any(a in j[0].__name__+str(j[1]) for a in sys.argv[1:])]
    with MP(4) as P: P.map(go,L,1)
