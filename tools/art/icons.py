"""아이콘. 실행: python icons.py"""
from watercolor import *
import tiles as T, sys
Pic=Toned
from multiprocessing import Pool
A=OUT+'ui/'; K=16  # 작은 그림이라 잉크 선을 굵게
def heart(p,c='#e2453c',s=1,x=512,y=512):
    q=curve([(512,860,1),(230,600),(150,400),(260,220),(420,220),(512,330,1),(604,220),(764,220),(874,400),(794,600)]); m=skia.Matrix(); m.setScale(s,s,512,512); m.postTranslate(x-512,y-512); q.transform(m); p.shape(q,c,K,60*s); p.fill(oval(x-170*s,y-150*s,58*s,38*s,-35),(255,226,210),230)
def drop(p,c='#4aa3e0',x=512,y=540,s=1):
    q=curve([(512,130,1),(660,350),(770,580),(700,800),(512,880),(324,800),(254,580),(364,350)]); m=skia.Matrix(); m.setScale(s,s,512,512); m.postTranslate(x-512,y-540); q.transform(m); p.shape(q,c,K,60*s); p.line([(x-140*s,y+60*s),(x-120*s,y+150*s),(x-50*s,y+210*s)],34*s,(235,248,255),230)
def food(p):
    p.shape(limb((640,600,50),(740,700,36),(820,780,34)),'#fbf0d8',K,18); p.shape(oval(850,770,44,44),'#fbf0d8',K,14); p.shape(oval(806,836,44,44),'#fbf0d8',K,14); p.fill(limb((640,600,42),(740,700,28),(815,775,28)),'#fbf0d8')
    p.shape(curve([(250,250),(430,160),(620,230),(730,420),(730,600),(620,700),(430,670),(260,560),(180,400)]),'#d9803a',K,70); p.fill(curve([(290,310),(420,240),(520,270),(400,330),(320,420)]),(255,210,150),190,10)
def spoiled(p): # 식중독: 상한 고기와 세균
    p.c.save(); p.c.translate(60,-40); p.c.scale(.92,.92); food(p); p.c.restore()
    p.c.save(); p.c.translate(20,440); p.c.scale(.56,.56); germ(p,'#9bc04e'); p.c.restore()
def brain(p,c='#ec9fb0',x=512,y=512,s=1):
    q=oval(x,y,230*s,190*s)
    for a in range(9): q=skia.Op(q,oval(x+math.cos(a*.698)*240*s,y+math.sin(a*.698)*180*s,(105+(a%2)*18)*s),skia.PathOp.kUnion_PathOp)
    p.shape(q,c,K,60*s); f=lambda l:p.line([(x+u*s,y+v*s) for u,v in l],13*s,(150,66,86))
    f([(0,-270),(20,-150),(-20,-40),(20,80),(0,250)]); 
    for d in(-1,1): f([(d*90,-190),(d*190,-130),(d*130,-50),(d*230,10)]); f([(d*280,-60),(d*230,-80)]); f([(d*80,30),(d*170,80),(d*110,170),(d*220,170)])
def thermo(p,c='#e2453c'):
    b=skia.Op(box(512,430,170,640,85),oval(512,780,150),skia.PathOp.kUnion_PathOp); p.shape(b,'#fdf6e4',K,30); p.fill(oval(512,780,98),c); p.fill(box(512,600,70,400,35),c); p.fill(oval(478,750,24),(255,220,210),220)
    for y in(220,310,400): p.line([(560,y),(592,y)],14)
def germ(p,c='#9bc04e'):
    for a in range(9): t=a*.698; x,y=512+math.cos(t)*330,512+math.sin(t)*330; p.line([(512,512),(x,y)],44); p.line([(512,512),(x,y)],20,c); p.shape(oval(x,y,50),c,K*.8,14)
    p.shape(oval(512,512,240),c,K,64); 
    for x,y,r in((430,440,52),(590,560,64),(450,610,36),(600,400,30)): p.shape(oval(x,y,r),'#6f8f34',10,12)
def pack(p):
    p.shape(curve([(400,180),(430,110),(594,110),(624,180)]),'#7c4a2c',K,8); p.shape(box(512,250,560,130,64),'#8fa35c',K,30); p.shape(oval(250,250,58,66),'#c9cf94',K*.8,10); 
    p.shape(curve([(250,350),(290,290),(734,290),(774,350),(800,830),(740,900),(284,900),(224,830)]),'#b26f3d',K,60); p.shape(curve([(240,330),(784,330),(780,540),(512,610),(244,540)]),'#c98549',K,30); p.shape(box(512,740,330,220,40),'#a4632f',K,24); p.line("360,700 664,700",12)
    for x in(390,634): p.shape(box(x,500,54,200,14),'#7c4a2c',12,10); p.shape(box(x,560,74,60,12),'#f0c867',11,10)
