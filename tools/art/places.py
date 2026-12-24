"""시설, 이벤트 토큰, 얼굴, 카드. 실행: python places.py"""
from items import *
from scenery import cabin, camp, tent_spot
K=12
def pad(p,c='#a9c65c',rx=430,y=800):
    p.fill(oval(520,y+22,rx+6,110),(60,50,36),80,10); p.shape(curve([(512+math.cos(a*.524)*rx*(1+.05*math.sin(a*3.1)),y+math.sin(a*.524)*104*(1+.05*math.cos(a*2.3))) for a in range(12)]),c,K,24,.3,.3)
    for x,yy in((190,800),(300,868),(760,866),(850,790)): T.tuft(p,x,yy,(104,142,52),1.1)
def at(p,x,y,s,f,*a): p.c.save(); p.c.translate(x,y); p.c.scale(s,s); f(p,*a); p.c.restore()
def planks(p,q,c,ys,x0,x1,ink=7): p.shape(q,c,K,30); ins(p,q,lambda:[p.line([(x0,y),(x1,y)],ink,INK,130) for y in ys])
def firep(p): p.fill(oval(512,840,400,90),(196,170,118),150,24); flame(p,512,820,470,4)
def cave(p):
    pad(p); p.shape(curve([(140,810),(170,560),(300,380),(470,260),(640,300),(800,440),(890,640),(880,820),(512,870)],True,.14),'#9aa4ac',K,60); p.shape(curve([(330,840),(330,640),(420,520),(540,500),(650,600),(680,840),(512,862)],True,.15),'#3d3a48',K,30,.3,0); 
    for q in("250,470 330,520 310,620","700,400 720,500 800,540","470,280 500,360 470,430","190,660 260,680 280,760"): p.line(q,9,INK,150)
    for x,y,s in((250,820,1.3),(780,836,1.1)): T.rock(p,x,y,s,'#b9c0c6')
    p.fill(curve([(300,390),(470,266),(620,300),(520,320),(400,390)]),(125,166,83),230); p.fill(oval(450,680,13,19),(255,216,90)); p.fill(oval(520,680,13,19),(255,216,90))
def lab(p):
    pad(p,'#b9c0b4'); p.shape(poly((190,450),(640,480),(640,850),(190,800)),'#eef1ea',K,30); p.shape(poly((640,480),(850,430),(850,770),(640,850)),'#c3ccc8',K,24); p.shape(poly((190,450),(400,390),(850,430),(640,480)),'#6fa3a0',K,14)
    for x in(230,350,470): p.shape(poly((x,530),(x+90,536),(x+90,640),(x,632)),'#8fd0dc',K*.8,12)
    p.shape(poly((550,600),(620,604),(620,846),(550,836)),'#4c7a78',K,10); at(p,650,520,.17,IC.germ); p.line("300,420 300,220",20); p.shape(oval(300,220,30),'#e2453c',K,8); p.shape(curve([(480,400),(500,300),(600,260),(690,310),(700,420)]),'#dfe6e2',K,20); p.line("360,730 480,740",8,INK,130)
def post(p):
    pad(p); planks(p,poly((250,500),(640,520),(640,850),(250,810)),'#b98350',range(560,860,60),230,660); planks(p,poly((640,520),(810,480),(810,790),(640,850)),'#94643c',range(540,860,60),630,820); p.shape(poly((190,520),(300,330),(760,310),(860,480),(660,550)),'#7fa05a',K,30)
    for i in range(1,4): p.fill(poly((300+i*115-56,332-i*4),(300+i*115,330-i*4),(190+i*122,522+i*7),(190+i*122-60,520+i*7)),(247,236,212),230)
    p.line([(190,520),(300,330),(760,310),(860,480),(660,550),(190,520)],K); p.shape(box(440,640,240,130,6,2),'#3d3a48',K,12); p.shape(box(440,716,280,36,6,2),'#d9b071',K,8); p.shape(box(290,870,130,120,8),'#d9a25c',K,16); p.line("228,812 350,926",9); p.line("350,812 228,926",9); p.shape(box(740,860,110,110,8),'#c98549',K,16); p.line("512,320 512,150",18); p.shape(poly((520,150),(690,180),(520,236)),'#e2684f',K,12)
