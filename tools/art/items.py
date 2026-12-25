"""아이템, 유물, 빠른 사용 아이콘, 장비 칸. 실행: python items.py axe"""
from watercolor import *
from multiprocessing import Pool
from PIL import Image
import icons as IC, tiles as T, sys, io
Pic=Toned
K=15; N_=OUT; W1='#b26f3d'; W2='#8b5a34'; ST='#cfd8df'; GL='#cfe9ee'
def poly(*q,k=0): return curve([(x,y,1) for x,y in q],True,k)
def turn(p,a,x=512,y=512): p.c.translate(x,y); p.c.rotate(a); p.c.translate(-x,-y)
def ins(p,q,f): p.c.save(); p.c.clipPath(q,True); f(); p.c.restore(); p.line(q,K)
def bottle(p,c,cap,lab=None,mark=None,lv=430,glass=GL,w=150):
    q=curve([(450,250),(450,330),(512-w,430),(512-w,860),(512-w+40,900),(512+w-40,900),(512+w,860),(512+w,430),(574,330),(574,250)],True,.12); p.shape(q,glass,K,30)
    if c: ins(p,q,lambda:(p.fill(poly((200,lv),(420,lv-14),(620,lv+12),(830,lv),(830,950),(200,950)),c),p.line([(300,lv+2),(512,lv-6),(724,lv+4)],9,(255,255,255),170)))
    p.shape(box(512,215,170,110,22),cap,K,20); p.line([(512-w+44,480),(512-w+44,640)],22,(255,255,255),200)
    if lab: p.shape(box(512,680,2*w+6,210,10),lab,K*.8,16,.2)
    if mark=='+': p.shape(poly((484,600),(540,600),(540,652),(592,652),(592,708),(540,708),(540,760),(484,760),(484,708),(432,708),(432,652),(484,652)),'#d9503f',8,0,0,0)
    if mark=='~': p.fill(oval(470,690,20),INK); p.fill(oval(554,690,20),INK); p.fill(oval(512,660,74,60),INK); p.fill(oval(484,660,17),(250,240,215)); p.fill(oval(540,660,17),(250,240,215)); p.fill(box(512,718,60,36,8),INK)
    if mark=='o': p.shape(oval(480,680,40,26,-20),'#ffffff',8,6); p.shape(oval(556,694,40,26,20),'#e2684f',8,6)
    if mark=='=': p.line([(420,650),(604,650)],14,(120,90,60)); p.line([(420,700),(560,700)],14,(120,90,60))