def gear(p,c='#d9a24c'):
    q=oval(512,512,270)
    for i in range(8): q=skia.Op(q,box(512,190,130,150,26,0) if i==0 else rot(box(512,190,130,150,26),45*i),skia.PathOp.kUnion_PathOp)
    p.shape(q,c,K,46); p.shape(oval(512,512,130),'#fdf3dc',K,0,0,0)
def rot(q,a): q.transform(skia.Matrix().setRotate(a,512,512)); return q
def star(p,c='#f6bf3c',R=400,x=512,y=530):
    p.shape(curve([(x+(R if i%2==0 else R*.47)*math.sin(i*math.pi/5),y-(R if i%2==0 else R*.47)*math.cos(i*math.pi/5),1) for i in range(10)],True,.02),c,K,50)
def bolt(p,c='#ffc83a',x=512,y=512,s=1): p.shape(curve([(x+a*s,y+b*s,1) for a,b in((80,-410),(-250,60),(-40,60),(-110,400),(260,-110),(50,-110),(170,-410))],True,0),c,K,40*s)
def tent(p): a_tent(p,575,800,470,u=6)
def horn(p):
    p.shape(box(236,520,120,170,30),'#c98549',K,20); p.shape(curve([(280,430,1),(640,240,1),(640,800,1),(280,610,1)],True,.02),'#f0b04a',K,50); p.shape(oval(640,520,70,284),'#fbe3a8',K,30); p.shape(curve([(330,640,1),(420,680,1),(450,850),(360,860)]),'#c98549',K,14)
    for r,w in((130,24),(230,24)): p.line([(700+r*math.cos(a/10),520+r*1.15*math.sin(a/10)) for a in range(-9,10,3)],w,(217,80,63))
def prints(p):
    """흔적: 왼발과 오른발의 장화 자국"""
    def one_print(x,y,a,s,m):
        p.c.save(); p.c.translate(x,y); p.c.rotate(a); p.c.scale(s*m,s)
        p.shape(curve([(-20,-250),(70,-262),(128,-190),(126,-70),(84,40),(70,92,1),(-78,92,1),(-92,20),(-118,-90),(-96,-196)]),'#b26f3d',K,34)
        p.shape(curve([(-74,136,1),(72,136,1),(84,210),(40,268),(-34,268),(-82,212)]),'#b26f3d',K,24)
        for yy,w in((-170,74),(-100,82),(-30,70),(40,52)): p.line([(-w+4,yy+10),(4,yy-12),(w+4,yy+10)],26,INK,215)
        p.line([(-38,200),(42,200)],26,INK,215); p.c.restore()
    one_print(296,622,-10,1.36,1); one_print(728,402,12,1.36,-1)
def shield(p,c='#5f8fb0'):
    q=curve([(512,130,1),(660,210),(850,220,1),(836,520),(720,760),(512,900,1),(304,760),(188,520),(174,220,1),(364,210)],True,.12); p.shape(q,c,K,50); m=skia.Path(q); m.transform(skia.Matrix().setScale(.72,.72,512,500)); p.shape(m,'#e9d9a8',12,30); p.c.save(); p.c.clipPath(m,True); p.fill(skia.Path().addRect(skia.Rect.MakeLTRB(512,0,1024,1024)),c); p.c.restore(); p.line(m,12)
def terrain(p):
    q=curve([(512+400*math.sin(math.radians(60*i)),512-400*math.cos(math.radians(60*i)),1) for i in range(6)],True,.02); p.shape(q,'#b7cf62',K,40); p.c.save(); p.c.clipPath(q,True); p.line("160,820 380,700 460,560 700,520 900,420",110); p.line("160,820 380,700 460,560 700,520 900,420",80,(74,163,224)); p.c.restore(); T.pine(p,400,470,2.3,'#4c8544'); T.pine(p,650,840,2,'#3f7440'); p.line(q,K)
def pine2(p): T.pine(p,512,860,4,'#4c8544')
def basket(p):
    p.line([(230,520),(300,220),(512,130),(724,220),(794,520)],54); p.line([(230,520),(300,220),(512,130),(724,220),(794,520)],28,(178,111,61))
    for x,y,c in((330,440,'#e2453c'),(450,400,'#7d4fa0'),(570,400,'#e2453c'),(690,440,'#f0a53a'),(400,480,'#93b46a'),(620,480,'#7d4fa0')): p.shape(oval(x,y,78),c,K*.8,22)
    p.shape(curve([(170,500,1),(854,500,1),(770,860),(254,860)],True,.08),'#d9a25c',K,46); 
    for y in(600,700,790): p.line([(200+(y-500)*.22,y),(824-(y-500)*.22,y)],11,INK,170)
    for x in range(260,800,90): p.line([(x,510),(x+(512-x)*.16,850)],11,INK,170)