def windmill(p):
    pad(p); p.shape(curve([(400,840,1),(446,330,1),(590,330,1),(650,840,1),(512,866)],True,.04),'#f1e2be',K,40); p.shape(curve([(420,340,1),(512,200),(612,340,1)]),'#b34b42',K,20); p.shape(curve([(470,846),(470,730),(520,700),(570,730),(570,850)]),'#7c4a2c',K,14); p.shape(box(520,540,60,80,20),'#4b3a3e',K,8)
    for a in(20,110,200,290):
        p.c.save(); turn(p,a,515,350); p.shape(poly((525,330),(600,330),(600,70),(525,70)),'#fbf1da',K,14); [p.line([(525,y),(600,y)],7,INK,140) for y in(120,180,240,290)]; p.line("518,350 518,50",20); p.line("518,350 518,56",8,(178,111,61)); p.c.restore()
    p.shape(oval(515,350,36),'#f0c867',K,8)
def nest(p):
    pad(p,'#8f8a5c'); p.shape(curve([(150,820),(190,640),(300,520),(390,350),(520,270),(650,340),(740,500),(850,630),(890,820),(700,890),(330,890)],True,.14),'#8b5f56',K,70)
    for q,c in((((250,770),(300,640),(400,600),(470,690),(430,800),(320,830)),'#a5746a'),(((590,800),(600,680),(700,620),(790,690),(800,790),(700,840)),'#a5746a'),(((420,470),(500,380),(600,400),(630,500),(530,540)),'#b28377')): p.shape(curve(list(q),True,.14),c,K*.8,24)
    p.shape(curve([(400,850),(410,700),(510,620),(620,700),(640,850),(520,880)],True,.14),'#3a2630',K,24,.3,0); p.fill(oval(478,760,16,22),(214,232,96)); p.fill(oval(560,760,16,22),(214,232,96))
    for x,y,a in((230,560,-34),(330,400,-20),(700,390,22),(810,560,36),(520,240,2)):
        p.c.save(); turn(p,a,x,y); p.shape(curve([(x-22,y+60,1),(x-12,y-20),(x,y-80,1),(x+12,y-20),(x+22,y+60,1)],True,.08),'#f1e2be',K*.8,14); p.c.restore()
    for q in("200,860 130,900 90,870","830,860 900,900 950,860","300,600 340,540","720,560 690,500"): p.line(q,12,(92,56,50),200)
    for x,y,r in((300,700,20),(700,710,22),(520,450,18),(390,860,15),(650,870,16)): p.shape(oval(x,y,r),'#c3d25a',K*.7,6)
# 특수 타일. 그림 이름은 SpecialTiles의 종류 이름과 같다
GRN='#a9c65c'
def steam(p,x,y,h=200):
    q=[(x,y),(x-34,y-h*.3),(x+30,y-h*.62),(x-10,y-h)]; p.line(q,34,(250,248,238),210); p.line(q,10,(150,170,172),190)
def flag(p,x,y,c,h=250): p.line([(x,y),(x,y-h)],16); p.shape(curve([(x+4,y-h,1),(x+70,y-h+26),(x+150,y-h+6,1),(x+150,y-h+92,1),(x+70,y-h+112),(x+4,y-h+88,1)],True,.1),c,K,12)
def windows(p,xs,ys,w=62,h=66,c='#8fb9c0'): [p.shape(box(x,y,w,h,4),c,K*.7,8) for y in ys for x in xs]
def hot_spring(p):
    pad(p); p.shape(curve([(200,760),(270,620),(480,570),(720,590),(850,710),(790,830),(520,870),(280,850)],True,.14),'#b8b4a6',K,40); p.shape(curve([(270,750),(330,660),(500,622),(690,640),(780,720),(720,800),(510,826),(330,810)],True,.14),'#6fb7bd',K,20)
    p.line("380,720 470,700 560,722",9,(236,248,246),220); p.line("560,770 650,752 710,768",9,(236,248,246),220)
    for x,y,s in((210,800,1.3),(300,610,1),(800,640,1.2),(830,800,1.3),(560,880,1.1)): T.rock(p,x,y,s,'#c9c5b6')
    for x,y,h in((400,640,240),(530,600,330),(660,640,250)): steam(p,x,y,h)
