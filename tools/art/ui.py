from ink import *
from multiprocessing import Pool
import sys
A=OUT+'ui/'; WOOD='#b98350'; CREAM='#fbf1da'; PINE='#2f504b'
def rr(x,y,w,h,r): p=skia.Path(); p.addRoundRect(skia.Rect.MakeXYWH(x,y,w,h),r,r); return p
def frame(fn,w,h,r=40,band=26,fill=CREAM,wood=WOOD,ink=9,screws=True,inner=True):
    """단순한 틀: 잉크 선, 나무 띠, 안쪽 면"""
    p=Pic(len(fn),w,h,1); m=ink/2+3
    p.shape(rr(m,m,w-2*m,h-2*m,r),wood,ink,band*.7,.34,.4)
    k=m+band; p.shape(rr(k,k,w-2*k,h-2*k,max(8,r-band*.7)),fill,ink*.72,0,0,0)
    if inner: q=k+band*.62; p.line(rr(q,q,w-2*q,h-2*q,max(6,r-band)),ink*.42,(150,104,62),120)
    if screws:
        for x in(m+band*.75,w-m-band*.75):
            for y in(m+band*.75,h-m-band*.75): p.shape(oval(x,y,band*.46),'#f0c867',ink*.6,5)
    p.save(A+fn,(w,h),.7,.2)
def button(fn,w,h,c,lip,ink=14,down=0,r=46,socket=None,sc='#fff6df'):
    p=Pic(len(fn),w,h,1); m=ink/2+4; L=22
    p.shape(rr(m,m+(L*.6 if down else 0),w-2*m,h-2*m-(L*.6 if down else 0),r),lip,ink,0,0,0)
    f=rr(m+ink*.4,m+ink*.4+(L*.6 if down else 0),w-2*m-ink*.8,h-2*m-L-ink*.4-(L*.2 if down else 0),r-6); p.shape(f,c,ink*.55,20,.16,.6 if not down else .1)
    if socket: x,s=socket; p.shape(rr(x-s,h/2-s-6,2*s,2*s,26),sc,ink*.6,0,0,0)
    p.save(A+fn,(w,h),.7,.2)
def pill(fn,w,h,c,edge,arrow=None):
    p=Pic(len(fn),w,h,1); p.shape(rr(7,7,w-14,h-14,h/2-7),edge,11,10,.3,.3); p.shape(rr(24,24,w-48,h-48,h/2-24),c,7,0,0,0)
    if arrow:
        u=arrow[0]=='u'; q=[(118,58,1),(168,114,1),(138,114,1),(138,166,1),(98,166,1),(98,114,1),(68,114,1)]; p.shape(curve([(x,y if u else h-y,1) for x,y,_ in q]),arrow[1],9,14)
    p.save(A+fn,(w,h),.6,.3)
def bracket(fn,fx,fy):
    p=Pic(3,200,200,2); p.c.translate(100,100); p.c.scale(fx,fy); p.c.translate(-100,-100)
    p.shape(curve([(14,14,1),(150,14),(168,32),(150,54),(62,58),(56,150),(34,170),(14,150)],True,.12),'#e2553f',11,12); p.fill(oval(36,36,9),(255,240,210)); p.line(oval(36,36,9),5); p.save(OUT+'combat/slices/'+fn,(200,200),.8,.6)
def ring_hex(fn,c,w=512,h=590,sparks=False):
    p=Pic(4,w,h,2); q=curve([(w/2+(w/2-34)*math.sin(math.radians(60*i))/.866,h/2-(w/2-34)/.866*math.cos(math.radians(60*i)),1) for i in range(6)],True,.03)
    p.line(q,34); p.line(q,18,c)
    if sparks:
        for i in range(6): a=math.radians(60*i+30); x,y=w/2+(w/2-34)*math.cos(a-math.pi/2+0),h/2+(w/2-34)*math.sin(a-math.pi/2); p.shape(oval(x,y,20),'#ffd66b',8,6)
    p.save(OUT+'combat/'+fn,(w,h),.8,.6)
