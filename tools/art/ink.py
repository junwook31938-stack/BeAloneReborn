"""잉크 선 + 수채화 느낌의 말을 코드로 그리는 작은 도구. 좌표계는 1024x1024."""
import skia, numpy as np, math, random
from scipy.ndimage import gaussian_filter, map_coordinates
import os
HERE=os.path.dirname(os.path.abspath(__file__))+'/'
# 그림을 저장할 곳. 바로 게임 폴더에 쓴다
OUT=os.environ.get('ART_OUT',HERE+'../../godot/art/').rstrip('/')+'/'
SS = 2
INK = (52, 34, 26)

def col(c, a=255):
    if isinstance(c, str): c = tuple(int(c[i:i+2], 16) for i in (1, 3, 5))
    return skia.Color(*c[:3], a)

def pts(s):
    if not isinstance(s, str): return [(p[0], p[1], len(p) > 2 and p[2]) for p in s]
    out = []
    for t in s.split():
        k = t.endswith('!'); x, y = t.rstrip('!').split(','); out.append((float(x), float(y), k))
    return out

def curve(s, closed=True, k=0.17):
    """점을 부드럽게 잇는다. 'x,y!'는 뾰족한 모서리."""
    p = pts(s); n = len(p); path = skia.Path(); path.moveTo(*p[0][:2])
    for i in range(n if closed else n - 1):
        a, b = p[i], p[(i+1) % n]
        pr = p[(i-1) % n] if closed or i > 0 else a
        nx = p[(i+2) % n] if closed or i + 2 < n else b
        c1 = a[:2] if a[2] else (a[0] + (b[0]-pr[0])*k, a[1] + (b[1]-pr[1])*k)
        c2 = b[:2] if b[2] else (b[0] - (nx[0]-a[0])*k, b[1] - (nx[1]-a[1])*k)
        path.cubicTo(*c1, *c2, *b[:2])
    if closed: path.close()
    return path

def oval(x, y, rx, ry=None, rot=0):
    p = skia.Path(); ry = ry or rx; p.addOval(skia.Rect.MakeLTRB(x-rx, y-ry, x+rx, y+ry))
    if rot: p.transform(skia.Matrix().setRotate(rot, x, y))
    return p

def box(x, y, w, h, r=14, rot=0):
    p = skia.Path(); p.addRoundRect(skia.Rect.MakeXYWH(x-w/2, y-h/2, w, h), r, r)
    if rot: p.transform(skia.Matrix().setRotate(rot, x, y))
    return p

def limb(*joints):
    """(x, y, 반지름)을 잇는 굵기가 변하는 팔다리"""
    j = joints; c = []
    if len(j) == 2: j = (j[0], tuple((a+b)/2 for a, b in zip(*j)), j[1])
    q = [2*b-(a+c_)/2 for a, b, c_ in zip(*j)]
    for i in range(17):
        t = i/16; c.append([(1-t)**2*a + 2*t*(1-t)*b + t*t*d for a, b, d in zip(j[0], q, j[2])])
    L, R = [], []
    for i, (x, y, r) in enumerate(c):
        a, b = c[max(0, i-1)], c[min(16, i+1)]; dx, dy = b[0]-a[0], b[1]-a[1]; m = math.hypot(dx, dy) or 1
        L.append((x+dy/m*r, y-dx/m*r)); R.append((x-dy/m*r, y+dx/m*r))
    p = skia.Path(); p.addPoly([skia.Point(*v) for v in L + R[::-1]], True)
    for e in (c[0], c[-1]): p = skia.Op(p, oval(e[0], e[1], e[2]), skia.PathOp.kUnion_PathOp)
    return p

def fur(path, length=20, step=22, flow=(0, 1), seed=1, where=None):
    """외곽선을 털끝처럼 뾰족하게 만든다. where(x,y)가 0..1로 길이를 조절."""
    rnd = random.Random(seed); c = skia.PathMeasure(path, False); L = c.getLength()
    cuts = [0.0]
    while cuts[-1] < L-step*.8: cuts.append(cuts[-1]+step*rnd.uniform(.7, 1.9))
    cuts[-1] = L-.01; out = skia.Path(); inside = path.contains
    for i in range(len(cuts)-1):
        a, b, e = (c.getPosTan(v) for v in (cuts[i], cuts[i]*.45+cuts[i+1]*.55, cuts[i+1]))
        P, T = b; nx, ny = T.y(), -T.x()
        if inside(P.x()+nx*4, P.y()+ny*4): nx, ny = -nx, -ny
        ln = length*(cuts[i+1]-cuts[i])/step*rnd.uniform(.35, .95)*(where(P.x(), P.y()) if where else 1)
        tip = (P.x()+nx*ln*.6+flow[0]*ln*.8, P.y()+ny*ln*.6+flow[1]*ln*.8)
        A, E = a[0], e[0]
        if i == 0: out.moveTo(A)
        out.quadTo((A.x()+tip[0])/2+nx*ln*.3, (A.y()+tip[1])/2+ny*ln*.3, *tip)
        out.quadTo((E.x()+tip[0])/2-nx*ln*.05, (E.y()+tip[1])/2-ny*ln*.05, E.x(), E.y())
    out.close(); return out