def ancient_grove(p):
    pad(p); p.shape(curve([(330,850,1),(440,740),(440,560),(400,430),(640,430),(590,560),(600,740),(720,850,1),(600,830),(520,870),(430,832)],True,.12),'#9a7048',K,44)
    for q in("480,800 490,640 470,520","560,800 548,640 566,520"): p.line(q,9,INK,150)
    p.shape(curve([(512,680),(556,730),(546,800),(478,800),(470,730)],True,.14),'#4a3a34',K,12,.2,0)
    p.shape(curve([(130,430),(150,280),(270,240),(330,120),(520,80),(700,120),(770,230),(890,290),(900,440),(780,520),(620,500),(512,540),(390,500),(240,530)],True,.16),'#7d9a4e',K,70)
    for x,y,r in((300,350,92),(510,230,110),(720,360,92)): p.fill(oval(x,y,r,r*.7),(164,190,96),130,14)
    for x,y in((230,420),(420,390),(610,420),(800,410),(520,150)): p.shape(oval(x,y,17),'#d8744c',K*.6,4)
def cliff_lookout(p):
    pad(p); [p.line(q,34) for q in("330,850 430,400","720,850 610,400")]; [p.line(q,16,(176,122,74)) for q in("330,850 430,400","720,850 610,400")]
    for q in("345,790 660,560","700,790 390,560"): p.line(q,24); p.line(q,10,(200,150,96))
    p.shape(box(520,420,400,56,8),W2,K,12); p.shape(poly((370,240),(680,240),(680,396),(370,396)),'#c99a62',K,20); p.shape(poly((400,262),(650,262),(650,340),(400,340)),'#5a4a44',K*.8,8,.2,0); p.shape(poly((310,250),(525,110),(740,250)),'#a65a48',K,24)
    [p.line([(x,850),(x+6,440)],12) for x in(500,560)]; [p.line([(500,y),(564,y)],10) for y in range(490,850,60)]
    flag(p,525,120,'#d9a441',120)
def pure_waterfall(p):
    pad(p); p.shape(curve([(170,790),(190,420),(300,260),(480,220),(660,230),(800,330),(860,560),(870,790),(512,850)],True,.12),'#9ba39a',K,60)
    for q in("250,420 330,500 300,640","780,420 740,540 790,660"): p.line(q,9,INK,150)
    p.shape(curve([(410,250,1),(630,250,1),(650,500),(690,780,1),(350,780,1),(396,500)],True,.06),'#9fd0dc',K,20); [p.line(q,13,(246,252,252),235) for q in("460,280 450,520 420,760","520,280 520,540 516,770","580,280 596,520 624,760")]
    p.shape(curve([(230,800),(340,740),(520,724),(700,744),(800,806),(690,870),(340,872)],True,.14),'#6fb0c4',K,20); p.line("330,800 450,784 560,804",10,(240,250,250),230); p.line("520,836 620,822 690,834",10,(240,250,250),230)
    p.fill(curve([(260,300),(400,236),(420,280),(300,360)]),(125,152,78),235); p.fill(curve([(640,236),(770,300),(740,350),(630,280)]),(125,152,78),235)
def hospital(p):
    pad(p,'#b9c0b4'); p.shape(poly((180,420),(620,450),(620,860),(180,810)),'#f1ece0',K,30); p.shape(poly((620,450),(850,400),(850,780),(620,860)),'#cfcabd',K,24); p.shape(poly((180,420),(400,370),(850,400),(620,450)),'#dcd6c8',K,12)
    for y in(500,610): windows(p,(250,340,450,540),(y,))
    p.shape(poly((350,700),(450,708),(450,842),(350,832)),'#6d8e92',K,10); windows(p,(690,780),(510,620,720),48,58)
    p.shape(box(400,300,190,190,16),'#fdf6e4',K,14); p.shape(box(400,300,54,140,4),'#cf4c3e',K*.6,0,0,0); p.shape(box(400,300,140,54,4),'#cf4c3e',K*.6,0,0,0); p.fill(box(400,300,48,130,2),(207,76,62)); p.line("590,470 570,560 600,640",9,INK,150)
