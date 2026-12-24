"""가는 펜 선 + 투명 수채화. 모든 그림이 이 도구를 쓴다."""
from ink import *
from ink import Pic as _Pic
import colorsys, sys
SEP=(58,42,32); MUL=skia.BlendMode.kMultiply
def rgb(c): return tuple(int(c[i:i+2],16) for i in(1,3,5)) if isinstance(c,str) else tuple(c[:3])
def mix(a,b,t): a,b=rgb(a),rgb(b); return tuple(round(x*(1-t)+y*t) for x,y in zip(a,b))
def poly(q,closed=True): 
    p=skia.Path(); p.addPoly([skia.Point(float(x),float(y)) for x,y in q],closed); return p
def smooth(q,closed=False,k=.17): return curve([(x,y) for x,y in q],closed,k)
def jag(r,a,b,amp,n=4):
    """a에서 b까지 손으로 그은 듯 꺾이는 선"""
    q=[a,b]
    for _ in range(n):
        o=[q[0]]
        for u,v in zip(q,q[1:]):
            dx,dy=v[0]-u[0],v[1]-u[1]; t=r.uniform(.35,.65); d=r.uniform(-amp,amp); o+=[(u[0]+dx*t-dy*d,u[1]+dy*t+dx*d),v]
        q=o; amp*=.8
    return q
class Pic(_Pic):
    def wash(s,path,c,a=235,var=.13,edge=.32,to=None,d=(0,1),u=1,n=9,mode=None,blot=None):
        """번진 수채 면. to: 다른 쪽 끝 색, d: 색이 바뀌는 방향, u: 붓 단위"""
        b=path.getBounds(); r=s.rnd; K=s.c
        if b.width()<=0: return path
        lp=skia.Paint(Alpha=a); 
        if mode: lp.setBlendMode(mode)
        K.saveLayer(None,lp); K.save(); K.clipPath(path,True)
        pt=skia.Paint(Color=col(c),AntiAlias=True)
        if to is not None:
            cx,cy=b.centerX(),b.centerY(); hx,hy=b.width()/2*d[0],b.height()/2*d[1]
            pt.setShader(skia.GradientShader.MakeLinear([skia.Point(cx-hx,cy-hy),skia.Point(cx+hx,cy+hy)],[col(c),col(to)]))
        K.drawPaint(pt); S=min(b.width(),b.height(),260*u)
        for i in range(n):
            x,y=r.uniform(b.left(),b.right()),r.uniform(b.top(),b.bottom()); dark=r.random()<.55; rr=S*r.uniform(.12,.4)
            q=smooth([(x+rr*math.cos(t*.785)*r.uniform(.6,1.5)*1.3,y+rr*math.sin(t*.785)*r.uniform(.5,1.2)) for t in range(8)],True)
            cc=blot[i%len(blot)] if blot else mix(c,(40,38,46) if dark else (255,250,228),var*r.uniform(.8,2))
            s.fill(q,cc,150,blur=max(.5,rr*r.choice([.10,.3,.4])))
        if edge:
            p=s._p((92,70,58),int(255*edge),Style=skia.Paint.kStroke_Style,StrokeWidth=5*u,MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle,1.5*u)); p.setBlendMode(MUL); K.drawPath(path,p)
        K.restore(); K.restore(); return path
    def dim(s,path,c=(96,92,112),a=110,blur=0,clip=None):
        K=s.c; K.save()
        if clip: K.clipPath(clip,True)
        s.fill(path,c,a,blur,MUL); K.restore()
    def pen(s,path,w=1.5,c=SEP,a=235,gap=.0,taper=True,rough=.35):
        """굵기가 흔들리고 끝이 가늘어지는 펜 선"""
        if not isinstance(path,skia.Path): path=smooth(path)
        r=s.rnd; it=skia.PathMeasure(path,False)
        while True:
            L=it.getLength()
            if L>.5:
                st=max(w*1.6,L/160); n=max(3,int(L/st)); lf,rt=[],[]; v=1.; ph=r.uniform(0,6)
                def flush():
                    if len(lf)>1: s.fill(poly(lf+rt[::-1]),c,a)
                    lf.clear(); rt.clear()
                skip=0; cl=it.isClosed()
                for i in range(n+1):
                    P,Tn=it.getPosTan(min(L-.01,L*i/n)); t=i/n
                    v+=(1-v)*.25+r.uniform(-rough,rough)*.45; k=max(.35,v)*(1+.25*math.sin(t*7+ph))
                    k*=1+.35*max(0,Tn.x()*.5-Tn.y()*.5) if cl else 1
                    if taper and not cl: k*=min(1,.22+4.5*min(t,1-t))
                    if skip>0: skip-=1; flush(); continue
                    if gap and r.random()<gap: skip=r.randint(1,2)
                    h=w*k/2; lf.append((P.x()-Tn.y()*h,P.y()+Tn.x()*h)); rt.append((P.x()+Tn.y()*h,P.y()-Tn.x()*h))
                flush()
            if not it.nextContour(): break
    def hatch(s,path,ang=60,gap=5,w=.9,c=SEP,a=130,ln=None,keep=None,bend=.06):
        """면 안에 짧은 빗금"""
        r=s.rnd; b=path.getBounds(); K=s.c; K.save(); K.clipPath(path,True); t=math.radians(ang); dx,dy=math.cos(t),math.sin(t); R=math.hypot(b.width(),b.height())/2; ln=ln or R*2
        o=-R
        while o<R:
            q=-R
            while q<R:
                x,y=b.centerX()-dy*o+dx*q,b.centerY()+dx*o+dy*q; l=ln*r.uniform(.6,1.2)
                if keep is None or keep(x+dx*l/2,y+dy*l/2): s.pen([(x,y),(x+dx*l/2-dy*l*bend,y+dy*l/2+dx*l*bend),(x+dx*l,y+dy*l)],w,c,a)
                q+=l*1.12
            o+=gap*r.uniform(.7,1.3)
        K.restore()
    def cast(s,x,y,rx,ry,a=80,c=(70,62,60)): s.fill(oval(x,y,rx,ry),c,a,ry*.35,MUL)
    def blade(s,x,y,h,c=SEP,a=190,u=1,n=4):
        r=s.rnd
        for i in range(n):
            t=(i-(n-1)/2); s.tick(x+t*1.6*u,y+abs(t)*.4*u,t*h*.22+r.uniform(-.1,.1)*h,-h*r.uniform(.7,1.1)*(1-abs(t)*.1),1.5*u,c,a)