def lens(p):
    p.shape(limb((640,640,40),(830,830,56)),'#a4632f',K,24); p.shape(oval(430,430,300),'#f0b04a',K,40); p.shape(oval(430,430,220),'#cfeaf2',K,40,.2); p.line("300,400 340,320 420,280",30,(255,255,255),230)
def boot2(p):
    p.shape(curve([(330,170),(600,170,1),(590,480),(700,560),(860,620),(880,760),(330,760,1),(300,500)]),'#b26f3d',K,50); p.shape(box(600,800,600,90,30),'#5c3a24',K,14); p.shape(box(462,190,300,90,30),'#f1e2be',K,16)
    for i in range(3): p.line([(560+i*46,400+i*66),(470+i*46,430+i*66)],20,(255,240,205))
    for y in(300,470,640): p.line([(90,y),(250,y)],26,(217,80,63))
def arrow_badge(p,up):
    c='#57a05a' if up else '#d9503f'; p.shape(oval(512,512,400),c,K,54); q=curve([(512,240,1),(740,500,1),(610,500,1),(610,770,1),(414,770,1),(414,500,1),(284,500,1)],True,.02)
    p.shape(q if up else rot(q,180),'#fff4d8',K,24)
def moon(p): p.shape(curve([(600,150),(420,200),(300,360),(300,560),(420,740),(620,800),(800,720),(640,680),(520,540),(500,360)]),'#ffd866',K,40); p.line("690,250 860,250 700,400 870,400",36); p.line("690,250 860,250 700,400 870,400",14,(95,143,176)); p.line("560,120 650,120 566,200 656,200",28)
def bleed(p): drop(p,'#c9302c'); p.shape(box(512,650,360,110,40,-24),'#f6d9a6',K,16); p.shape(box(512,650,120,96,14,-24),'#fbeccb',10,8)
def stress(p): brain(p,'#c79ad6',480,560,.86); bolt(p,'#ffc83a',720,330,.62)
def snow(p):
    for w,c in((92,INK),(56,(140,205,238))):
        for i in range(6):
            t=math.radians(60*i); x,y=math.sin(t),-math.cos(t); p.line([(512,512),(512+x*380,512+y*380)],w,c)
            for s in(-1,1): u=t+s*.75; p.line([(512+x*230,512+y*230),(512+x*230+math.sin(u)*140,512+y*230-math.cos(u)*140)],w*.86,c)
def eye2(p):
    p.shape(curve([(90,520,1),(300,300),(512,240),(724,300),(934,520,1),(724,730),(512,780),(300,730)]),'#fdf6e4',K,40); p.shape(oval(512,510,190),'#8e6bb0',K,40); p.fill(oval(512,510,96),INK); p.fill(oval(450,440,42),(255,255,255)); 
    for a,b in(((200,520),(290,540)),((210,590),(300,590)),((820,520),(730,540))): p.line([a,b],14,(210,70,60))
    p.line("240,260 512,150 784,260",30,(110,80,130))
def hedge(p):
    for x,y,k in((330,640,250),(700,630,260),(512,760,330)): bush(p,x,y,k,'#7f9358','#46593a',6)
def iron(p):
    p.shape(curve([(330,120,1),(470,120,1),(560,480,1),(440,520,1)],True,0),'#c94f3c',K,14); p.shape(curve([(694,120,1),(554,120,1),(464,480,1),(584,520,1)],True,0),'#3f7d9b',K,14); p.shape(oval(512,650,250),'#c3ccd4',K,46); star(p,'#f6bf3c',160,512,660)
def river(p):
    q=oval(512,512,400); p.shape(q,'#4aa3e0',K,50); p.c.save(); p.c.clipPath(q,True)
    for y in(380,540,700): p.line([(80,y),(200,y-60),(330,y),(460,y-60),(590,y),(720,y-60),(850,y),(960,y-50)],40,(232,246,252))
    p.c.restore(); p.line(q,K)
def swords(p):
    for f in(1,-1):
        X=lambda x:512+f*(x-512); p.shape(curve([(X(180),140,1),(X(290),160,1),(X(700),610,1),(X(630),680,1),(X(190),260,1)],True,0),'#d5dde4',K,24); p.shape(limb((X(560),740,26),(X(760),550,26)),'#f0c867',K,12); p.shape(limb((X(690),670,30),(X(830),820,34)),'#8b4f2c',K,14)