def military_base(p):
    pad(p,'#b3b283'); p.shape(poly((250,560),(660,590),(660,850),(250,800)),'#93a06c',K,30); p.shape(poly((660,590),(830,540),(830,760),(660,850)),'#74804f',K,20); p.shape(curve([(230,570,1),(300,430),(470,390),(640,430),(680,600,1)],True,.1),'#a7b27e',K,24); p.shape(poly((640,430),(790,400),(850,548),(680,600)),'#84905c',K,16)
    p.shape(poly((390,650),(520,660),(520,834),(390,818)),'#4f4a40',K,12); p.shape(IC_star(585,690,40),'#e8c35a',K*.6,4)
    for x in(170,250,330): p.shape(curve([(x-62,860),(x-50,810),(x+30,804),(x+58,850),(x+20,888),(x-40,888)],True,.12),'#d3be8c',K*.8,10)
    for x in(210,292): p.shape(curve([(x-58,804),(x-40,760),(x+34,756),(x+54,800),(x+20,828),(x-36,828)],True,.12),'#dccb9c',K*.8,10)
    p.line("770,540 770,190",22); p.shape(box(770,230,130,90,8),'#8a9466',K,12); flag(p,440,400,'#b34b42',220)
def junkyard(p):
    pad(p,'#b5a77e'); p.shape(curve([(150,820),(230,640),(380,560),(470,420),(610,400),(690,560),(830,640),(890,820),(520,880)],True,.1),'#a08c74',K,60)
    p.shape(curve([(220,790),(240,700),(330,690),(370,630),(520,630),(570,700),(630,720),(630,790)],True,.08),'#7fa0a4',K,20); p.shape(poly((385,650),(505,650),(536,700),(362,700)),'#dbe6e2',K*.7,8); [p.shape(oval(x,796,44),'#5a5350',K,12) for x in(310,540)]
    p.shape(box(720,740,120,170,10,12),'#c77b4a',K,16); p.line("672,700 772,722",9); p.line("664,760 764,780",9)
    for x,y,r in((560,520,62),(790,850,50)): p.shape(oval(x,y,r),'#5a5350',K,14); p.shape(oval(x,y,r*.45),'#a08c74',K*.7,4)
    p.shape(poly((440,440),(470,300),(510,306),(490,450)),'#b4b9ba',K,10); p.shape(box(650,480,90,90,6,-16),'#d9b071',K,12); p.line("350,590 300,480 340,470",22); p.line("350,590 300,480 340,470",8,(207,216,223))
def radio_tower(p):
    pad(p); [p.line(q,26) for q in("330,850 500,170","710,850 540,170")]; [p.line(q,10,(201,92,72)) for q in("330,850 500,170","710,850 540,170")]
    for a,b in(((345,790),(655,640)),((695,790),(385,640)),((388,630),(620,490)),((652,630),(420,490)),((425,480),(584,350)),((615,480),(456,350))): p.line([a,b],15)
    for y,x0,x1 in((640,380,660),(490,418,622),(340,456,584)): p.line([(x0,y),(x1,y)],18)
    p.line("520,180 520,60",16); p.shape(oval(520,60,24),'#e2453c',K*.8,6); p.shape(curve([(560,300),(650,250),(700,340),(650,430),(570,400)],True,.14),'#e6e4da',K,16); p.line("630,340 720,320",12)
    for r in(90,150): [p.line([(520+s*r*math.cos(t),70+r*.8*math.sin(t)) for t in(-.6,-.3,0,.3,.6)],11,(178,96,72),210) for s in(-1,1)]
    p.shape(poly((180,690),(330,700),(330,850),(180,830)),'#d9ceb2',K,16); p.shape(poly((160,700),(250,630),(350,710)),'#8a6a52',K,12); p.shape(box(256,780,56,90,4),'#5c4a40',K*.7,6)
def raider_village(p):
    pad(p,'#b5a06c')
    for x,y,w,c in((330,560,250,'#a87c52'),(690,540,260,'#9a6e48')): planks(p,poly((x-w/2,y),(x+w/2,y),(x+w/2-10,y+230),(x-w/2+10,y+230)),c,range(y+50,y+230,56),x-w/2,x+w/2); p.shape(poly((x-w/2-40,y+16),(x,y-170),(x+w/2+40,y+16)),'#7b5a44',K,26); p.shape(box(x,y+150,80,150,6),'#3f3430',K,10,.2,0)
    for x in range(150,900,74): y=800+30*math.sin(x/90); p.shape(poly((x-28,y+90),(x-26,y-60),(x,y-116),(x+26,y-60),(x+28,y+90)),'#8c6340',K,12)
    p.line("140,810 520,850 890,806",18); p.line("140,810 520,850 890,806",7,(214,190,140)); flag(p,512,560,'#8f2f2a',400)
    p.shape(oval(590,214,26,24),'#f3ead2',K*.6,4); p.fill(oval(581,212,6),INK); p.fill(oval(599,212,6),INK); p.line("582,236 598,236",9,(243,234,210))