# ---- 자연물 ----
def fir(p,x,y,h,c='#5f7a55',dark='#33493c',u=1,a=255,detail=1):
    """늘어진 가지가 층층이 있는 침엽수"""
    r=p.rnd; W=h*r.uniform(.25,.31); n=max(6,int(7+h/(26*u))); n=min(n,13); L,R=[],[]; lean=r.uniform(-.02,.02)*h
    for i in range(1,n+1):
        t=i/n; yy=y-h+h*.93*t**.95; w=W*(t**.82)*r.uniform(.78,1.12)
        for S,sg in((L,-1),(R,1)):
            w2=w*r.uniform(.82,1.15); S.append((x+lean*(1-t)+sg*w2,yy+h*.028*r.uniform(.6,1.5))); 
            if i<n: S.append((x+lean*(1-t)+sg*w2*r.uniform(.42,.58),yy-h*.004*r.uniform(-1,2)))
    p.fill(poly([(x-h*.018,y-h*.09),(x+h*.018,y-h*.09),(x+h*.024,y+h*.012),(x-h*.024,y+h*.012)]),(84,62,46),a)
    q=skia.Path(); q.moveTo(x+lean,y-h)
    S=L+[(x,y-h*.045)]+R[::-1]
    for u0,v in zip([(x+lean,y-h)]+S,S+[(x+lean,y-h)]): q.quadTo((u0[0]+v[0])/2,(u0[1]+v[1])/2+h*.012,v[0],v[1])
    q.close(); p.wash(q,c,a,.16,.35,dark,(.55,.85),u,7)
    p.dim(poly([(x+lean,y-h),(x+W*1.3,y-h*.1),(x+W*1.3,y),(x-W*.1,y),(x+W*.12,y-h*.5)]),(104,104,92),int(120*a/255),h*.02,q)
    if detail:
        p.pen(q,1.25*u*(.7+.3*detail),SEP,int(a*.86),.05); 
        for i in range(2,n):
            t=i/n; yy=y-h+h*.93*t**.95; w=W*(t**.82)
            for _ in range(2+int(t*4*detail)):
                f=r.uniform(-.75,.8); l=w*r.uniform(.12,.26); sg=1 if f>0 else -1; p.tick(x+f*w,yy+r.uniform(-.02,.035)*h,sg*l,l*.55,1.25*u,(36,44,36),int(a*(.75 if f>-.1 else .45)))
    return q
