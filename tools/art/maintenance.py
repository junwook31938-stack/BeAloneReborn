"""전투 후 정비 3택 그림(ui/maintenance/*.png, 768x384)."""
from watercolor import *
import icons as IC, items as IT, tiles as T, skia, sys
W, H = 1024, 512
Pic = Toned
def put(p, f, x, y, s, a=0):
    """1024 칸 기준으로 그리는 f를 (x, y)에 s배로 놓는다"""
    p.c.save(); p.c.translate(x, y); p.c.rotate(a); p.c.scale(s, s); p.c.translate(-512, -512); f(p); p.c.restore()
def wash(p, c, c2):
    p.fill(curve([(40, 90), (260, 30), (620, 40), (960, 70), (990, 280), (950, 460), (640, 486), (280, 478), (50, 430)], True, .2), c, 255, 10)
    p.fill(oval(512, 400, 400, 70), c2, 150, 24)
def sole(p, x, y, a, s=1):
    p.c.save(); p.c.translate(x, y); p.c.rotate(a); p.c.scale(s, s)
    p.fill(curve([(-20, -52), (4, -64), (26, -46), (24, -6), (12, 18), (-12, 18), (-24, -10)]), '#6b4c35', 215)
    p.fill(curve([(-13, 30), (12, 30), (16, 50), (0, 64), (-15, 52)]), '#6b4c35', 215); p.c.restore()
def cover_tracks(p):
    wash(p, '#d5dfa6', '#a8bf6a')
    p.shape(curve([(400, 480, 1), (450, 330), (560, 230), (520, 130), (600, 130), (680, 240), (640, 350), (700, 480, 1)], True, .16), '#e3c48e', 6, 18, .2)
    for x, y, s, c in ((150, 330, 1.5, '#4c8544'), (262, 290, 1.25, '#5d9a6a'), (350, 230, .9, '#6aa873'), (770, 230, .95, '#6aa873'), (870, 310, 1.45, '#4c8544')): T.pine(p, x, y, s, c)
    for i, (x, y, a, s) in enumerate(((520, 430, 8, .95), (600, 372, 14, .82), (556, 306, 10, .7), (606, 254, -8, .58), (566, 204, -14, .46))): sole(p, x, y, a, s)
    put(p, lambda q: IT.branch(q), 800, 390, .30, -18)   # 발자국을 쓸어 낸 나뭇가지
    for i in range(4): p.line([(660, 440-i*26), (704, 424-i*24), (742, 430-i*20)], 5, (139, 90, 52), 170)
    for x, y in ((60, 440), (200, 440), (330, 430), (940, 440), (860, 470)): T.tuft(p, x, y, (96, 140, 50), 1.1)
def first_aid(p):
    wash(p, '#f3dfb4', '#d9b071')
    put(p, IT.bandage, 330, 270, .46); put(p, IT.disinfectant, 610, 260, .44); put(p, IT.wild_herb, 800, 330, .30, 24)
    put(p, lambda q: IC.heart(q), 830, 130, .20)
def salvage(p):
    wash(p, '#e4d8c4', '#b9a78c')
    def wrench(q):
        IT.turn(q, 40); b = skia.Op(box(512, 560, 110, 620, 40), oval(512, 210, 150), skia.PathOp.kUnion_PathOp)
        q.shape(skia.Op(b, box(512, 120, 110, 200, 10), skia.PathOp.kDifference_PathOp), '#cfd8df', 18, 30); q.line([(490, 400), (490, 800)], 14, (255, 255, 255), 190)
    put(p, lambda q: IC.gear(q), 230, 250, .30); put(p, lambda q: IC.gear(q, '#aeb6bd'), 380, 370, .17)
    put(p, wrench, 540, 260, .46); put(p, IT.duct_tape, 790, 300, .32)
    for x, y in ((650, 410), (330, 130)): p.shape(oval(x, y, 24), '#cfd8df', 7, 6); p.line([(x-11, y), (x+11, y)], 6)
ALL = dict(cover_tracks=cover_tracks, first_aid=first_aid, salvage=salvage)
if __name__ == '__main__':
    for n in (sys.argv[1:] or ALL):
        p = Pic(sum(map(ord, n)), W, H); ALL[n](p); p.save(OUT+f'ui/maintenance/{n}.png', (768, 384), 1.0, .7)