def contaminated_zone(p):
    pad(p,'#9a9a58'); p.shape(curve([(190,790),(250,680),(420,640),(600,660),(780,650),(860,760),(760,860),(480,880),(280,860)],True,.16),'#a9b845',K,40); p.fill(curve([(330,770),(430,710),(620,730),(700,770),(560,830),(400,824)]),(206,220,92),190)
    for x,y,r in((330,740,24),(690,730,30),(520,790,20),(600,850,16)): p.shape(oval(x,y,r),'#d9e67c',K*.6,4)
    for x,y,a,c in((330,560,-10,'#d9a441'),(650,560,14,'#d9a441')):
        p.c.save(); turn(p,a,x,y); p.shape(box(x,y,170,240,18),c,K,26); [p.line([(x-84,q),(x+84,q)],10) for q in(y-60,y+60)]; p.c.restore()
    p.shape(curve([(700,640),(760,680),(740,760),(700,770)],True,.1),'#a9b845',K*.8,10)
    p.line("490,640 490,330",20); p.shape(poly((490,140),(640,390),(340,390)),'#f0c84a',K,20); p.line("490,230 490,310",26); p.shape(oval(490,350,8),INK,8,0,0,0)
    for x,y,h in((240,640,220),(800,620,250)): q=[(x,y),(x-30,y-h*.3),(x+28,y-h*.62),(x-8,y-h)]; p.line(q,30,(178,190,84),170)
# 위험 흔적: 보이지 않는 칸에 얹는 표시
def survivor_camp(p):
    pad(p); [p.shape(curve([(x-24,y+90,1),(x-22,y-60),(x,y-100,1),(x+22,y-60),(x+24,y+90,1)],True,.06),W1 if i%2 else W2,K*.8,10) for i,(x,y) in enumerate(((150,560),(205,530),(260,505),(315,485),(710,485),(765,505),(820,530),(875,560)))]
    p.line("130,570 330,490",16); p.line("695,490 895,570",16); flag(p,500,620,'#d9a441',470)
    at(p,40,330,.52,tent_spot); at(p,452,330,.52,tent_spot); at(p,330,560,.36,firep)
    p.shape(box(250,850,150,90,8),W2,K,12); p.line("180,850 320,850",8,INK,150); p.shape(box(770,850,120,100,8),W1,K,12); p.line("715,850 825,850",8,INK,150)
def trace_footprints(p):
    for x,y,a in((330,780,18),(500,560,18),(500,300,18),(690,100,18)):
        p.c.save(); turn(p,a,x,y); p.shape(curve([(x,y-86),(x+50,y-40),(x+40,y+30),(x-40,y+30),(x-50,y-40)],True,.16),'#7a4a34',K*.7,8,.1,.1); p.shape(oval(x,y+78,36,32),'#7a4a34',K*.7,6,.1,.1); p.c.restore()
def trace_skull(p):
    p.line("230,860 800,640",70); p.line("230,860 800,640",42,(240,230,206)); p.line("230,640 800,860",70); p.line("230,640 800,860",42,(240,230,206))
    p.shape(curve([(512,140),(740,220),(800,420),(700,560),(650,700),(374,700),(324,560),(224,420),(284,220)],True,.14),'#f3ead2',K,40); [p.fill(oval(x,430,72,80),INK) for x in(400,624)]; p.fill(poly((512,500),(550,580),(474,580)),INK); [p.line([(x,640),(x,700)],13) for x in(450,512,574)]
def trace_contamination(p):
    p.shape(curve([(512,90,1),(640,300),(760,520),(700,740),(512,810),(324,740),(264,520),(384,300)],True,.14),'#a9b845',K,40); p.fill(oval(430,590,46,90,20),(222,234,130),210); p.shape(oval(800,800,60),'#a9b845',K,12); p.shape(oval(230,830,42),'#a9b845',K,10)