def water_bottle(p): bottle(p,(86,176,226),'#3f7d9b',lv=400)
def polluted_water(p): bottle(p,(150,150,70),'#7c5a3a',lv=440,mark='~',lab='#f1dfa8')
def empty_bottle(p): bottle(p,None,'#c98549')
def antibiotics(p): bottle(p,(236,226,196),'#fdf6e4','#fdf6e4','+',400,'#e39a4a',180)
def painkiller(p): bottle(p,None,'#e2684f','#fdf6e4','o',400,'#fdf6e4',190)
def disinfectant(p): bottle(p,(120,196,150),'#f6bf3c','#fdf6e4','+',400)
def purification_tablet(p):
    p.shape(box(500,520,520,640,40,-10),'#6fb0c9',K,40); turn(p,-10,500,520)
    for i in range(6): x,y=390+(i%2)*220,330+(i//2)*190; p.shape(oval(x,y,82,70),'#dff1f4',K*.7,14); p.shape(oval(x,y,48,42),'#ffffff',8,10)
def energy_drink(p):
    turn(p,8); p.shape(curve([(326,250),(344,190,1),(680,190,1),(698,250)]+[(698,800),(676,868),(512,890),(348,868),(326,800)],True,.1),ST,K,40)
    p.shape(curve([(326,276,1),(512,304),(698,276,1),(698,776,1),(512,806),(326,776,1)],True,.17),'#3f9a72',K,46); p.shape(oval(512,186,170,46),'#e6ecf0',K,10); p.shape(oval(512,186,134,30),'#aeb9c1',8,8); p.shape(oval(540,178,56,18,-6),'#e6ecf0',7,2); p.fill(oval(478,194,24,11),INK)
    p.line([(388,376),(388,650)],22,(255,255,255),190); p.shape(poly((590,370),(430,580),(516,580),(456,740),(640,510),(548,510),(620,370)),'#f6bf3c',K*.8,10)
def hand_pump(p):
    turn(p,16); p.line([(512,150),(512,420)],44); p.line([(512,150),(512,420)],20,(207,216,223)); p.shape(box(512,130,330,76,34),W1,K,18); p.line([(390,116),(600,116)],12,(255,255,255),120)
    q=curve([(590,500),(730,500),(760,530),(760,640)],False,.16); p.line(q,84); p.line(q,54,(110,120,128)); p.shape(box(760,650,96,40,10),'#c98549',K*.8,6)
    p.shape(box(512,600,190,440,18),'#7fb4c8',K,40); p.line([(456,470),(456,720)],22,(255,255,255),200); p.shape(box(512,392,240,80,18),'#c98549',K,12); p.shape(box(512,812,240,80,18),'#c98549',K,12); p.shape(box(512,900,92,96,14),'#6e7880',K,14)
    p.c.rotate(-16,760,740); p.shape(curve([(748,716,1),(790,790),(748,830),(706,790)],True,.17),'#4f9fc4',K*.7,8); p.line([(730,780),(732,800)],10,(255,255,255),210)
def bandage(p):
    p.shape(curve([(420,560),(860,600,1),(900,760,1),(480,850)],True,.1),'#f3e3c0',K,20); p.shape(curve([(200,360),(200,700),(330,800),(500,800),(600,700),(600,360)],True,.14),'#fbf1da',K,40); p.shape(oval(400,350,204,120),'#fdf6e4',K,14); p.line(oval(400,350,130,74),10); p.line(oval(400,350,64,34),10); p.fill(oval(400,350,24,14),INK)
    for y in(480,580,680): p.line([(214,y),(300,y+50),(410,y+62)],7,INK,90)
    p.shape(poly((470,560),(530,560),(530,610),(580,610),(580,666),(530,666),(530,716),(470,716),(470,666),(420,666),(420,610),(470,610)),'#d9503f',9,0,0,0)
def branch(p):
    for a,b,r in(((170,760),(850,420),34),((190,480),(840,700),32),((260,850),(720,250),30)): p.shape(limb((*a,r),(*b,r*.7)),W1,K,20); p.shape(oval(*a,r*1.02),'#e8c48c',10,6)
    p.shape(limb((650,520,18),(700,380,12)),W1,K*.8,8); p.shape(curve([(700,390),(720,300),(800,280,1),(780,370)]),'#7da653',10,12); p.shape(curve([(830,430),(870,350),(950,360,1),(910,440)]),'#7da653',10,12)
def wood_log(p):
    for x,y in((330,680),(690,680),(510,400)): p.shape(curve([(x-150,y-130),(x+120,y-170),(x+250,y-60),(x+230,y+100),(x-20,y+150)],True,.14),W2,K,30); p.shape(oval(x-50,y+6,140,146),'#ecc890',K,20); p.line(oval(x-50,y+6,90,94),9,(150,96,50)); p.line(oval(x-50,y+6,44,46),9,(150,96,50))
def stone(p): p.shape(curve([(190,720),(230,440),(420,270),(640,290),(820,480),(850,720),(700,820),(340,830)]),'#aeb6bd',K,90); p.line("420,280 470,430 400,560",11,INK,150); p.line("470,430 620,480",11,INK,150); p.fill(oval(340,470,50,28,-40),(255,255,255),130)
def flint(p): p.shape(curve([(180,640),(300,380,1),(520,330,1),(640,520),(560,760,1),(300,800,1)],True,.05),'#5e6b78',K,50); p.line("300,390 400,560 300,790",9,(180,196,206)); p.line("400,560 630,520",9,(180,196,206)); p.shape(poly((610,560),(860,430),(900,520),(650,660)),ST,K,20); [p.shape(IC_star(x,y,r),'#ffc83a',9,8) for x,y,r in((700,330,64),(830,250,44),(590,230,40))]
def IC_star(x,y,R): return curve([(x+(R if i%2==0 else R*.42)*math.sin(i*math.pi/4),y-(R if i%2==0 else R*.42)*math.cos(i*math.pi/4),1) for i in range(8)],True,0)
def rope(p):
    for y in(700,600,500): p.shape(oval(500,y,330,170),'#d9b071',K,30); p.shape(oval(500,y-6,190,84),'#8a6236',K*.8,0,0,0)
    for a in range(0,360,20): t=math.radians(a); p.line([(500+200*math.cos(t),494+94*math.sin(t)),(500+318*math.cos(t+.16),500+160*math.sin(t+.16))],8,INK,140)
    p.shape(limb((760,560,40),(900,720,38),(820,860,34)),'#d9b071',K,20); p.line("800,850 770,910",12); p.line("826,870 820,930",12); p.line("850,850 880,900",12)
def duct_tape(p): p.shape(oval(512,560,350,330),'#8f9ba6',K,60); p.shape(oval(512,520,350,310),'#b9c4cc',K,30); p.shape(oval(512,520,170,150),'#d9a866',K,0,0,0); p.shape(oval(512,540,136,116),'#fdf3dc',10,0,0,0); p.shape(poly((770,700),(940,770),(890,880),(690,800)),'#b9c4cc',K,14)
def scrap_metal(p): p.shape(poly((170,420),(560,260),(640,520),(260,700)),'#9aa6b0',K,40); p.shape(poly((420,480),(860,430),(820,790),(480,840)),'#c4703c',K,40); p.shape(IC.rot(box(512,512,10,10),0),'#ffffff',0,0,0,0); [p.shape(oval(x,y,24),'#e6ecf0',9,6) for x,y in((240,450),(540,330),(490,540),(790,490),(770,740),(520,780))]; g=oval(330,770,110); p.shape(g,'#cfd8df',K,20); p.shape(oval(330,770,44),'#fdf3dc',K*.8,0,0,0)
def cloth(p):
    for i,c in enumerate(('#7fa7b8','#e8d9b4','#d98a6a')): p.shape(curve([(200,760-i*130),(230,640-i*130),(780,600-i*130),(830,700-i*130),(800,800-i*130),(260,850-i*130)],True,.1),c,K,26); p.line([(260,740-i*130),(780,690-i*130)],8,INK,90)
    p.shape(poly((450,330),(540,322),(560,840),(470,850)),'#c9a274',K*.8,10); p.shape(oval(500,350,60,44),'#c9a274',K*.8,10)
def raw_meat(p): p.shape(curve([(170,560),(260,340),(500,250),(760,330),(870,560),(740,760),(460,800),(250,740)]),'#d9574f',K,60); p.shape(curve([(240,560),(320,410),(510,330),(720,400),(790,560),(680,690),(460,720),(300,670)]),'#ee8b7e',10,0,0,0); p.shape(oval(470,540,92,74),'#fbf0d8',K,14); p.shape(oval(470,540,40,30),'#d9a866',9,0,0,0); p.line("620,430 700,520",20,(251,240,216)); p.line("620,640 720,600",20,(251,240,216))
def dried_meat(p):
    for x,a in((330,-12),(520,4),(700,14)): p.shape(IC_r(curve([(x-90,250),(x+70,230),(x+100,520),(x+70,820),(x-70,840),(x-110,560)]),a,x,530),'#a8483a',K,36); [p.line([(x-50+a,y),(x+50+a,y+26)],10,(232,150,120)) for y in(360,480,600,720)]
    p.line("180,250 512,200 850,250",34); p.line("180,250 512,200 850,250",16,(217,176,113))
def IC_r(q,a,x,y): q.transform(skia.Matrix().setRotate(a,x,y)); return q
def can(p,c,f): 
    q=curve([(230,330),(230,800),(360,880),(664,880),(794,800),(794,330)],True,.1); p.shape(q,ST,K,50); L=curve([(230,430),(360,490),(664,490),(794,430),(794,740),(664,800),(360,800),(230,740)],True,.14); p.shape(L,c,K*.8,40); p.shape(oval(512,320,284,110),'#e6ecf0',K,16); p.line(oval(512,320,220,78),8,INK,150); p.shape(oval(560,310,64,28),'#aeb9c1',10,6); f()
def canned_food(p): can(p,'#e2684f',lambda:(p.shape(oval(512,650,150,110),'#fdf0d0',10,0,0,0),p.shape(curve([(410,650),(480,590),(570,610),(630,650),(570,700),(480,710)]),'#f0a53a',10,14),p.shape(poly((610,650),(670,600),(664,700)),'#f0a53a',10,6),p.fill(oval(460,640,11),INK)))
def ration_pack(p): p.shape(curve([(230,260),(790,220),(830,820),(270,870)],True,.05),'#8f9a5a',K,50); p.line("240,330 800,290",9,INK,150); p.line("262,790 822,740",9,INK,150); p.shape(poly((330,430),(700,404),(716,650),(346,680)),'#f1dfb0',K*.8,14); IC_p=p.shape(oval(520,545,86),'#d98a4a',10,16); p.line("452,520 590,508",9); p.line("454,570 590,560",9); p.line("400,640 480,634",10)
def chocolate(p):
    turn(p,-14); p.shape(box(512,512,420,680,20),'#7a4630',K,30)
    for i in range(6): p.shape(box(420+(i%2)*184,260+(i//2)*140,150,106,12),'#96593c',10,14)
    p.shape(poly((280,560),(360,520),(430,570),(512,520),(590,570),(670,520),(744,560),(744,880),(280,880)),'#e2684f',K,24); p.shape(box(512,730,300,110,14),'#fff0cf',10,0,0,0)
def wild_berry(p):
    for x,y in((360,640),(520,720),(660,620),(440,500),(590,490)): p.shape(oval(x,y,112),'#c93a52' if x%40 else '#6d56a8',K,34); p.fill(oval(x-40,y-44,24,16,-30),(255,230,230),220)
    p.shape(curve([(500,410),(380,360),(300,210,1),(460,230),(530,340)]),'#6aa04a',K,18); p.shape(curve([(540,400),(560,260),(720,170,1),(720,310),(620,400)]),'#7db356',K,18)
def wild_herb(p):
    for a,l in((-46,360),(-22,470),(4,540),(28,470),(50,350)):
        t=math.radians(a); x,y=512+math.sin(t)*l,800-math.cos(t)*l; p.line([(512,800),(512+math.sin(t)*l*.5,800-math.cos(t)*l*.55),(x,y)],26); p.line([(512,800),(512+math.sin(t)*l*.5,800-math.cos(t)*l*.55),(x,y)],10,(110,160,70))
        for f in(.5,.75,1):
            u,v=512+math.sin(t)*l*f,800-math.cos(t)*l*f
            for s in(-1,1): p.shape(IC_r(curve([(u,v,1),(u+s*50,v-46),(u+s*116,v-40,1),(u+s*60,v+14)]),0,u,v),'#78ad52' if f<1 else '#93c264',11,12)
    p.shape(box(512,790,150,70,18),'#d9b071',K,12)
def med(p,c): p.shape(poly((484-20,560-90),(560,470),(560,556),(646,556),(646,652),(560,652),(560,738),(464,738),(464,652),(378,652),(378,556),(464,556)),c,12,14)
def medkit(p): p.line("400,340 420,230 604,230 624,340",60); p.line("400,340 420,230 604,230 624,340",30,(139,90,52)); p.shape(box(512,590,720,520,70),'#e2453c',K,60); p.shape(oval(512,600,180),'#fdf6e4',K,16); med(p,'#e2453c'); p.shape(box(250,360,80,60,10),'#f0c867',K*.8,8); p.shape(box(774,360,80,60,10),'#f0c867',K*.8,8)
def syringe(p): turn(p,45); p.shape(box(512,560,190,440,20),'#e6f4f6',K,24); p.fill(box(512,640,150,250,8),(226,92,80)); [p.line([(430,y),(490,y)],11) for y in(430,510,590,670)]; p.shape(box(512,250,44,190,8),ST,K,8); p.shape(box(512,150,190,50,16),'#6fb0c9',K,8); p.shape(box(512,340,270,44,14),'#6fb0c9',K,8); p.shape(poly((470,780),(554,780),(530,850),(494,850)),'#6fb0c9',K,6); p.line("512,850 512,1000",18); p.line("512,850 512,990",6,(230,240,244))
def smoke_bomb(p): p.shape(curve([(560,300),(600,140),(760,120),(860,200),(840,330),(720,390),(620,370)]),'#d9dde0',K,30); p.shape(box(460,620,360,480,50,8),'#6f8f5a',K,50); p.shape(box(448,700,370,90,6,8),'#f6bf3c',K*.7,8); p.shape(box(500,360,190,80,16,8),'#aeb9c1',K,12); p.line("560,340 720,470 700,640",42); p.line("560,340 720,470 700,640",18,(207,216,223)); p.line(oval(380,300,60),24)
def flare(p): turn(p,38); p.shape(box(512,640,170,500,26),'#e2453c',K,30); p.shape(box(512,700,176,90,4),'#fdf0d0',K*.7,6); p.shape(box(512,380,120,50,8),'#f0c867',K,8); p.shape(IC_star(512,230,190),'#ffb03a',K,20); p.shape(IC_star(512,230,96),'#fff0b0',8,0,0,0)
def radio_clue(p): p.line("690,340 800,100",34); p.line("690,340 800,100",14,(207,216,223)); p.shape(box(500,580,700,480,60),'#7d8f5a',K,50); p.shape(oval(350,600,150),'#4c5a3c',K,16); [p.line([(260,y),(440,y)],12,(150,166,110)) for y in(540,600,660)]; p.shape(box(650,480,240,110,14),'#f8e3a0',K*.8,0,0,0); p.line("560,500 650,470 740,500",9); p.shape(oval(580,680,56),'#f0c867',K,10); p.shape(oval(730,680,56),'#f0c867',K,10); p.line("580,680 580,640",10); p.line("730,680 760,650",10)
def matches(p):
    for i,x in enumerate((420,500,580)): p.shape(box(x,300+i*14,38,320,8),'#ecc890',K*.8,6); p.shape(oval(x,150+i*14,38,52),'#e2453c',K*.8,10)
    p.shape(poly((230,420),(740,380),(770,820),(270,870)),'#f0b04a',K,36); p.shape(poly((330,520),(660,494),(676,716),(350,746)),'#e2684f',K*.7,10); p.shape(curve([(500,520,1),(580,620),(540,700),(460,706),(430,630)]),'#ffd866',9,10); p.shape(poly((740,380),(840,430),(860,790),(770,820)),'#7c5a3a',K,10)
def campfire(p): flame(p,512,800,620,6)
def crowbar(p): 
    turn(p,40); q=[(512,900),(512,400),(512,240),(600,170),(690,230)]; p.line(q,104); p.line(q,70,(201,79,60)); p.line([(490,860),(490,300)],12,(240,150,130),220); p.shape(poly((460,860),(564,860),(580,960),(520,930),(446,964)),ST,K,10); p.shape(poly((650,190),(740,210),(730,330),(690,280),(640,290)),ST,K,10)
def axe(p): turn(p,38); p.shape(limb((512,190,36),(500,560,34),(520,920,42)),W1,K,20); p.shape(curve([(450,190,1),(600,170,1),(760,110,1),(840,300),(770,480,1),(600,390,1),(450,380,1)],True,.1),ST,K,40); p.line("740,150 800,300 750,440",12,(250,252,254)); p.shape(box(512,285,96,230,10),'#c94f3c',K*.8,12)
# 총과 백신 재료
GUN,GUN2='#8f9aa3','#6e7880'
def pistol(p): turn(p,-14); p.shape(curve([(560,470,1),(740,470,1),(800,850,1),(620,870,1)],True,.06),W2,K,30); [p.line([(640+i*14,560+i*70),(740+i*14,548+i*70)],10,INK,150) for i in range(4)]; p.line(oval(500,560,84,74),40); p.line(oval(500,560,84,74),18,(110,120,128)); p.shape(poly((150,300),(820,290),(830,470),(160,480)),GUN,K,30); p.shape(poly((160,420),(824,412),(830,480),(160,490)),GUN2,K,10); [p.line([(x,320),(x+6,396)],10) for x in(680,720,760)]; p.shape(box(210,276,40,34,4),GUN2,K*.8,4); p.shape(box(420,352,130,44,6),GUN2,K*.7,6)
def long_gun(p,stock,barrel): turn(p,-36); p.c.translate(60,-300); p.c.scale(.9,1.55); p.shape(curve([(700,470,1),(840,480),(1010,540,1),(1010,700,1),(860,640),(690,580,1)],True,.08),stock,K,26); barrel(p); p.line(oval(670,600,52,44),30); p.line(oval(670,600,52,44),12,(110,120,128))
def shotgun(p):
    def b(p): p.shape(box(330,470,740,48,8),GUN,K,14); p.shape(box(330,520,740,48,8),GUN2,K,12); p.shape(box(640,496,190,120,14),GUN2,K,14); p.shape(box(330,560,240,76,22),W1,K,16); [p.line([(x,536),(x,586)],9,INK,150) for x in(260,310,360,410)]
    long_gun(p,W1,b)
def hunting_rifle(p):
    def b(p): p.shape(box(270,484,680,34,6),GUN,K,10); p.shape(curve([(230,500,1),(700,480,1),(740,590,1),(240,556,1)],True,.04),W2,K,18); p.shape(box(660,490,190,76,12),GUN2,K,12); p.shape(box(590,392,330,62,20),'#5d676e',K,12); p.shape(box(430,392,46,92,8),'#7fb0c0',K*.9,8); [p.line([(x,424),(x,460)],20) for x in(520,660)]; p.line("716,500 770,560",20)
    long_gun(p,W2,b)
def ammo_box(p):
    for i,x in enumerate((330,450,570,690)): p.shape(box(x,330-(i%2)*24,78,230,8),'#d9a441',K,14); p.shape(curve([(x-39,226-(i%2)*24,1),(x-24,150-(i%2)*24),(x,120-(i%2)*24),(x+24,150-(i%2)*24),(x+39,226-(i%2)*24,1)],True,.1),'#b8693f',K,10)
    p.shape(poly((160,420),(760,440),(760,860),(160,810)),'#8b975f',K,40); p.shape(poly((760,440),(890,390),(890,780),(760,860)),'#6c7747',K,24); p.shape(box(450,640,330,150,8,2),'#f1e3bc',K*.8,10); [p.shape(box(x,642,40,96,14,2),'#b8693f',K*.6,4) for x in(370,450,530)]
def vial(p,c,cap,x=512,s=1): p.shape(box(x,590,300*s,600,70),'#eaf1ee',K,30); p.shape(curve([(x-138*s,560,1),(x-50*s,536),(x+50*s,580),(x+138*s,552,1),(x+138*s,820),(x+80*s,876),(x-80*s,876),(x-138*s,820)],True,.06),c,K*.7,16); p.shape(box(x,250,220*s,110,16),cap,K,14); p.line([(x-94*s,400),(x-94*s,760)],16,(255,255,255),200)
def mutation_sample(p):
    turn(p,16); vial(p,'#a9b845','#6a4a5a'); p.line([(512+54*math.sin(t*.8),600+t*24) for t in range(11)],15,(96,56,72)); p.line([(512-54*math.sin(t*.8),600+t*24) for t in range(11)],15,(150,70,70)); [p.shape(oval(x,y,18),'#dbe67e',K*.5,2) for x,y in((420,680),(604,780),(600,620))]
def culture_reagent(p):
    p.shape(curve([(420,300,1),(604,300,1),(610,470),(800,780),(740,880),(284,880),(224,780),(414,470)],True,.1),'#eaf1ee',K,34); p.shape(curve([(340,620,1),(470,600),(580,640),(690,616,1),(780,780),(724,858),(300,858),(244,780)],True,.1),'#6fa9c4',K*.7,20); p.shape(box(512,270,250,80,20),'#c98549',K,12); [p.shape(oval(x,y,r),'#dcecf2',K*.5,2) for x,y,r in((430,740,26),(560,690,18),(600,790,30),(500,810,16))]; p.line("440,360 436,470 330,650",14,(255,255,255),200)
def snare(p): p.shape(oval(512,650,360,190),'#8a939b',K,20); p.shape(oval(512,650,280,130),'#e9dfc4',K,0,0,0); [p.shape(poly((x-34,y),(x,y-110),(x+34,y)),'#cfd8df',K*.8,8) for x,y in((240,600),(330,540),(440,515),(560,512),(680,536),(780,600))]; [p.shape(poly((x-34,y),(x,y-100),(x+34,y)),'#e6ecf0',K*.8,8) for x,y in((300,790),(410,826),(530,836),(650,820),(740,780))]; p.shape(oval(512,650,80,44),'#e2684f',K*.8,10); p.line("860,690 940,780 900,870",38); p.line("860,690 940,780 900,870",14,(174,185,193))
def lockpick(p): p.line(oval(330,330,150),60); p.line(oval(330,330,150),30,(207,216,223)); [(p.line(q,52),p.line(q,24,c)) for q,c in(([(410,450),(720,850),(780,810)],(207,216,223)),([(470,390),(850,640),(860,560)],(240,200,103)))]; p.shape(oval(330,330,40),'#f0c867',10,6)
def raft(p):
    for i in range(5): y=380+i*95; p.shape(limb((210+i*8,y+40,46),(820+i*8,y-60,46)),W1 if i%2 else '#c98549',K,20); p.shape(oval(210+i*8,y+40,46),'#ecc890',11,8)
    for x in(350,680): p.line([(x,330),(x+36,820)],50); p.line([(x,330),(x+36,820)],26,(217,176,113))
def grappling_hook(p):
    q="560,900 420,760 600,640 500,480"; p.line(q,52); p.line(q,26,(217,176,113)); 
    for l in([(500,420),(330,400),(250,220),(330,130)],[(500,420),(690,400),(770,220),(690,130)],[(500,480),(505,280),(510,120)]): p.line(l,84); p.line(l,52,(174,185,193))
    for x,y,a in((330,130,60),(690,130,-60),(510,110,0)): p.shape(IC_r(poly((x-50,y+30),(x,y-60),(x+50,y+30)),a,x,y),ST,K,8)
    p.shape(oval(503,470,62),'#aeb9c1',K,12)
def torch(p): turn(p,24); p.shape(limb((512,470,48),(512,930,34)),W1,K,20); p.shape(box(512,470,150,150,26),'#e8d9b4',K,18); p.line("440,440 584,470",10); p.line("440,490 584,520",10); p.shape(curve([(512,60,1),(620,200),(650,160,1),(690,330),(620,440),(404,440),(340,320),(400,190,1),(440,250)]),'#f0672f',K,40,.2); p.shape(curve([(512,220,1),(576,330),(560,424),(464,424),(450,330)]),'#ffd24a',11,20,.1)
def knife(p): turn(p,45); p.shape(curve([(440,600,1),(440,220),(512,80,1),(590,240),(590,600,1)],True,.1),ST,K,34); p.line("480,580 480,240",12,(255,255,255)); p.shape(box(514,620,250,56,18),'#f0c867',K,10); p.shape(limb((514,670,54),(514,900,62)),W2,K,20); [p.fill(oval(514,y,16),(240,200,103)) for y in(720,850)]
def scrap_knife(p): turn(p,45); p.shape(poly((440,600),(420,300),(470,260),(450,180),(560,90),(600,300),(570,380),(600,600)),'#b3a79c',K,34); p.fill(oval(500,420,40,60),(196,112,60),170,6); p.shape(limb((514,640,52),(514,900,56)),'#e8d9b4',K,18); [p.line([(464,y),(566,y+34)],11) for y in(660,730,800,870)]
def spear(p): turn(p,45); p.shape(limb((512,300,28),(512,980,26)),W1,K,14); p.shape(poly((512,20),(600,200),(560,310),(464,310),(424,200)),ST,K,30); p.line("512,60 512,290",10); p.shape(box(512,350,96,90,12),'#c94f3c',K,10); p.shape(curve([(550,390),(620,440),(600,540,1),(560,460)]),'#c94f3c',K*.8,8)
def compass(p,c='#f0b94a'): p.shape(box(512,150,120,90,30),'#e0a22e',K,10); p.shape(oval(512,560,360),c,K,60); p.shape(oval(512,560,270),'#fdf6e4',K,24,.2); [p.line([(512+240*math.cos(a*math.pi/2),560+240*math.sin(a*math.pi/2)),(512+190*math.cos(a*math.pi/2),560+190*math.sin(a*math.pi/2))],16) for a in range(4)]; turn(p,32,512,560); p.shape(poly((512,350),(566,560),(458,560)),'#e2453c',11,8); p.shape(poly((512,770),(566,560),(458,560)),'#5f8fb0',11,8); p.shape(oval(512,560,28),'#f0c867',9,4)
def hide(p): p.shape(curve([(512,150),(620,240),(820,200),(850,330),(730,440),(760,640),(860,780),(730,850),(620,770),(512,890,1),(404,770),(294,850),(164,780),(264,640),(294,440),(174,330),(204,200),(404,240)]),'#c98d58',K,50); [p.fill(oval(x,y,r,r*.7,20),(150,96,56),150,6) for x,y,r in((440,400,56),(600,520,70),(430,640,50))]
def coat(p,c,f): 
    for s in(-1,1): X=lambda x:512+s*x; p.shape(limb((X(210),330,86),(X(330),560,78),(X(330),760,70)),c,K,30); p.shape(box(X(330),800,160,70,24),f,K,10)
    p.shape(curve([(330,260),(512,230),(694,260),(740,560),(740,880),(284,880),(284,560)],True,.1),c,K,50); p.line("512,300 512,870",14); [p.shape(oval(556,y,20),'#f0c867',8,5) for y in(480,600,720)]; p.shape(curve([(320,250),(400,150),(512,130),(624,150),(704,250),(660,350),(512,380),(364,350)]),f,K,24); [p.shape(box(x,740,130,110,14),c,K*.7,12) for x in(390,650)]
def winter_coat(p): coat(p,'#4f7f9b','#f7ecd4')
def leather_vest(p): coat(p,'#a4632f','#7c4a2c')
def necklace(p): p.line("260,150 330,420 512,520 694,420 764,150",30); p.line("260,150 330,420 512,520 694,420 764,150",10,(217,176,113)); p.shape(oval(512,650,150),'#6fb0c9',K,40)
# 유물
def dog_tag(p): p.line("300,120 420,330 600,330 740,120",24,(110,118,126)); p.shape(box(470,600,330,500,150,14),ST,K,30); p.shape(oval(524,420,30),'#fdf3dc',10,0,0,0); [p.line([(380,y),(560,y+44)],16,(110,118,126)) for y in(540,620,700)]
def canteen(p): p.shape(box(512,190,130,110,20),'#7c5a3a',K,10); p.shape(oval(512,560,330,350),'#c9743c',K,60); p.shape(oval(512,560,210,226),'#dd9258',10,20); p.line("200,430 160,700 300,880",30); p.line("824,430 864,700 724,880",30)
def harness(p): p.line(oval(512,380,240,210),70); p.line(oval(512,380,240,210),40,(226,104,79)); [ (p.line(oval(x,680,150,170),64),p.line(oval(x,680,150,170),36,(63,125,155))) for x in(360,664)]; p.shape(box(512,560,130,110,20),ST,K,12); p.line(oval(512,680,60,80),36); p.line(oval(512,680,60,80),16,(240,200,103))
def badge(p): p.shape(curve([(512+(400 if i%2==0 else 330)*math.sin(i*math.pi/8),540-(400 if i%2==0 else 330)*math.cos(i*math.pi/8)) for i in range(16)]),'#f0b94a',K,40); p.shape(oval(512,540,270),'#fdf6e4',K,16); p.c.translate(0,-64); med(p,'#e2453c')
def coin(p): p.shape(oval(530,540,370),'#c98a2c',K,0,0,0); p.shape(oval(500,520,370),'#f6bf3c',K,60); p.line(oval(500,520,290),12,(170,110,30)); IC.K,k=12,IC.K; [p.shape(oval(500+92*math.cos(a),520+92*math.sin(a),88),'#7da653',11,18) for a in(.785,2.356,3.927,5.498)]; p.line("510,560 560,700",22); IC.K=k
def watch(p): p.shape(oval(512,140,60),'#f0b94a',K,0,0,0); p.fill(oval(512,140,28),(255,255,255),0); compass_face(p)
def compass_face(p): p.shape(oval(512,560,360),'#e0b04a',K,60); p.shape(oval(512,560,280),'#fdf6e4',K,24,.2); [p.line([(512+250*math.cos(a*math.pi/6),560+250*math.sin(a*math.pi/6)),(512+210*math.cos(a*math.pi/6),560+210*math.sin(a*math.pi/6))],14) for a in range(12)]; p.line("512,560 512,370",26); p.line("512,560 650,640",26); p.fill(oval(512,560,28),(226,69,60))
def charm(p): p.line("512,110 512,300",26); p.c.translate(0,70); IC.boot2(p)
def keys(p):
    p.line(oval(512,260,130),44); p.line(oval(512,260,130),18,(207,216,223))
    for a,c in((28,'#c98a2c'),(-6,'#f0c867'),(-38,'#aeb9c1')): q=skia.Op(skia.Op(oval(512,470,90),box(512,720,54,440,10),skia.PathOp.kUnion_PathOp),skia.Op(box(570,860,110,50,6),box(560,770,90,46,6),skia.PathOp.kUnion_PathOp),skia.PathOp.kUnion_PathOp); q=skia.Op(q,oval(512,460,38),skia.PathOp.kDifference_PathOp); p.shape(IC_r(q,a,512,350),c,K,16)
def scarf(p): p.shape(curve([(560,480),(720,520),(700,880),(540,880)],True,.08),'#c94f3c',K,26); [p.line([(556,y),(706,y+8)],34,(253,240,208)) for y in(640,760)]; [p.line([(x,880),(x,940)],14) for x in(570,620,670)]; p.shape(curve([(190,400),(300,260),(512,220),(730,260),(840,400),(740,560),(512,610),(280,560)]),'#e2684f',K,50); p.shape(curve([(320,380),(512,320),(700,380),(512,450)]),'#8d3b30',K,0,0,0); [p.line(q,28,(253,240,208)) for q in("250,480 310,540","420,500 430,590","600,500 600,590","760,460 710,540")]
def shoes(p): [ (p.c.save(),p.c.translate(dx,dy),p.shape(curve([(200,560),(330,480),(420,560),(620,580),(780,680),(780,760),(200,760)],True,.14),c,K,30),p.shape(box(490,780,600,54,20),'#5c3a24',K,8),p.shape(curve([(350,540),(400,480,1),(430,560),(500,600,1),(420,610)]),'#f6bf3c',K*.8,8),p.c.restore()) for dx,dy,c in((60,-210,'#b0345a'),(-20,30,'#d9486f'))]
# 유물 2차 20종
def whetstone(p): turn(p,-16); p.shape(box(512,560,760,300,30),'#8f9ba6',K,60); p.shape(box(512,430,760,120,24),'#b9c4cc',K,16); p.line("230,420 480,430",12,(255,255,255),200); p.shape(curve([(300,560),(420,540),(560,620),(700,600),(740,700),(520,740),(340,700)]),'#6e7a86',0,0,0,0); p.shape(curve([(700,60,1),(800,230),(770,340),(700,366),(630,340),(600,230)],True,.12),'#f0b94a',K,26); p.fill(oval(668,260,16,40,10),(255,255,255),220)
def silencer(p): turn(p,-20); p.shape(box(210,520,330,120,16),GUN2,K,18); p.shape(poly((330,340),(860,320),(860,720),(330,700)),ST,K,50); p.shape(poly((420,336),(760,324),(760,716),(420,704)),'#e2684f',K*.8,36); p.shape(oval(860,520,64,200),'#e6ecf0',K,14); p.shape(oval(864,520,26,60),'#4b5660',10,0,0,0); p.shape(poly((300,420),(400,412),(400,628),(300,620)),'#b9c4cc',K*.8,8); [p.fill(oval(x,y,17),INK) for x in(490,590,690) for y in(430,520,610)]
def rigged_dice(p):
    turn(p,-8); p.shape(poly((512,150),(850,310),(512,480),(174,310)),'#fffaf0',K,10); p.shape(poly((174,310),(512,480),(512,880),(174,700)),'#f3e3c0',K,20); p.shape(poly((850,310),(512,480),(512,880),(850,700)),'#e4cfa2',K,30)
    p.shape(oval(512,314,74,40),'#d9503f',8,4); [p.fill(oval(x,y,30,40,-12),INK) for x,y in((260,470),(420,560),(260,640),(420,730),(342,600))]; [p.fill(oval(x,y,30,40,12),INK) for x,y in((610,560),(764,480))]; p.shape(curve([(600,720),(700,640),(790,620),(770,740),(690,800),(610,810)]),'#7d8a95',K*.8,20); p.fill(oval(690,706,20,12,-30),(230,238,244),220)
def boxing_gloves(p):
    for x,y,s,c in((640,440,-1,'#b0413a'),(390,560,1,'#d9503f')): X=lambda u:x+s*u; p.shape(poly((X(-110),y+130),(X(120),y+130),(X(110),y+310),(X(-100),y+310)),'#fdf0d0',K,14); p.shape(curve([(X(-140),y+150),(X(-200),y-80),(X(-110),y-260),(X(70),y-290),(X(190),y-160),(X(180),y+20),(X(130),y+150)]),c,K,56); p.shape(curve([(X(100),y+90),(X(90),y-60),(X(180),y-130),(X(250),y-60),(X(230),y+50)]),c,K,20); p.line([(X(-90),y+200),(X(90),y+200)],10,INK,150); p.line([(X(-84),y+250),(X(84),y+250)],10,INK,150); p.fill(oval(X(-70),y-170,46,26,-30*s),(255,220,205),170)
def shooting_glasses(p): p.line([(140,470),(80,380),(60,300)],40); p.line([(884,470),(944,380),(964,300)],40); [p.shape(curve([(x-190,400),(x-60,360),(x+150,370),(x+190,470),(x+120,650),(x-60,680),(x-170,590)]),'#f6bf3c',K*1.5,40) for x in(300,724)]; p.line("470,440 512,410 554,440",44); [p.line(q,16,(255,255,255),210) for q in("190,470 300,400","614,470 724,400")]; [p.line(q,10) for q in("724,520 640,420","724,520 830,440","724,520 780,640","724,520 640,620","680,470 700,420")]
def rear_mirror(p): p.line("300,900 330,700 480,600",60); p.line("300,900 330,700 480,600",30,(110,120,128)); p.shape(box(290,900,220,90,24),'#6e7880',K,10); turn(p,-10,560,390); p.shape(box(560,390,740,420,150),'#c94f3c',K,40); p.shape(box(560,390,620,310,110),'#bfe3ee',K,20); p.shape(curve([(260,500),(420,420),(560,470),(700,400),(860,490),(820,546),(300,546)]),'#7da653',8,10,0,0); p.line("360,300 300,380",22,(255,255,255),230); p.line("440,280 330,430",14,(255,255,255),200)
def magnet_dish(p):
    p.shape(oval(512,700,400,190),'#7d8a95',K,40); p.shape(oval(512,620,400,190),'#cfd8df',K,20); p.shape(oval(512,630,310,130),'#9aa6b0',10,20)
    for x,y,a in((400,600,20),(620,640,-34),(520,560,70)): q=box(x,y,170,34,8,a); p.shape(q,'#e6ecf0',10,6); t=math.radians(a); p.shape(oval(x-86*math.cos(t),y-86*math.sin(t),36),'#f0c867',10,6)
    p.shape(oval(700,570,44,32),'#d9a441',10,6); p.shape(oval(700,570,16,11),'#8a6236',6,0,0,0); p.shape(curve([(274,440,1),(274,220),(380,90),(644,90),(750,220),(750,440,1),(638,440,1),(638,250),(590,200),(434,200),(386,250),(386,440,1)],True,.14),'#e2543f',K,24); [p.shape(box(x,420,116,90,6),'#fdf6e4',K,6) for x in(330,694)]
def water_straw(p): turn(p,32); p.shape(box(512,150,90,200,20),'#fdf6e4',K,8); p.shape(box(512,530,190,600,60),'#4f9fc4',K,40); p.shape(box(512,540,196,190,8),'#fdf6e4',K*.8,14); p.shape(curve([(512,450,1),(566,550),(540,610),(484,610),(458,550)],True,.12),'#4f9fc4',9,8); p.shape(box(512,870,150,110,24),'#3f7d9b',K,10); [p.line([(470,y),(554,y)],9) for y in(850,884)]; p.line([(446,300),(446,420)],16,(255,255,255),210)
def gas_mask(p): p.shape(curve([(512,130),(760,190),(850,430),(790,680),(640,820),(384,820),(234,680),(174,430),(264,190)]),'#7d8f5a',K,60); [(p.shape(oval(x,430,136,124,a),'#3f4a3c',K,0,0,0),p.shape(oval(x,430,102,92,a),'#bfe3ee',10,14),p.line([(x-50,440),(x+10,376)],16,(255,255,255),220)) for x,a in((356,14),(668,-14))]; p.shape(oval(512,740,176,170),'#aeb9c1',K,24); p.shape(oval(512,740,120,116),'#6e7880',10,10); [p.fill(oval(512+66*math.cos(a*math.pi/3),740+64*math.sin(a*math.pi/3),17),(225,232,238)) for a in range(6)]; p.fill(oval(512,740,17),(225,232,238)); p.line("440,200 512,186 584,200",12,(200,214,160))
def family_photo(p):
    turn(p,-8); p.shape(box(512,512,760,640,24),'#dff1f4',K,24); p.shape(box(512,512,660,540,10),'#fbf0d6',10,0,0,0); p.shape(box(512,490,580,420,4),'#f2c98a',9,14); p.fill(poly((222,600),(400,560),(620,590),(802,550),(802,700),(222,700)),'#a9bf78')
    for x,y,s,c,h in((370,470,1,'#4f7f9b','#5c3a24'),(650,480,1,'#c94f3c','#8b5a34'),(512,570,.72,'#f6bf3c','#5c3a24')): p.shape(curve([(x-92*s,700),(x-80*s,y+90*s),(x,y+60*s),(x+80*s,y+90*s),(x+92*s,700)],True,.12),c,9,10); p.shape(oval(x,y-6*s,62*s,68*s),'#f3cfa4',9,6); p.shape(curve([(x-68*s,y-6*s),(x-56*s,y-78*s),(x+10*s,y-90*s),(x+66*s,y-50*s),(x+66*s,y-6*s),(x+20*s,y-40*s)]),h,7,4)
    p.line("170,260 300,220",18,(255,255,255),230); p.line("790,800 860,770",18,(255,255,255),230); p.line("690,192 740,330 700,410",7,INK,120)
def tin_lunchbox(p): p.line(curve([(350,350),(370,190),(654,190),(674,350)],False,.2),50); p.line(curve([(350,350),(370,190),(654,190),(674,350)],False,.2),22,(207,216,223)); p.shape(box(512,600,760,470,60),'#4f9fc4',K,56); p.line("140,520 884,520",13); p.shape(box(300,520,90,100,12),'#f0c867',K*.8,8); p.shape(box(724,520,90,100,12),'#f0c867',K*.8,8); p.shape(oval(512,690,150,104),'#fdf6e4',10,8); p.shape(curve([(420,700),(512,620),(604,700),(590,740),(434,740)]),'#e2684f',9,8); p.fill(box(512,718,60,46,6),INK); p.line("190,440 330,420",18,(255,255,255),210)
def pine_broom(p):
    turn(p,34); p.shape(limb((512,40,26),(512,600,30)),W1,K,16)
    for i,(a,l) in enumerate(((-34,400),(34,400),(-22,450),(22,450),(-10,480),(10,480),(0,490))):
        t=math.radians(a); g=((92,136,72),(116,164,84),(138,182,96))[i%3]; x,y=512+math.sin(t)*l,560+math.cos(t)*l; p.line([(512,560),(x,y)],20)
        for f in(.3,.45,.6,.75,.9,1):
            for s in(-1,1): u,v=512+math.sin(t)*l*f,560+math.cos(t)*l*f; b=t+s*.6; q=[(u-math.sin(t)*40,v-math.cos(t)*40),(u+math.sin(b)*90,v+math.cos(b)*90)]; p.line(q,28); p.line(q,14,g)
    p.shape(box(512,560,150,120,24),'#d9b071',K,14); [p.line([(446,y),(578,y+12)],9) for y in(530,564,596)]
def access_card(p): p.line("250,60 470,250",44); p.line("774,60 554,250",44); p.line("250,60 470,250",22,(79,127,155)); p.line("774,60 554,250",22,(79,127,155)); p.shape(box(512,250,110,90,14),ST,K,8); turn(p,6); p.shape(box(512,600,560,700,44),'#fdf6e4',K,30); p.shape(box(512,360,556,150,10),'#e2453c',K*.8,8); p.shape(box(512,320,130,34,16),'#fdf3dc',9,0,0,0); p.shape(box(400,570,230,220,10),'#bfd9e2',10,10); p.shape(oval(400,540,52),'#f3cfa4',8,4); p.shape(curve([(310,676),(340,610),(460,610),(490,676)],True,.1),'#4f7f9b',8,4); [p.line(q,16,(120,100,80)) for q in("570,520 720,520","570,580 720,580","570,640 670,640")]; [p.line([(x,760),(x,880)],w) for x,w in((310,22),(350,10),(384,26),(430,10),(462,16),(506,28),(552,10),(586,22),(630,10),(664,26),(710,14))]
def trekking_pole(p):
    for a,c in((24,(226,104,79)),(-24,(79,159,196))): p.c.save(); turn(p,a); p.line("512,330 512,960",44); p.line("512,330 512,620",22,c); p.line("512,620 512,950",18,(207,216,223)); p.shape(box(512,620,60,60,8),'#6e7880',10,4); p.shape(oval(512,860,96,34),'#4b5660',K*.8,4); p.shape(curve([(462,60),(560,50),(580,120),(556,200),(562,350),(464,350),(470,200)],True,.12),'#5c4636',K,14); [p.line([(478,y),(550,y)],9,(220,190,150),200) for y in(190,235,280)]; p.line(curve([(560,90),(660,170),(600,290),(556,300)],False,.2),12); p.c.restore()
def dealer_ledger(p): turn(p,-7); p.shape(box(530,540,620,780,30),'#7a4a2c',K,20); p.shape(box(550,540,590,720,12),'#fbf0d6',10,10); p.shape(box(496,520,620,780,34),'#a4632f',K,50); p.shape(box(240,520,110,780,30),'#7a4a2c',K,14); p.shape(box(560,340,320,170,10),'#fdf0d0',10,6); [p.line(q,13,(120,90,60)) for q in("440,310 680,310","440,364 620,364")]; p.shape(oval(560,660,130),'#f6bf3c',K,20); p.line(oval(560,660,90),9,(170,110,30)); p.line("520,620 600,620",18); p.line("560,620 560,710",18); p.shape(poly((700,130),(770,130),(770,330),(735,290),(700,330)),'#c94f3c',10,6)
def joker_card(p):
    turn(p,10); p.shape(box(512,512,560,800,44),'#fffaf0',K,24); p.line(box(512,512,480,720,26),8,(217,80,63)); p.shape(poly((792,700),(792,912),(600,912)),'#e4cfa2',K,8); p.shape(oval(512,590,130,140),'#f3cfa4',K*.8,14)
    for q,c,b in(([(390,520),(330,400),(250,390,1),(330,290),(470,380),(512,500)],'#d9503f',(250,400)),([(634,520),(694,400),(774,390,1),(694,290),(554,380),(512,500)],'#4f7f9b',(774,400)),([(420,510),(430,360),(512,210,1),(594,360),(604,510)],'#f6bf3c',(512,216))): p.shape(curve(q),c,K*.8,14); p.shape(oval(*b,32),'#f0c867',9,4)
    [p.fill(oval(x,580,15,22),INK) for x in(466,558)]; p.shape(oval(512,620,26),'#d9503f',7,4); p.line(curve([(440,650),(512,700),(584,650)],False,.2),11); p.shape(poly((400,740),(512,700),(624,740),(560,800),(512,760),(464,800)),'#d9503f',9,8); p.shape(IC_star(330,240,46),'#d9503f',7,0,0,0); p.line("260,720 420,890",7,INK,110)
def tool_belt(p):
    p.shape(limb((560,240,24),(560,470,24)),W1,K*.8,8); p.shape(poly((450,150),(650,140),(690,190),(650,230),(450,226)),ST,K,14); p.line("790,250 780,470",56); p.line("790,250 780,470",26,(207,216,223)); p.line(curve([(740,170),(750,240),(830,240),(844,170)],False,.2),50); p.line(curve([(740,170),(750,240),(830,240),(844,170)],False,.2),22,(207,216,223)); p.shape(box(290,330,70,200,24),'#e2453c',K,8); p.line("290,240 290,140",22)
    p.shape(curve([(60,470),(512,420),(964,470),(964,590),(512,550),(60,590)],True,.12),'#7a4a2c',K,20); p.shape(box(140,530,120,150,14),'#f0c867',K,8); p.shape(box(140,530,56,84,6),'#7a4a2c',9,0,0,0)
    for x,w,c in((330,200,'#c98549'),(570,210,'#a4632f'),(800,190,'#c98549')): p.shape(curve([(x-w/2,470,1),(x+w/2,470,1),(x+w/2-6,780),(x+w/2-50,840),(x-w/2+50,840),(x-w/2+6,780)],True,.1),c,K,30); p.line([(x-w/2+10,560),(x+w/2-10,560)],10,INK,170); p.fill(oval(x,600,15),(240,200,103))
def wire_gloves(p):
    for x,s,c in((690,-1,'#a4632f'),(350,1,'#c98549')):
        X=lambda u:x+s*u; y=0 if s>0 else -90
        for u,h,r in((-130,250,40),(-48,180,44),(40,190,44),(120,270,40)): p.shape(limb((X(u),h+y,r),(X(u*.9),520+y,r+4)),c,K,12)
        p.shape(limb((X(230),470+y,42),(X(110),640+y,54)),c,K,12); p.shape(curve([(X(-170),470+y),(X(160),470+y),(X(170),640+y),(X(120),760+y),(X(-130),760+y)],True,.12),c,K,36); p.shape(box(x,840+y,300,130,18),'#7a4a2c',K,12)
        for a,b in((500,560),(570,630),(640,700)): q=[(X(-176),a+y),(x,b+y),(X(172),a+y+10)]; p.line(q,26); p.line(q,11,(214,222,228))
        [p.line([(X(u-22),v+y-26),(X(u+22),v+y+26)],13,(90,98,106)) for u,v in((-90,536),(60,546),(-40,612),(100,600),(0,694))]
def rot_vial(p): turn(p,-12); vial(p,'#8fa33c','#5c4636'); p.shape(poly((384,650),(640,650),(640,810),(384,810)),'#f1dfa8',10,8); p.fill(oval(512,712,56,50),INK); [p.fill(oval(x,712,14),(250,240,215)) for x in(490,534)]; p.fill(box(512,764,48,26,6),INK); [p.shape(oval(x,y,r),'#c9d977',7,3) for x,y,r in((450,600,18),(580,616,14))]; [p.line(curve(q,False,.2),20,(143,163,60),220) for q in([(400,170),(360,110),(410,60),(370,0)],[(630,170),(680,110),(630,60),(676,0)])]
def steel_plate(p): turn(p,-6); p.shape(curve([(210,200),(512,150),(814,200),(840,520),(720,800),(512,900),(304,800),(184,520)],True,.1),'#9fb0bd',K,70); p.shape(curve([(290,270),(512,232),(734,270),(752,510),(660,730),(512,806),(364,730),(272,510)],True,.1),'#c3d0d9',10,24); [p.shape(oval(x,y,22),'#f0c867',8,4) for x,y in((250,250),(774,250),(236,560),(788,560),(512,850))]; p.shape(curve([(420,400),(560,380),(620,470),(540,560),(420,530)]),'#8a99a5',9,16); p.line("560,390 660,330",9,INK,170); p.line("430,530 350,610",9,INK,170); p.line("330,330 420,300",20,(255,255,255),220); p.shape(curve([(600,640),(680,620),(660,700),(590,730)]),'#c4703c',0,0,0,0)
R=dict(brass_compass=compass,climber_harness=harness,copper_canteen=canteen,dog_tag=dog_tag,emergency_matchbox=matches,hiking_backpack=IC.pack,hunters_compass=lambda p:compass(p,'#6f8f4a'),lucky_coin=coin,medic_badge=badge,pocket_watch=watch,runner_charm=charm,skeleton_keys=keys,wool_scarf=scarf,worn_dancing_shoes=shoes,
    oiled_whetstone=whetstone,can_silencer=silencer,rigged_dice=rigged_dice,boxing_gloves=boxing_gloves,shooting_glasses=shooting_glasses,rear_mirror=rear_mirror,magnet_dish=magnet_dish,water_straw=water_straw,gas_mask=gas_mask,family_photo=family_photo,tin_lunchbox=tin_lunchbox,pine_broom=pine_broom,access_card=access_card,trekking_pole=trekking_pole,dealer_ledger=dealer_ledger,joker_card=joker_card,tool_belt=tool_belt,wire_gloves=wire_gloves,rot_vial=rot_vial,steel_plate=steel_plate)
IT={k:globals()[k] for k in "antibiotics bandage branch campfire canned_food chocolate cloth compass crowbar disinfectant dried_meat duct_tape empty_bottle flint grappling_hook hide knife leather_vest lockpick matches medkit painkiller polluted_water purification_tablet pistol shotgun hunting_rifle ammo_box mutation_sample culture_reagent radio_clue raft ration_pack raw_meat rope scrap_metal scrap_knife axe snare spear stone torch water_bottle energy_drink hand_pump wild_berry wild_herb winter_coat wood_log".split()}; IT['signal_flare']=flare
QK=dict(bandage=bandage,canned_food=canned_food,flare=flare,knife=knife,pill_bottle=antibiotics,rope_hook=grappling_hook,smoke_bomb=smoke_bomb,syringe=syringe)
def render(f,seed,ss=1,wob=1.4,tex=.7):
    p=Pic(seed,1200,1200,ss); p.c.translate(88,88); f(p); fn=f'/tmp/r{os.getpid()}.png'; p.save(fn,(1200,1200),wob,tex); im=Image.open(fn).copy(); return im.crop(im.getchannel('A').point(lambda v:255*(v>12)).getbbox())
import os
def fit(im,size,box_,anchor=.5):
    """그림을 box_(x,y,w,h) 안에 비율 그대로 맞춘다"""
    x,y,w,h=box_; k=min(w/im.width,h/im.height); m=im.resize((max(1,round(im.width*k)),max(1,round(im.height*k))),Image.LANCZOS); o=Image.new('RGBA',size); o.alpha_composite(m,(round(x+(w-m.width)/2),round(y+(h-m.height)*anchor))); return o
def out(im,fn): os.makedirs(os.path.dirname(N_+fn),exist_ok=True); im.save(N_+fn)
def job(a):
    d,n=a; f={'items':IT,'relics':R,'combat/quick_icons':QK}[d][n]; im=render(f,sum(map(ord,n))); z=256 if 'quick' in d else 512
    m=.15 if d=='items' else .07; out(fit(im,(z,z),(z*m,z*m,z*(1-2*m),z*(1-2*m))),f'{d}/{n}.png')
def slot(a):
    n,f=a; im=fit(render(f,5),(256,256),(26,26,204,204)); g=im.convert('L').point(lambda v:round(120+v*.42)); o=Image.merge('RGBA',(g,g.point(lambda v:round(v*.93)),g.point(lambda v:round(v*.82)),im.getchannel('A'))); out(o,f'ui/icons/{n}.png')
if __name__=='__main__':
    J=[(d,n) for d,s in(('items',IT),('relics',R),('combat/quick_icons',QK)) for n in s if len(sys.argv)<2 or n in sys.argv[1:]]
    with Pool(4) as P: P.map(job,J,1); P.map(slot,[('slot_weapon',knife),('slot_armor',winter_coat),('slot_accessory',compass)])