class Pic:
    def __init__(s, seed=1, w=1024, h=1024, ss=SS):
        s.w, s.h, s.ss = w, h, ss; s.sf = skia.Surface(round(w*ss), round(h*ss)); s.c = s.sf.getCanvas(); s.c.scale(ss, ss); s.rnd = random.Random(seed); s.seed = seed
    def shadow(s, x, y, rx, ry):
        for k, a in ((1, 46), (.8, 40)):
            s.c.drawPath(oval(x, y, rx*k, ry*k), skia.Paint(Color=skia.Color(70, 50, 38, a), AntiAlias=True, MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, 5)))
    def _p(s, c, a=255, **k): return skia.Paint(Color=col(c, a), AntiAlias=True, **k)
    def fill(s, path, c, a=255, blur=0, mode=None):
        p = s._p(c, a)
        if blur: p.setMaskFilter(skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, blur))
        if mode: p.setBlendMode(mode)
        s.c.drawPath(path, p)
    def line(s, path, w=5, c=INK, a=255):
        if not isinstance(path, skia.Path): path = curve(path, False)
        s.c.drawPath(path, s._p(c, a, Style=skia.Paint.kStroke_Style, StrokeWidth=w, StrokeCap=skia.Paint.kRound_Cap, StrokeJoin=skia.Paint.kRound_Join))
    def tick(s, x, y, dx, dy, w=5, c=INK, a=255, bend=.12):
        """끝이 가늘어지는 펜 자국"""
        m = math.hypot(dx, dy) or 1; nx, ny = -dy/m*w/2, dx/m*w/2; mx, my = x+dx/2-dy*bend, y+dy/2+dx*bend
        p = skia.Path(); p.moveTo(x+nx, y+ny); p.quadTo(mx+nx, my+ny, x+dx, y+dy); p.quadTo(mx-nx, my-ny, x-nx, y-ny); p.close(); s.fill(p, c, a)
    def shape(s, path, c, ink=8, sh=22, shade=.34, hi=.30, clip=None):
        """면 하나: 바탕색, 오른쪽 아래 그늘, 왼쪽 위 빛, 가장자리에 고인 물감, 잉크 선"""
        if not isinstance(path, skia.Path): path = curve(path)
        s.fill(path, c); K = s.c; K.save(); K.clipPath(path, True)
        M = skia.BlendMode.kMultiply
        def crescent(d):
            q = skia.Path(path); q.offset(d[0], d[1]); return skia.Op(path, q, skia.PathOp.kDifference_PathOp)
        if shade:
            for k, w in ((1, .75), (.5, .5)):
                q = crescent((-sh*k, -sh*1.15*k))
                if q: s.fill(q, (118, 92, 112), int(255*shade*w), blur=sh*.16, mode=M)
        if hi:
            q = crescent((sh*.5, sh*.55))
            if q: s.fill(q, (255, 246, 214), int(255*hi), blur=sh*.14)
        e = s._p((110, 74, 60), 105, Style=skia.Paint.kStroke_Style, StrokeWidth=min(18, max(ink, 3)*2), MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, min(4, max(ink, 3)*.5))); e.setBlendMode(M); K.drawPath(path, e)
        if clip: clip()
        K.restore()
        if ink:
            s.line(path, ink)
            q = skia.Path(path); q.offset(ink*.2, ink*.3); s.line(q, ink*.72)   # 아래·오른쪽이 살짝 굵은 펜 선
        return path
    def hairs(s, path, n, ln, flow, cs, w=5, a=150, area=None):
        b = path.getBounds(); K = s.c; K.save(); K.clipPath(path, True)
        for _ in range(n):
            x, y = s.rnd.uniform(b.left(), b.right()), s.rnd.uniform(b.top(), b.bottom())
            if not path.contains(x, y) or (area and not area(x, y)): continue
            f = flow(x, y) if callable(flow) else flow; l = ln*s.rnd.uniform(.6, 1.3); j = s.rnd.uniform(-.25, .25)
            s.tick(x, y, (f[0]-f[1]*j)*l, (f[1]+f[0]*j)*l, w*s.rnd.uniform(.7, 1.2), s.rnd.choice(cs), a)
        K.restore()
    def patch(s, x, y, w, h, c, rot=0):
        s.shape(box(x, y, w, h, 5, rot), c, 4, 8)
        r = math.radians(rot)
        for sx, sy, ux, uy in ((-w/2, 0, 1, 0), (w/2, 0, 1, 0), (0, -h/2, 0, 1), (0, h/2, 0, 1)):
            f = lambda px, py: (x+px*math.cos(r)-py*math.sin(r), y+px*math.sin(r)+py*math.cos(r))
            p, q = f(sx-ux*6, sy-uy*6), f(sx+ux*6, sy+uy*6); s.line([p, q], 3.5)
    def eye(s, x, y, rx=11, ry=17, c=(38, 26, 22)):
        s.fill(oval(x, y, rx, ry), c); s.fill(oval(x-rx*.28, y-ry*.38, rx*.36), (255, 252, 240))
    def save(s, fn, out=None, wobble=1.0, tex=1.0, sticker=0):
        """out: 저장할 (폭, 높이). 손떨림, 번짐, 종이결을 입힌 뒤 줄여서 저장한다."""
        from PIL import Image
        import os; os.makedirs(os.path.dirname(fn) or '.', exist_ok=True)
        im = s.sf.toarray(colorType=skia.kRGBA_8888_ColorType).astype(np.float32); g = np.random.default_rng(s.seed)
        H, W = im.shape[:2]; q = s.ss/2
        def noise(sig, amp):
            sig *= q; k = max(1, int(sig/3)); z = gaussian_filter(g.standard_normal((H//k+3, W//k+3)).astype(np.float32), sig/k); z = z/z.std()*amp
            return map_coordinates(z, np.mgrid[0:H, 0:W].astype(np.float32)/k, order=1)
        a = im[..., 3:]/255; pm = np.concatenate([im[..., :3]*a, im[..., 3:]], -1)
        if wobble:
            yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); dx, dy = noise(26, 2.1*q*wobble), noise(26, 2.1*q*wobble)
            pm = np.stack([map_coordinates(pm[..., i], [yy+dy, xx+dx], order=1, mode='nearest') for i in range(4)], -1)
        a = pm[..., 3:]/255; rgb = pm[..., :3]/np.maximum(a, 1e-3)
        lum = rgb.mean(-1, keepdims=True)/255; k = np.clip(lum*1.5, .15, 1)*tex
        rgb = rgb*(1+(noise(60, .045)+noise(14, .030)+noise(2.2, .028))[..., None]*k)
        rgb += noise(80, 2.4)[..., None]*np.array([1, .1, -1], np.float32)*k
        o = np.clip(np.concatenate([np.clip(rgb, 0, 255)*a, pm[..., 3:]], -1), 0, 255).astype(np.uint8)
        i = Image.fromarray(o, 'RGBa').resize(out or (round(s.w), round(s.h)), Image.BOX if not out else Image.LANCZOS)
        i = i.convert('RGBA')
        if sticker:   # 어두운 바탕에서도 보이게 크림색 테두리를 두른다
            from PIL import ImageFilter
            z = i.getchannel('A').filter(ImageFilter.GaussianBlur(sticker*.55)).point(lambda v: min(255, max(0, (v-14)*9)))
            b = Image.new('RGBA', i.size, (255, 247, 226, 0)); b.putalpha(z); b.alpha_composite(i); i = b
        i.save(fn)

_tf = None
def text(p, t, x, y, size, c, ink=0, font=HERE+'lilita.ttf', sp=0):
    """가운데 맞춤 글자. ink는 외곽선 굵기"""
    global _tf; _tf = _tf or skia.Typeface.MakeFromFile(font); f = skia.Font(_tf, size); w = f.measureText(t)
    b = skia.TextBlob.MakeFromString(t, f)
    if ink: p.c.drawTextBlob(b, x-w/2, y, p._p(INK, 255, Style=skia.Paint.kStroke_Style, StrokeWidth=ink, StrokeJoin=skia.Paint.kRound_Join))
    p.c.drawTextBlob(b, x-w/2, y, p._p(c)); return w