SPECIAL=dict(hot_spring=hot_spring,ancient_grove=ancient_grove,cliff_lookout=cliff_lookout,pure_waterfall=pure_waterfall,hospital=hospital,military_base=military_base,junkyard=junkyard,radio_tower=radio_tower,raider_village=raider_village,contaminated_zone=contaminated_zone)
TRACES=dict(footprints=trace_footprints,skull=trace_skull,contamination=trace_contamination)
def trace(n): out(fit(render(TRACES[n],9),(256,256),(36,36,184,184),.5),f'miniatures/trace_{n}.png')
POI=dict(house=cabin,tent=tent_spot,campfire=firep,cave=cave,lab=lab,supply_post=post,windmill=windmill,nest=nest,survivor_camp=survivor_camp,**SPECIAL)
def chest(p): p.shape(poly((170,460),(660,520),(660,850),(170,770)),'#b26f3d',K,30); p.shape(poly((660,520),(860,430),(860,740),(660,850)),'#8b5a34',K,24); p.shape(curve([(170,460,1),(220,310),(420,240),(760,280,1),(860,430,1),(660,520,1)],True,.1),'#c98549',K,30); [p.shape(poly(*q),'#aeb9c1',K*.8,10) for q in(((260,470),(320,478),(320,798),(260,788)),((510,502),(570,510),(570,836),(510,828)))]; p.shape(box(415,540,110,120,14,7),'#f0c867',K,14); p.fill(oval(415,535,15),INK); p.line("412,540 412,575",12)
def radio_map(p): p.shape(poly((420,600),(900,520),(960,800),(500,890)),'#f1dfb0',K,14); p.line("520,680 640,640 700,740 860,680",12,(217,80,63)); p.line("840,650 890,700",12); p.line("890,650 840,700",12); at(p,60,60,.72,radio_clue)
def car(p):
    p.fill(oval(512,790,440,60),(60,50,36),80,10); p.shape(curve([(90,740),(100,600),(260,540),(360,390),(660,380),(790,530),(930,580),(940,740)],True,.1),'#5f9aa6',K,40); p.shape(poly((300,540),(385,430),(490,425),(490,540)),'#cfe9ee',K,12); p.shape(poly((530,425),(640,420),(735,540),(530,540)),'#cfe9ee',K,12); p.line("560,430 620,480 590,530",7); p.line("620,480 700,500",7)
    for x in(260,760): p.shape(oval(x,750,96),'#4a444a',K,20); p.shape(oval(x,750,46),'#cfd8df',K*.8,12)
    p.fill(curve([(130,640),(200,600),(250,650),(180,690)]),(188,104,56),200,5); p.fill(curve([(560,620),(640,590),(690,650),(600,690)]),(188,104,56),200,5); p.line("510,550 510,710",8); p.shape(oval(905,630,30,36),'#ffe79a',K*.8,8); T.tuft(p,420,830,(104,142,52),1.6); T.tuft(p,120,820,(104,142,52),1.4)
def barricade(p):
    [ (p.shape(poly((x-60,860),(x-14,420),(x+20,420),(x+70,860)),W2,K,14)) for x in(230,790)]
    for y in(440,600):
        q=box(512,y,820,110,10,-2); p.shape(q,'#fdf0d8',K,14); ins(p,q,lambda:[p.fill(poly((x,y-80),(x+70,y-80),(x+10,y+80),(x-60,y+80)),(226,90,70)) for x in range(110,1000,140)])
    for x in(230,790): p.shape(oval(x,350,46),'#ffc83a',K,14)
    p.shape(curve([(400,880),(420,770),(520,740),(620,780),(640,880)]),'#d9c08c',K,20); p.shape(curve([(520,880),(540,800),(640,770),(740,810),(750,880)]),'#c9ab74',K,20)
def trail(p):
    p.shape(curve([(110,720),(240,440),(520,320),(800,400),(920,640),(780,820),(400,860)]),'#c99a62',K,40); T.tuft(p,190,560,(104,142,52),2); T.tuft(p,850,560,(104,142,52),2); T.tuft(p,700,850,(104,142,52),2)
    for x,y,a in((290,730,30),(400,600,40),(540,620,50),(610,470,55),(750,520,60)):
        p.c.save(); turn(p,a,x,y); p.fill(oval(x,y+18,40,34),(92,56,32)); [p.fill(oval(x+d,y-34-(abs(d)<20)*12,15,20),(92,56,32)) for d in(-38,-13,13,38)]; p.c.restore()