def woods(p,x0,x1,y,h,c,dark,n,u=1,a=255,amp=8,detail=.4):
    r=p.rnd
    for i in sorted(range(n),key=lambda i:r.random()): x=x0+(x1-x0)*(i+r.uniform(.1,.9))/n; fir(p,x,y+r.uniform(-amp,amp),h*r.uniform(.7,1.2),c,dark,u,a,detail)
def peak(p,x,y,w,h,light='#d8d0bb',mid='#a8a79f',shade='#7d8088',foot='#a3a878',u=1,a=255,j=0,ribs=5,ink=1):
    """등성이와 골이 있는 바위산. j: 꼭대기의 좌우 치우침"""
    r=p.rnd; T0=(x+j*w,y-h)
    def side(sg):
        q=[T0]; n=5
        for i in range(1,n+1): t=i/n; q.append((T0[0]+(x+sg*w-T0[0])*t+(r.uniform(-.03,.03)*w if i<n else 0),y-h*(1-t)**1.28+(r.uniform(-.045,.045)*h if i<n else 0)))
        o=[T0]
        for A,B in zip(q,q[1:]): o+=jag(r,A,B,.13,2)[1:]
        return o
    L,R=side(-1),side(1); body=poly(L[::-1]+R[1:]+[(x+w*.6,y+h*.05),(x-w*.6,y+h*.05)])
    p.wash(body,light,a,.09,.18,mix(light,mid,.55),(.3,1),u,10)
    # 큰 등성이: 오른쪽이 그늘
    sp=[T0]; 
    for i in range(1,7): t=i/6; sp.append((T0[0]+(x+w*.10-T0[0])*t+r.uniform(-.075,.075)*w*(1.2-t*.4)*(1 if i%2 else -1)*1.3,y-h*(1-t)))
    S=[T0]
    for A,B in zip(sp,sp[1:]): S+=jag(r,A,B,.16,2)[1:]
    sh=poly(S+[(x+w*1.05,y+h*.06)]+R[::-1]); K=p.c; K.save(); K.clipPath(body,True); p.wash(sh,shade,int(a*.93),.13,.2,mid,(0,1),u,10)
    def rib(A,dirx,ln,wd,cc,al):
        q=jag(r,A,(A[0]+dirx*ln,A[1]+ln),.16,3); z=[(X+wd*math.sin(math.pi*min(1,(i+1)/len(q)))*(r.uniform(.6,1.2)),Y+wd*.35) for i,(X,Y) in enumerate(q)]; pp=poly(q+z[::-1]); p.fill(pp,cc,al,.6*u); return q,pp
    pens=[]
    for i in range(ribs):
        t=(i+.7)/ribs; k=min(len(L)-1,int(t*len(L)*.86)); A=L[k]; A=(A[0]+w*.02,A[1]+h*.02); q,pp=rib(A,r.uniform(.12,.4),(y-A[1])*r.uniform(.45,.8),w*r.uniform(.07,.13),rgb(shade),int(a*.62)); pens.append(q); p.hatch(pp,62,3.6*u,.75*u,SEP,int(90*ink*a/255),16*u) if ink>.4 else 0
        k=min(len(R)-1,int(t*len(R)*.86)); A=R[k]; q,pp=rib((A[0]-w*.02,A[1]+h*.02),-r.uniform(.05,.35),(y-A[1])*r.uniform(.45,.8),-w*r.uniform(.05,.10),mix(light,mid,.45),int(a*.72)); pens.append(q)
    for i in range(3): k=int(len(S)*(.18+.24*i)); q,pp=rib(S[k],-r.uniform(.25,.6),(y-S[k][1])*.42,w*.07,rgb(shade),int(a*.5)); pens.append(q)
    if ink:
        for q in pens: p.pen(poly(q,False),1.05*u,SEP,int(170*ink*a/255),.04)
        p.hatch(sh,63,5.2*u,.8*u,SEP,int(105*ink*a/255),h*.13,lambda X,Y: r.random()<.62 and Y<y-h*.12)
    # 발치는 풀빛으로 풀린다
    p.fill(poly([(x-w*1.2,y-h*.13)]+[(x-w+w*2*i/10,y-h*(.12+.08*math.sin(i*2.1+w))) for i in range(11)]+[(x+w*1.2,y+h),(x-w*1.2,y+h)]),foot,int(a*.8),h*.05); K.restore()
    if ink: p.pen(poly(S,False),1.5*u,SEP,int(210*ink*a/255)); p.pen(poly(L[::-1]+R[1:],False),1.9*u,SEP,int(235*ink*a/255))
    return body