def jobs():
    yield frame,('hud/slices/panel_parchment.png',878,650,46,15,CREAM,WOOD,8,False)
    yield frame,('hud/slices/popover_body.png',1011,679,50,18,CREAM,WOOD,9,False)
    yield frame,('hud/slices/popover_frame.png',1011,725,50,18,CREAM,WOOD,9,False)
    yield frame,('hud/slices/ribbon_navy.png',2404,238,48,24,PINE,WOOD,10,True,False)
    yield frame,('slices/panel_record.png',675,857,56,28)
    for d,w,h in(('slices/',740,196),('hud/slices/',752,202)):
        yield button,(d+'button_normal.png',w,h,'#f6e3b8','#c08d52'); yield button,(d+'button_hover.png',w,h,'#f8c954','#c4832c'); yield button,(d+'button_pressed.png',w,h,'#a86f3c','#7c4c28',14,1)
    s=(192,92)
    yield button,('hud/slices/dock_normal.png',1624,364,'#f6e3b8','#c08d52',18,0,64,s); yield button,('hud/slices/dock_hover.png',1624,364,'#f8c954','#c4832c',18,0,64,s); yield button,('hud/slices/dock_pressed.png',1624,364,'#a86f3c','#7c4c28',18,1,64,s,'#e6cfa4')
    yield pill,('hud/slices/chip_effect.png',431,128,'#fdeccb','#d99e55'); yield pill,('hud/slices/delta_up.png',735,222,'#f4f7dc','#7fae5a',('u','#57a05a')); yield pill,('hud/slices/delta_down.png',735,222,'#fdeadb','#d9775a',('d','#d9503f'))
    yield pointer,(); yield ribbon,(); yield bg,()
    for n,x,y in(('tl',1,1),('tr',-1,1),('bl',1,-1),('br',-1,-1)): yield bracket,(f'bracket_{n}.png',x,y)
    yield ring_hex,('slices/reticle_hex.png','#f3c14f',510,585); yield ring_hex,('slices/target_reticle.png','#e2553f',512,519,False); yield square,()
    for i in range(1,7): yield die,(i,)
    yield card,('standard',WOOD,CREAM); yield card,('gold','#e9b23c','#fff3cf')
def pointer():
    p=Pic(1,88,74,2); p.fill(curve([(-4,80,1),(44,8,1),(92,80,1)],True,0),WOOD); p.line([(-6,76,1),(44,10,1),(94,76,1)],9); p.fill(curve([(14,90,1),(44,46,1),(74,90,1)],True,0),CREAM); p.line([(10,84,1),(44,42,1),(78,84,1)],6); p.save(A+'hud/slices/popover_pointer.png',(88,74),0,.3)
def ribbon():
    p=Pic(2,702,161,2); 
    for f in(0,1):
        X=lambda x:702-x if f else x
        p.shape(curve([(X(8),44,1),(X(120),44,1),(X(120),150,1),(X(8),150,1),(X(44),97,1)],True,0),'#c94f3c',9,14)
        p.shape(curve([(X(78),120,1),(X(128),120,1),(X(128),150,1)],True,0),'#7e2c25',7,0)
    p.shape(rr(74,10,554,110,16),'#e2684f',9,16); p.shape(rr(92,24,518,82,10),CREAM,5,0,0,0); p.save(A+'slices/ribbon_badge.png',(702,161),.6,.4)
def square():
    p=Pic(5,512,514,2)
    for x,y,a,b in((0,0,1,1),(512,0,-1,1),(0,514,1,-1),(512,514,-1,-1)): p.shape(curve([(x+a*u,y+b*v,1) for u,v in((14,14),(150,14),(170,34),(150,56),(58,58),(56,150),(34,170),(14,150))],True,.05),'#e2553f',11,12)
    p.save(OUT+'combat/slices/target_bracket.png',(512,514),.8,.6)