def well(p):
    p.fill(oval(512,850,330,70),(60,50,36),80,10); p.shape(curve([(230,600),(230,820),(400,890),(624,890),(794,820),(794,600)],True,.1),'#aeb6bd',K,50); [p.line([(x,y),(x+110,y+8)],8,INK,140) for x,y in((250,700),(400,740),(560,740),(670,700),(300,800),(480,830),(640,800))]; p.shape(oval(512,600,284,92),'#cfd6da',K,14); p.shape(oval(512,606,216,62),'#3f7f9b',K,14)
    for x in(290,734): p.shape(box(x,420,48,400,8),W1,K,10)
    p.shape(box(512,350,460,34,10),W2,K,8); p.line("512,360 512,500",14); p.shape(poly((450,490),(574,490),(556,590),(468,590)),'#c98549',K,12); p.shape(poly((180,300),(340,110),(690,110),(850,300)),'#b34b42',K,26); [p.line([(220+d,y),(810-d,y)],8,INK,130) for y,d in((240,20),(180,70))]
def flarebox(p): p.shape(poly((190,520),(820,520),(860,800),(150,800)),'#e2684f',K,36); p.shape(poly((190,520),(260,250),(760,250),(820,520)),'#c94f3c',K,30); p.shape(poly((240,500),(290,290),(730,290),(780,500)),'#5c3a30',K,10,.2,0); [at(p,x,250,.34,lambda q:(q.c.rotate(0),flare(q))) for x in(230,350,470)]; p.shape(box(505,660,180,110,12),'#fdf0d8',K,10); p.line("440,660 570,660",12,(217,80,63)); p.shape(box(505,526,110,50,8),'#f0c867',K,8)
def drop_crate(p):
    p.shape(curve([(150,380),(250,170),(512,80),(774,170),(874,380,1),(700,330),(512,390,1),(324,330),(150,380,1)],True,.14),'#f6e7c4',K,40); [p.line([(x,370),(512,580)],9) for x in(155,330,512,694,870)]; p.fill(curve([(400,110),(512,82),(624,110),(640,345),(512,388),(384,345)]),(226,104,79),225); p.shape(poly((300,570),(560,600),(560,880),(300,840)),'#93a86a',K,24); p.shape(poly((560,600),(740,560),(740,820),(560,880)),'#74894e',K,18); p.shape(poly((300,570),(480,530),(740,560),(560,600)),'#b0c285',K,10); p.c.save(); p.c.translate(270,540); p.c.scale(.32,.32); med(p,'#e2453c'); p.c.restore()
def trap_(p): snare(p)
def evac(p):
    p.shape(oval(512,640,420,230),'#c3cad0',K,30); p.line(oval(512,640,340,180),20,(253,246,228)); p.line("400,540 380,750",56,(253,246,228)); p.line("624,540 644,750",56,(253,246,228)); p.line("392,646 632,646",50,(253,246,228)); p.line("840,620 840,150",28); p.line("840,620 840,156",12,(207,216,223)); p.shape(curve([(848,150,1),(900,190),(985,165,1),(985,300,1),(910,330),(848,310,1)],True,.12),'#57a05a',K,18); [p.shape(oval(x,y,26),'#ffc83a',K*.8,8) for x,y in((140,600),(310,455),(300,825),(720,825))]