def boulder(p,x,y,s,c='#bcb4a2',shade='#86817c',u=1,tall=None):
    """모난 바위 하나. 윗면은 밝고 오른쪽 면은 그늘"""
    r=p.rnd; n=r.randint(8,11); tl=tall or r.uniform(.55,.95); q=[]
    for i in range(n):
        t=2*math.pi*(i+r.uniform(-.32,.32))/n; k=r.uniform(.84,1.1); q.append((x+math.cos(t)*s*k,y+math.sin(t)*s*(.36 if math.sin(t)>0 else tl)*k))
    P=poly(q); p.cast(x+s*.14,y+s*.34,s*1.1,s*.2,90); p.wash(P,c,255,.12,.22,mix(c,shade,.45),(.4,1),u,6); K=p.c; K.save(); K.clipPath(P,True)
    m=(x+r.uniform(-.2,.3)*s,y-s*tl*r.uniform(.25,.5)); lo=(x+r.uniform(-.15,.35)*s,y+s*.5); e1=jag(r,m,lo,.16,2); e2=jag(r,m,(x+s*1.1,y-s*tl*r.uniform(.45,.75)),.14,2); e3=jag(r,m,(x-s*1.1,y-s*tl*r.uniform(.0,.3)),.14,2)
    f=poly(e1[::-1]+e2[1:]+[(x+s*1.2,y+s)]); p.wash(f,shade,225,.13,.12,None,(0,1),u,4); p.hatch(f,68+r.uniform(-8,8),3.6*u,.85*u,SEP,115,s*.4,lambda X,Y:r.random()<.75)
    p.pen(poly(e1,False),1.05*u,SEP,190,.05); p.pen(poly(e3,False),.95*u,SEP,150,.1); p.pen(poly(e2,False),.9*u,SEP,120,.12)
    for _ in range(2): X,Y=x+r.uniform(-.7,.1)*s,y-r.uniform(-.2,.4)*s; p.pen(jag(r,(X,Y),(X+r.uniform(-.1,.15)*s,Y+s*r.uniform(.15,.3)),.2,2),.8*u,SEP,130)
    K.restore(); p.pen(P,1.5*u); return P
def crag(p,x,y,w,h,u=1,c='#c0b7a3',shade='#89837c'):
    """풀밭에 드러난 바위 턱: 크고 작은 바위를 겹친다"""
    r=p.rnd; L=[(x+w*t+r.uniform(-.05,.05)*w,y+r.uniform(-.1,.12)*h+abs(t)*h*.25,h*(1.0-abs(t)*1.1)*r.uniform(.75,1.1)) for t in(-.42,-.22,-.02,.2,.4)]
    for X,Y,s in sorted(L,key=lambda q:q[1]): boulder(p,X,Y,max(s*.62,h*.22),c,shade,u,r.uniform(.8,1.25))
    for i in range(7): grass(p,x+r.uniform(-.55,.55)*w,y+h*r.uniform(.22,.42),.8,(92,100,58),u)