def cloud(p):
    q=box(512,640,740,260,130)
    for x,y,r in((390,480,170),(600,430,210)): q=skia.Op(q,oval(x,y,r),skia.PathOp.kUnion_PathOp)
    p.shape(q,'#fdf6e4',K*1.6,50); p.line("370,560 480,670 680,430",80); p.line("370,560 480,670 680,430",44,(87,160,90))
def play(p): p.shape(curve([(270,170),(320,150),(830,480),(830,544),(320,874),(270,854)],True,.1),'#7fb055',K*1.6,60)
def dice2(p): p.shape(box(512,512,660,660,130,12),'#fff4d8',K*1.6,60); [p.fill(oval(x,y,66),(217,80,63)) for x,y in((360,400),(660,360),(512,512),(370,680),(670,630))]
def cup(p):
    for s in(-1,1): p.line([(512+s*200,300),(512+s*370,300),(512+s*330,480),(512+s*170,540)],78); p.line([(512+s*200,300),(512+s*370,300),(512+s*330,480),(512+s*170,540)],36,(240,190,70))
    p.shape(curve([(270,170,1),(754,170,1),(720,480),(570,620),(454,620),(304,480)]),'#f6bf3c',K*1.6,60); p.shape(box(512,700,100,170,10),'#e0a22e',K*1.6,16); p.shape(box(512,820,400,110,24),'#a4632f',K*1.6,18)
def door(p): p.shape(box(420,512,480,760,30),'#b26f3d',K*1.6,40); p.shape(box(420,512,330,610,16),'#8b4f2c',K,14); p.fill(oval(530,530,34),(246,200,90)); q=curve([(620,440,1),(760,440,1),(760,330,1),(950,512,1),(760,694,1),(760,584,1),(620,584,1)],True,0); p.shape(q,'#e2684f',K*1.6,24)
I=dict(icon_hp=heart,icon_food=food,icon_water=drop,icon_stress=brain,icon_debuff_infection=germ,icon_debuff_food_poisoning=spoiled,icon_body_temp=thermo,icon_bag=pack,icon_menu=gear,icon_ap=bolt,icon_attack=swords,icon_flee=boot2,icon_forage=basket,icon_search=lens,icon_buff_stat_up=lambda p:arrow_badge(p,1),icon_debuff_stat_down=lambda p:arrow_badge(p,0),icon_buff_well_rested=moon,icon_debuff_bleeding=bleed,icon_debuff_high_stress=stress,icon_debuff_hypothermia=snow,icon_debuff_restless=eye2,icon_passive_cover=hedge,icon_passive_ironman=iron,icon_passive_river=river,icon_passive_shelter=tent)
H=dict(icon_ap=star,icon_bag=pack,icon_defense=shield,icon_food=food,icon_hp=heart,icon_menu=gear,icon_noise=horn,icon_shelter=tent,icon_stress=brain,icon_terrain=terrain,icon_traces=prints,icon_water=drop)
M=dict(icon_autosave=cloud,icon_continue=play,icon_new_game=dice2,icon_quit=door,icon_records=cup,icon_settings=lambda p:gear(p))
def one(a):
    d,n,f=a; p=Pic(sum(map(ord,n)),ss=1); q=.86; p.c.translate(512*(1-q),512*(1-q)); p.c.scale(q,q); {'i':I,'h':H,'m':M}[d][n](p)
    p.save(A+{'i':'icons/','h':'hud/slices/','m':'slices/'}[d]+n+'.png',(256,256) if d!='m' else (160,160),1.6,.7,sticker=14 if d!='m' else 0)
def fire(p,s=1):
    S=lambda l:[(x*s,y*s)+tuple(k) for x,y,*k in l]
    for a,b in(((60,330),(330,400)),((60,400),(330,330))): p.shape(limb((a[0]*s,a[1]*s,30*s),(b[0]*s,b[1]*s,30*s)),'#8b5a34',9,12)
    p.shape(curve(S([(196,0,1),(270,110),(300,90,1),(330,230),(280,350),(120,350),(60,230),(100,120,1),(130,160)])),'#f0672f',10,26,.2); p.shape(curve(S([(196,130,1),(250,230),(240,340),(150,340),(136,240)])),'#ffd24a',6,14,.1)
def go(a): a[0](*a[1])
if __name__=='__main__':
    J=[(one,((d,n,None),)) for d,s in(('i',I),('h',H),('m',M)) for n in s]
    if len(sys.argv)>1: J=[(one,((d,n,None),)) for d,s in(('i',I),('h',H),('m',M)) for n in s if n in sys.argv[1:]]
    with Pool(4) as P: P.map(go,J,1)