TK=dict(token_supply_cache_chest=(chest,(200,272,626,512)),token_bear_trap_snare=(trap_,(150,260,750,540)),token_field_radio_map=(radio_map,(143,224,740,574)),token_abandoned_car_wreck=(car,(125,320,773,424)),token_roadblock_barricade=(barricade,(83,247,861,565)),token_animal_hunting_trail=(trail,(160,254,694,538)),token_abandoned_campsite=(camp,(130,273,760,502)),token_old_stone_well=(well,(218,145,587,734)),token_signal_flare_box=(flarebox,(196,192,638,648)),token_airdrop_relief_crate=(drop_crate,(137,257,776,547)),token_evac_point=(evac,(79,104,866,773)))
def portrait(a):
    """나무 틀 안의 상반신. 말 그림을 잘라 얹는다"""
    from ui import rr, wood, parch
    import watercolor as WC
    n,bgc,(cx,cy,r)=a; p=WC.Pic(7,1024,1024,1); f=rr(74,74,876,876,90); q=rr(116,116,792,792,64); wood(p,f,q,6,1024,1024,120); parch(p,q,1024,1024,5,bgc); p.c.save(); p.c.clipPath(q,True)
    for x,y,s in((170,900,2.6),(860,920,2.8),(300,880,1.8),(760,890,1.9)): fir(p,x,y,150*s,'#a9ae88','#7f8a70',4,170)
    p.c.restore(); fn=f'/tmp/p{n}.png'; p.save(fn,(1024,1024),.4,.3); b=Image.open(fn)
    m=Image.open(OUT+f'enemies/piece_{n}.png'); z=1024/(2*r)*.80; m=m.resize((round(1024*z),)*2,3); lay=Image.new('RGBA',(1024,1024)); lay.paste(m,(round(512-cx*z),round(512-cy*z)))
    mask=Image.new('L',(1024,1024)); from PIL import ImageChops, ImageDraw; ImageDraw.Draw(mask).rounded_rectangle((122,122,902,902),58,fill=255)
    lay.putalpha(ImageChops.multiply(lay.getchannel('A'),mask)); b.alpha_composite(lay); b.resize((512,512),3).save(N_+f'enemies/portrait_{n}.png')
def poi(n): out(fit(render(POI[n],9),(512,512),(82,60,348,360),1),f'miniatures/poi_{n}.png')
def tok(n): f,b=TK[n]; out(fit(render(f,11),(1024,1024),b,1).resize((512,512),3),f'tokens/{n}.png')
def card(a):
    fn,src=a; fr=Image.open(N_+'cards/frame_card_standard.png').convert('RGBA'); im=Image.open(N_+src).convert('RGBA'); im=im.crop(im.getchannel('A').point(lambda v:255*(v>12)).getbbox())
    fr.alpha_composite(fit(im,fr.size,(150,190,545,470))); fr.resize((504,706),3).save(N_+fn) if os.makedirs(os.path.dirname(N_+fn),exist_ok=True) is None else 0
def cards():
    I=lambda k,s=None:(f'items/card_{k}.png',f'items/{s or k}.png')
    L=[I(k) for k in "antibiotics bandage branch campfire canned_food chocolate cloth crowbar disinfectant dried_meat duct_tape empty_bottle flint knife lockpick matches medkit painkiller polluted_water radio_clue ration_pack rope scrap_metal snare spear stone torch water_bottle winter_coat wood_log".split()]+[I('purification_tablets','purification_tablet'),I('wild_berries','wild_berry'),I('wild_herbs','wild_herb')]
    for d in('conditions','cards'): L+=[(f'{d}/card_{k}.png',f'ui/icons/icon_debuff_{k}.png') for k in('bleeding','hypothermia','infection')]
    L+=[(f'enemies/card_{k}.png',f'enemies/piece_{k}.png') for k in('horde','hound','raider','seeker','zombie')]
    L+=[('cards/card_supply_post.png','miniatures/poi_supply_post.png'),('cards/card_survival_bonus.png','relics/medic_badge.png')]+[(f'pois/card_{k}.png',v) for k,v in dict(camp_ruin='tokens/token_abandoned_campsite.png',camp_tent='miniatures/poi_tent.png',cave='miniatures/poi_cave.png',checkpoint='tokens/token_roadblock_barricade.png',house='miniatures/poi_house.png',military_post='miniatures/poi_supply_post.png',supply_post='miniatures/poi_supply_post.png').items()]
    return L
PT=[('player','#dfe2c4',(462,225,205)),('zombie','#dcdcb8',(372,200,185)),('raider','#ecd8b4',(508,215,185)),('seeker','#d6d9d0',(548,215,190)),('horde','#dcd2cc',(506,255,200)),('hound','#ead9b6',(232,372,210))]
def go(a): globals()[a[0]](a[1])
if __name__=='__main__':
    J=[('poi',k) for k in POI]+[('trace',k) for k in TRACES]+[('tok',k) for k in TK]+[('portrait',r) for r in PT]
    with Pool(4) as P: P.map(go,J,1); P.map(card,cards())