def die(n):
    p=Pic(20+n); p.shape(box(512,520,820,820,150),'#caa26a',20,0,0,0); p.shape(box(512,500,800,780,140),'#fff4d8',16,50,.22,.4); d=205
    P={1:[(0,0)],2:[(-1,-1),(1,1)],3:[(-1,-1),(0,0),(1,1)],4:[(-1,-1),(1,-1),(-1,1),(1,1)],5:[(-1,-1),(1,-1),(-1,1),(1,1),(0,0)],6:[(-1,-1),(1,-1),(-1,0),(1,0),(-1,1),(1,1)]}[n]
    for x,y in P: p.shape(oval(512+x*d,500+y*d,82 if n>1 else 120),'#d9503f' if n==1 else '#3f7d6b',14,24,.3,.3)
    p.save(A+f'dice/die_d6_{n}.png',(512,512),1,.35)
def card(k,edge,fill):
    w,h=845,1184; p=Pic(9,w,h,1); g=(.055,.045,.89,.91) if k=='standard' else (.095,.062,.81,.876); x,y,W,H=g[0]*w,g[1]*h,g[2]*w,g[3]*h
    p.shape(rr(x+7,y+7,W-14,H-14,54),edge,13,20,.3,.35); p.shape(rr(x+34,y+34,W-68,H-68,34),fill,8,0,0,0); a=.105 if k=='standard' else .14
    p.fill(rr(x+58,y+58,W-116,H*.56,26),(240,222,184),130); p.line(rr(x+58,y+58,W-116,H*.56,26),6,(150,104,62),170); p.line([(x+90,y+H*.67),(x+W-90,y+H*.67)],5,(150,104,62),150)
    p.save(OUT+f'cards/frame_card_{k}.png',(w,h),.7,.22)
def bg():
    import tiles as T
    w,h=1344,756; p=Pic(12,w,h,1.5); r=p.rnd; p.fill(rr(0,0,w,h,0),'#f7edd2'); 
    for i in range(16): p.fill(T.blob(r,r.uniform(0,w),r.uniform(0,h),200,100),r.choice([(240,222,180),(252,246,228)]),110,24)
    for q in range(-1,19):
        for s in range(-1,14):
            R=46; x,y=(q+.5*(s%2))*R*1.732,s*R*1.5; p.line(curve([(x+R*math.sin(math.radians(60*i)),y-R*math.cos(math.radians(60*i)),1) for i in range(6)],True,0),2.4,(196,164,112),75)
    for x0,s in((0,1),(w,-1)):
        X=lambda v:x0+s*v
        for d,yy,hh,c in((0,150,70,'#d6dcc0'),(0,190,46,'#c2cfa2')): p.shape(curve([(X(-20),yy+40,1),(X(-10),yy-hh*.4),(X(90),yy-hh),(X(190),yy-hh*.3),(X(300),yy+36,1),(X(140),yy+46)]),c,4,10,.12,.2)
        p.shape(curve([(X(-30),h+30,1),(X(-30),h-120),(X(110),h-96),(X(230),h-40),(X(330),h+30,1)]),'#cddb94',4,16,.14,.3)
        p.c.save(); p.c.scale(.62,.62)
        for a,b,z in((30,190,1.2),(92,206,1),(150,214,.8),(24,h-86,1.3),(96,h-66,1.05)): T.pine(p,X(a)/.62,b/.62,z,'#86ad78')
        for a,b in((170,h-44),(226,h-24),(200,226)): T.tuft(p,X(a)/.62,b/.62,(140,170,90),1.2)
        p.c.restore()
    p.fill(rr(0,0,w,h,0),(250,242,222),84); p.save(OUT+'combat/combat_hex_bg.png',(1920,1080),1,.3)
def go(j): j[0](*j[1])
if __name__=='__main__':
    with Pool(4) as P: P.map(go,[j for j in jobs() if len(sys.argv)<2 or any(a in str(j[1])+j[0].__name__ for a in sys.argv[1:])],1)