def bush(p,x,y,s,c='#7f8d58',dark='#4c5c3c',u=1):
    r=p.rnd; q=[(x+math.cos(i*.45)*s*r.uniform(.85,1.1),y-s*.35+math.sin(i*.45)*s*.55*r.uniform(.85,1.1)) for i in range(14)]; P=curve(q,True,.25); p.cast(x+s*.1,y+s*.18,s*1.05,s*.2,80); p.wash(P,c,255,.16,.3,dark,(.5,.9),u,8); p.pen(P,1.1*u,SEP,190,.12)
    for _ in range(int(16)): a,b=r.uniform(-.75,.75)*s,r.uniform(-.75,.05)*s; p.pen([(x+a,y+b),(x+a+3*u,y+b-3*u),(x+a+6*u,y+b)],.9*u,(44,50,34),150)
def grass(p,x,y,s=1,c=(82,92,54),u=1): p.blade(x,y,9*s*u,c,210,u,p.rnd.randint(3,5))
def flame(p,x,y,s,u=1):
    """나무 더미 위의 모닥불. s: 불꽃 높이"""
    r=p.rnd; p.fill(oval(x,y-s*.3,s*1.5,s*1.0),(255,196,96),90,s*.35)
    for i in range(11): t=i/11*6.28; 
    ring=[(x+math.cos(i/11*6.28)*s*.66,y+s*.08+math.sin(i/11*6.28)*s*.2) for i in range(11)]
    for X,Y in sorted(ring,key=lambda q:q[1])[:5]: boulder(p,X,Y,s*.13,'#a9a298','#77747a',u*.7)
    p.fill(oval(x,y+s*.06,s*.5,s*.14),(66,48,40),220,s*.03)
    for a,b in((-.42,.42),(.42,-.38),(-.2,.3)): q=limb((x+a*s,y+s*.10,s*.06),(x+b*s*.4,y-s*.14,s*.05)); p.wash(q,'#8a6244',255,.12,.3,None,(0,1),u*.6,3); p.pen(q,1.1*u)
    F=lambda k,o:curve([(x-.30*s*k,y+.02*s),(x-.36*s*k,y-.26*s*k),(x-.17*s*k+o,y-.50*s*k),(x-.20*s*k,y-.74*s*k,1),(x-.02*s*k,y-.60*s*k),(x+.05*s*k+o,y-1.0*s*k,1),(x+.20*s*k,y-.62*s*k),(x+.27*s*k,y-.70*s*k,1),(x+.36*s*k,y-.28*s*k),(x+.28*s*k,y+.02*s)])
    p.wash(F(1,0),'#e88a3c',250,.08,.2,'#d9622e',(0,-1),u,5); p.fill(F(.72,s*.02),(247,186,84),245,.6*u); p.fill(F(.42,0),(255,238,176),245,.8*u); p.pen(F(1,0),1.2*u,(122,58,34),220)
    for X,Y in sorted(ring,key=lambda q:q[1])[5:]: boulder(p,X,Y,s*.15,'#b9b1a5','#807c80',u*.7)
