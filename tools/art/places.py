from items import *
K=12
def pad(p,c='#a9c65c',rx=430,y=800):
    p.fill(oval(520,y+22,rx+6,110),(60,50,36),80,10); p.shape(curve([(512+math.cos(a*.524)*rx*(1+.05*math.sin(a*3.1)),y+math.sin(a*.524)*104*(1+.05*math.cos(a*2.3))) for a in range(12)]),c,K,24,.3,.3)
    for x,yy in((190,800),(300,868),(760,866),(850,790)): T.tuft(p,x,yy,(104,142,52),1.1)
def at(p,x,y,s,f,*a): p.c.save(); p.c.translate(x,y); p.c.scale(s,s); f(p,*a); p.c.restore()
def planks(p,q,c,ys,x0,x1,ink=7): p.shape(q,c,K,30); ins(p,q,lambda:[p.line([(x0,y),(x1,y)],ink,INK,130) for y in ys])
def house(p):
    pad(p); planks(p,poly((270,440),(620,470),(620,850),(270,800)),'#e0c79c',range(500,860,52),250,640); planks(p,poly((620,470),(800,420),(800,780),(620,850)),'#c2a273',range(480,860,52),610,810)
    p.shape(box(700,240,80,170,6),'#a8584a',K,14); p.shape(poly((445,190),(730,190),(870,440),(640,500)),'#8d3b3c',K,30); p.shape(poly((445,190),(650,500),(220,470)),'#e8d3a8',K,20); p.shape(poly((445,170),(490,190),(690,500),(640,520),(445,240),(250,490),(200,470)),'#b34b42',K,20); 
    for i in range(3): p.line([(520+i*30,250+i*70),(770+i*36,250+i*70)],8,INK,120)
    p.shape(poly((390,590),(500,598),(500,834),(390,820)),'#7c4a2c',K,16); p.fill(oval(480,716,10),(240,200,103)); p.shape(box(445,390,80,80,8),'#6fa3b8',K,10); p.line("405,390 485,390",8); p.line("445,350 445,430",8); p.shape(poly((670,570),(750,550),(750,660),(670,684)),'#4b3a3e',K,8); p.line("660,600 765,640",22); p.line("660,600 765,640",9,(196,150,96))
def tentp(p): pad(p); at(p,90,30,.82,IC.tent); at(p,650,560,.32,IC.pack)
def firep(p):
    pad(p,'#c9a878',360,790); 
    for a in range(12): t=a*.524; p.shape(oval(512+280*math.cos(t),800+76*math.sin(t),58,42),'#aeb6bd',K,14) if math.sin(t)<.1 else None
    at(p,180,180,.65,campfire)
    for a in range(12): t=a*.524; p.shape(oval(512+280*math.cos(t),800+76*math.sin(t),58,42),'#c3cad0',K,14) if math.sin(t)>=.1 else None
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
POI=dict(house=house,tent=tentp,campfire=firep,cave=cave,lab=lab,supply_post=post,windmill=windmill,nest=nest)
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
def camp(p): p.shape(curve([(90,850),(180,700),(512,640),(860,690),(960,850),(512,930)]),'#c9a878',K,24); at(p,330,120,.62,IC.tent); at(p,60,470,.42,campfire); at(p,770,640,.24,wood_log)
def trap_(p): snare(p)
def evac(p):
    p.shape(oval(512,640,420,230),'#c3cad0',K,30); p.line(oval(512,640,340,180),20,(253,246,228)); p.line("400,540 380,750",56,(253,246,228)); p.line("624,540 644,750",56,(253,246,228)); p.line("392,646 632,646",50,(253,246,228)); p.line("840,620 840,150",28); p.line("840,620 840,156",12,(207,216,223)); p.shape(curve([(848,150,1),(900,190),(985,165,1),(985,300,1),(910,330),(848,310,1)],True,.12),'#57a05a',K,18); [p.shape(oval(x,y,26),'#ffc83a',K*.8,8) for x,y in((140,600),(310,455),(300,825),(720,825))]