def a_tent(p,x,y,s,c='#d9c49a',shade='#a98f68',inner='#5a4638',u=1):
    """능선 줄이 처진 군용 천막. s: 앞면 높이"""
    P=lambda a,b:(x+a*s,y+b*s); p.cast(x-s*.2,y+s*.03,s*1.75,s*.17,95)
    A=P(.18,-1.02); B=P(-1.02,-1.16); r=p.rnd
    # 옆면(왼쪽)
    sd=curve([(*A,1),(*P(-.42,-1.03),0),(*B,1),(*P(-1.42,-.46),0),(*P(-1.52,-.34),1),(*P(-1.0,-.24),0),(*P(-.45,-.18),1)],True,.12); p.wash(sd,c,255,.1,.3,mix(c,shade,.35),(.2,1),u,8)
    low=poly([P(-1.52,-.34),P(-.45,-.18),P(-.45,.05),P(-1.5,-.10)]); p.wash(low,shade,255,.1,.3,None,(0,1),u,5); p.hatch(low,84,4*u,.8*u,SEP,110,s*.14)
    # 앞면
    fr=curve([(*A,1),(*P(-.16,-.62),0),(*P(-.45,-.18),1),(*P(-.45,.05),1),(*P(.80,.08),1),(*P(.80,-.16),1),(*P(.46,-.60),0)],True,.10); p.wash(fr,mix(c,'#fff3d2',.25),255,.08,.3,c,(.6,.6),u,6)
    op=curve([(*P(.17,-.92),1),(*P(.02,-.42),0),(*P(-.10,.05),1),(*P(.44,.07),1),(*P(.34,-.42),0)],True,.1); p.wash(op,inner,255,.14,.4,'#84694e',(.2,1),u,4); p.hatch(op,80,3.6*u,.8*u,(30,20,16),130,s*.3)
    fl=curve([(*P(.17,-.92),1),(*P(.34,-.42),0),(*P(.44,.07),1),(*P(.60,.05),1),(*P(.50,-.34),0)],True,.1); p.wash(fl,shade,240,.1,.3,None,(0,1),u,3); p.pen(fl,1.2*u); p.hatch(fl,78,4*u,.8*u,SEP,110,s*.2)
    for q in(sd,low,fr,op): p.pen(q,1.7*u)
    # 주름
    for i in range(7): a=-.92+i*.17; p.pen([P(a,-1.1+.04*i),P(a-.12-r.uniform(0,.1),-.75),P(a-.3+.09*i*.6,-.36+.02*i)],.9*u,SEP,95+25*(i%3))
    for a,b in((-.02,-.33),(.62,.74)): p.pen([P(.14,-.86),P(a,-.45),P(b,-.06)],.9*u,SEP,110)
    p.pen([P(-.45,-.18),P(-1.52,-.34)],1.5*u); 
    for a,b,e,f in((.18,-1.02,1.18,.12),(-1.52,-.34,-1.92,.0),(-.95,-.25,-1.25,.13),(-.45,-.18,-.72,.17),(.80,-.16,1.05,.14)): p.pen([P(a,b),P((a+e)/2,(b+f)/2+.02),P(e,f)],1*u,(112,88,62),230); p.tick(*P(e,f+.03),-3*u,-8*u,2.6*u)
    for q in(A,B): p.pen([(q[0],q[1]+s*.04),(q[0]+.01*s,q[1]-s*.09)],2.6*u)
def tone(c):
    r,g,b=[v/255 for v in rgb(c)]; h,l,s=colorsys.rgb_to_hls(r,g,b); c2=colorsys.hls_to_rgb(h,l*.93,s*.66); return mix([v*255 for v in c2],(150,116,72),.12)
class Toned(Pic):
    """굵은 선으로 짜 둔 모양(아이콘, 아이템, 시설)을 가는 펜 선과 가라앉은 색으로 바꿔 그린다"""
    def shape(s,path,c,ink=8,sh=22,shade=.34,hi=.30,clip=None):
        if not isinstance(path,skia.Path): path=curve(path)
        c=tone(c); s.wash(path,c,255,.10,.30,mix(c,(60,44,40),.35),(.6,.8),3,7)
        if sh and shade:
            q=skia.Path(path); q.offset(-sh*.8,-sh*.8); z=skia.Op(path,q,skia.PathOp.kDifference_PathOp)
            if z: s.dim(z,(112,98,104),120,sh*.12,path); s.hatch(z,62,15,3.4,SEP,115,50,lambda x,y:s.rnd.random()<.6) if sh>18 else 0
        if clip: s.c.save(); s.c.clipPath(path,True); clip(); s.c.restore()
        if ink: s.pen(path,max(3,ink*.62))
        return path
    def line(s,path,w=5,c=INK,a=255):
        if rgb(c)==INK: c=SEP; w*=.78
        else: c=tone(c)
        Pic.line(s,path,w,c,a)
    def fill(s,path,c,a=255,blur=0,mode=None): Pic.fill(s,path,c if mode else (tone(c) if rgb(c)!=INK and sum(rgb(c))<740 else c),a,blur,mode)