TK=dict(token_supply_cache_chest=(chest,(200,272,626,512)),token_bear_trap_snare=(trap_,(150,260,750,540)),token_field_radio_map=(radio_map,(143,224,740,574)),token_abandoned_car_wreck=(car,(125,320,773,424)),token_roadblock_barricade=(barricade,(83,247,861,565)),token_animal_hunting_trail=(trail,(160,254,694,538)),token_abandoned_campsite=(camp,(130,273,760,502)),token_old_stone_well=(well,(218,145,587,734)),token_signal_flare_box=(flarebox,(196,192,638,648)),token_airdrop_relief_crate=(drop_crate,(137,257,776,547)),token_evac_point=(evac,(79,104,866,773)))
def ring(a):
    n,c,d=a; p=Pic(3,1024,1024,1); e=lambda x,y,rx,ry:oval(x,y,rx,ry); body=skia.Op(skia.Op(e(448,376,380,206),e(448,448,408,228),skia.PathOp.kUnion_PathOp),e(448,372,262,120),skia.PathOp.kDifference_PathOp)
    p.shape(body,d,14,20,.3,0); top=skia.Op(e(448,372,384,206),e(448,372,262,120),skia.PathOp.kDifference_PathOp); p.shape(top,c,11,16,.2,.5); p.save(N_+f'pieces/base_ring_{n}.png',(512,512),1,.6)
def portrait(a):
    n,bgc,(cx,cy,r)=a; p=Pic(7,1024,1024,1); from ui import rr; f=rr(70,70,884,884,110); p.shape(f,WOOD_,20,30); q=rr(112,112,800,800,80); p.shape(q,bgc,13,0,0,0); p.c.save(); p.c.clipPath(q,True); p.fill(oval(512,470,330),(255,250,226),150,50)
    for x,y,s in((170,880,2.6),(860,900,2.8),(300,850,1.8),(760,860,1.9)): T.pine(p,x,y,s,'#8fb58a')
    p.fill(oval(512,980,560,170),(170,196,96)); p.c.restore(); fn=f'/tmp/p{n}.png'; p.save(fn,(1024,1024),1,.6); b=Image.open(fn)
    m=Image.open(OUT+f'enemies/piece_{n}.png'); z=1024/(2*r)*.80; m=m.resize((round(1024*z),)*2,3); lay=Image.new('RGBA',(1024,1024)); lay.paste(m,(round(512-cx*z),round(512-cy*z)))
    k=Pic(1,1024,1024,1); k.fill(rr(118,118,788,788,74),(255,255,255)); k.save('/tmp/k'+n+'.png',(1024,1024),0,0); mask=Image.open('/tmp/k'+n+'.png').getchannel('A'); from PIL import ImageChops
    lay.putalpha(ImageChops.multiply(lay.getchannel('A'),mask)); b.alpha_composite(lay); b.resize((512,512),3).save(N_+f'enemies/portrait_{n}.png')
WOOD_='#b98350'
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
RG=[('player','#f6c945','#c8902a'),('low','#6fc08a','#3f8a5c'),('medium','#f39a4a','#c46a24'),('high','#ec6455','#b13a30')]
PT=[('player','#bfe0d8',(515,335,260)),('zombie','#d6dcae',(515,370,260)),('raider','#f1d2a8',(515,350,260)),('seeker','#cdd9e4',(515,350,280)),('horde','#dccfe0',(512,370,300)),('hound','#ecd9b4',(800,370,290))]
def go(a): globals()[a[0]](a[1])
if __name__=='__main__':
    J=[('poi',k) for k in POI]+[('tok',k) for k in TK]+[('ring',r) for r in RG]+[('portrait',r) for r in PT]
    with Pool(4) as P: P.map(go,J,1); P.map(card,cards())
