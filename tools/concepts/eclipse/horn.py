"""Halo & Horn's own capitals. Two shapes only: the halo (a ring that swells at its sides) and the horn (a
stroke that swells and dies to a point). 1000 units, caps 700, stem 96, hair 17."""
import math, sys
from shapely.geometry import Polygon, Point
from shapely.ops import unary_union
from shapely import affinity
CAP, ST, HR = 700, 96, 17
def bez(p, n=70):
    out = []
    for s in range(0, len(p) - 1, 3):
        a, b, c, d = p[s:s + 4]
        for i in range(n + 1):
            t = i / n; u = 1 - t
            out.append(tuple(u**3 * a[k] + 3 * u*u*t * b[k] + 3 * u*t*t * c[k] + t**3 * d[k] for k in (0, 1)))
    return out
def widths(ws, pts):
    """The width along the stroke by length, on a smooth curve through ws (no bumps at the knots)."""
    d = [0]
    for a, b in zip(pts, pts[1:]): d.append(d[-1] + math.dist(a, b))
    n = len(ws); out = []; W = [2 * ws[0] - ws[1] if ws[0] else 0] + list(ws) + [2 * ws[-1] - ws[-2] if ws[-1] else 0]
    for q in d:
        t = q / d[-1] * (n - 1); k = min(int(t), n - 2); f = t - k; p0, p1, p2, p3 = W[k:k + 4]
        out.append(max(0, .5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3)))
    return out
def horn(p, ws, n=70):
    """A stroke along a bezier path whose width runs through ws; it ends in a point where a width is 0."""
    pts = bez(p, n); L = len(pts); w = widths(ws, pts); l, r = [], []
    for i, (x, y) in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, L - 1)]
        if a == b: a = pts[max(i - 2, 0)]; b = pts[min(i + 2, L - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]; m = math.hypot(dx, dy) or 1; nx, ny = -dy / m * w[i] / 2, dx / m * w[i] / 2
        l.append((x + nx, y + ny)); r.append((x - nx, y - ny))
    return Polygon(l + r[::-1]).buffer(0)
def line(a, b, w): return horn([a, tuple(a[k] + (b[k] - a[k]) / 3 for k in (0, 1)), tuple(a[k] + (b[k] - a[k]) * 2 / 3 for k in (0, 1)), b], [w, w], 4)
def stem(x, y0=0, y1=CAP, w=ST, top=True, bot=True):
    """A stem with a waist: it flares into a hair serif at each end that is cut flat."""
    fl, h = 34, 74; L, R = [], []
    for i in range(41):
        t = i / 40; y = y0 + (y1 - y0) * t; d0, d1 = y - y0, y1 - y
        e = 0
        if bot and d0 < h: e = fl * (1 - math.sqrt(max(0, 1 - (1 - d0 / h) ** 2)))
        if top and d1 < h: e = fl * (1 - math.sqrt(max(0, 1 - (1 - d1 / h) ** 2)))
        L.append((x - w / 2 - e, y)); R.append((x + w / 2 + e, y))
    return Polygon(L + R[::-1]).buffer(0)
def halo(cx, cy, rx, ry, side=ST, top=HR):
    o = affinity.scale(Point(0, 0).buffer(1, 90), rx, ry); i = affinity.scale(Point(0, 0).buffer(1, 90), rx - side, ry - top)
    return affinity.translate(o.difference(i), cx, cy)
def U(*a): return unary_union(a)
H = HR
def box(x0, y0, x1, y1): return Polygon([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])
def cut(g, y0=0, y1=CAP): return g.intersection(box(-400, y0, 1600, y1))
def sup(cx, cy, rx, ry, e=2.25): return Polygon([(cx + rx * math.copysign(abs(math.cos(a)) ** (2 / e), math.cos(a)), cy + ry * math.copysign(abs(math.sin(a)) ** (2 / e), math.sin(a))) for a in (2 * math.pi * k / 360 for k in range(360))])
def bowl(x, y1, y0, r, w=ST, flat=.30):
    """Half a halo hung on a stem: hair at the stem, full at its side."""
    c, m, ry = x + r * flat, (y0 + y1) / 2, (y1 - y0) / 2; rx = r - r * flat
    ring = sup(c, m, rx, ry).difference(sup(c, m, rx - w, ry - H, 2.12)).intersection(box(c, y0 - 5, x + r + 50, y1 + 5))
    return U(ring, box(x, y1 - H, c + 1, y1), box(x, y0, c + 1, y0 + H))
def droop(x, d, s=1):
    """The end of an arm: the hair bends down into a small horn."""
    return horn([(x - 110 * s, CAP - H / 2), (x - 40 * s, CAP - H / 2), (x - 12 * s, CAP - 20), (x, CAP - d)], [H, 30, 34, 0], 40).intersection(box(-400, 0, 1600, CAP))
def dagger(x, y1=CAP, w=ST):
    """A stem whose foot is a horn."""
    return U(stem(x, 170, y1, w, True, False), horn([(x, 175), (x, 60), (x - 8, -30), (x - 62, -120)], [w, w * .72, 0]))
def curl(x0, y0, x1, y1, w=62):  # a foot that sweeps out and up into a point
    return horn([(x0, y0), (x0 + (x1 - x0) * .55, y0 - 26), (x1 - 6, y0 + 10), (x1, y1)], [H + 8, w, 0])
G = {}
bar = lambda x0, x1, y, w, d: horn([(x0, y), (x0 + (x1 - x0) * .26, y - d), (x0 + (x1 - x0) * .74, y - d), (x1, y)], [0, w, 0])
G['A'] = (U(horn([(292, 700), (246, 470), (170, 190), (6, -4)], [H, H + 4, 40, 0]), cut(horn([(262, 780), (340, 540), (430, 250), (540, -80)], [ST - 8, ST, ST + 4])).difference(Polygon([(0, 900), (0, 480), (252, 590), (283, 700), (283, 900)])), bar(146, 474, 256, 56, 114)), 540)
G['B'] = (U(stem(100), bowl(110, 700, 368, 318, 80), bowl(110, 368 + H, 0, 380, ST)), 510)
G['C'] = (U(horn([(566, 556), (520, 668), (440, 712), (346, 708), (150, 700), (44, 540), (44, 350), (44, 160), (150, 0), (346, -8), (450, -8), (540, 46), (590, 176)], [0, 52, 22, 56, ST, 62, 24, 40, 0])), 610)
G['D'] = (U(stem(100), bowl(110, 700, 0, 500, ST + 4, .22)), 640)
arm = U(box(100, CAP - H, 340, CAP), droop(430, 142))
mid = horn([(110, 366), (210, 366), (300, 372), (384, 428)], [H, H + 2, 34, 0])
G['E'] = (U(stem(100), arm, mid, curl(100, 14, 486, 214)), 510)
G['F'] = (U(dagger(100), arm, mid), 460)
G['G'] = (U(horn([(566, 556), (520, 668), (440, 712), (346, 708), (150, 700), (44, 540), (44, 350), (44, 160), (150, 0), (346, -8), (430, -8), (500, 24), (532, 90)], [0, 52, 22, 56, ST, 62, 24, 20, 26]), stem(532, 40, 330, ST, True, False), horn([(580, 60), (578, 20), (560, -30), (520, -70)], [0, 0, 0]) if False else box(484, 40, 485, 41)), 620)
G['H'] = (U(stem(100), stem(500), bar(120, 480, 436, 74, 170)), 600)
G['I'] = (stem(100), 200)
G['J'] = (U(stem(230, 140, 700, bot=False), horn([(230, 145), (230, -30), (120, -90), (-10, 30)], [ST, 78, 0])), 330)
G['K'] = (U(stem(100), horn([(486, 712), (410, 560), (270, 440), (120, 356)], [0, 38, H]), horn([(172, 384), (320, 330), (372, 90), (590, -14)], [H, ST + 6, ST - 20, 0])), 570)
G['L'] = (U(stem(100), curl(100, 14, 480, 236, 70)), 490)
G['M'] = (U(horn([(92, 690), (90, 420), (84, 160), (4, -4)], [H, H + 3, 40, 0]), cut(horn([(52, 780), (140, 560), (250, 280), (372, 0)], [ST - 10, ST, ST - 6]), 10).difference(Polygon([(0, 900), (0, 480), (82, 590), (84, 700), (84, 900)])).difference(Polygon([(338, -20), (394, 120), (600, 120), (600, -20)])), line((346, 24), (612, 690), H), stem(640)), 740)
G['N'] = (U(horn([(92, 690), (90, 420), (84, 160), (4, -4)], [H, H + 3, 40, 0]), cut(horn([(46, 780), (170, 540), (370, 220), (520, -60)], [ST - 6, ST + 2, ST - 6]), -14).difference(Polygon([(0, 900), (0, 480), (82, 590), (84, 700), (84, 900)])).difference(box(508, -100, 900, 60)), horn([(500, -12), (500, 260), (504, 520), (592, 706)], [H, H + 3, 40, 0])), 600)
G['O'] = (halo(340, 350, 310, 360), 680)
G['P'] = (U(dagger(100), bowl(110, 700, 300, 372, ST)), 490)
G['Q'] = (U(halo(340, 350, 310, 360), horn([(310, 90), (430, 70), (500, -120), (716, -66)], [0, 70, 0])), 690)
G['R'] = (U(stem(100), bowl(110, 700, 336, 366, 86), horn([(226, 345), (380, 330), (330, -10), (500, -14), (560, -16), (596, 40), (612, 134)], [H, ST - 4, ST, 62, 0])), 600)
G['S'] = (U(horn([(424, 556), (392, 680), (320, 712), (240, 709), (120, 706), (54, 624), (62, 530), (76, 386), (424, 352), (436, 190), (442, 70), (356, -8), (236, -8), (130, -8), (50, 50), (20, 196)], [0, 52, 20, 40, 92, 98, 92, 40, 22, 50, 0])), 480)
G['T'] = (U(stem(270), box(140, CAP - H, 400, CAP), droop(510, 156), droop(30, 156, -1)), 540)
G['U'] = (U(stem(100, 200, 700, bot=False), horn([(100, 205), (100, 40), (200, -9), (300, -9), (430, -9), (504, 90), (504, 260), (504, 440), (508, 580), (592, 706)], [ST, 74, 30, H, H, 34, 0])), 590)
G['V'] = (U(cut(horn([(6, 780), (110, 500), (200, 240), (300, -40)], [ST, ST + 4, ST - 10]), -14).difference(box(292, -60, 500, 60)), horn([(284, -12), (350, 200), (430, 520), (570, 706)], [H, H + 4, 42, 0])), 560)
G['W'] = (U(cut(horn([(6, 780), (90, 500), (170, 240), (258, -40)], [ST, ST + 4, ST - 10]), -14).difference(Polygon([(250, -60), (250, 18), (276, 120), (420, 120), (420, -60)])), line((240, 14), (400, 640), H), cut(horn([(350, 780), (440, 500), (520, 240), (608, -40)], [ST, ST + 4, ST - 10]), -14).difference(box(600, -60, 800, 60)), horn([(592, -12), (660, 200), (740, 520), (880, 706)], [H, H + 4, 42, 0])), 870)
G['X'] = (U(horn([(10, 716), (220, 580), (330, 130), (556, -14)], [0, ST + 14, 0]), horn([(530, 712), (380, 560), (190, 150), (10, -12)], [0, H + 14, 0])), 560)
G['Y'] = (U(stem(290, 0, 330, top=False), cut(horn([(-20, 780), (90, 640), (290, 540), (290, 320)], [ST, ST, ST])), horn([(330, 318), (336, 480), (440, 600), (570, 712)], [H, H + 14, 0])), 560)
G['Z'] = (U(box(130, CAP - H, 460, CAP), droop(56, 146, -1), cut(horn([(570, 830), (400, 560), (190, 250), (-20, -80)], [ST + 6, ST + 6, ST + 6])).intersection(box(20, 0, 500, 700)), curl(40, 10, 530, 220, 66)), 540)
G['&'] = (U(halo(222, 178, 200, 186, 80), halo(242, 536, 140, 172, 56), horn([(196, 380), (330, 280), (400, -60), (620, 40)], [H, 88, 0])), 610)
def clean(g):
    """Close the specks where strokes meet and drop the nicks that stick out; the long points stay."""
    g = g.buffer(4, 24).buffer(-4, 24); o = g.buffer(-3.2, 24).buffer(3.25, 24); d = g.difference(o)
    return U(o, *[p for p in getattr(d, 'geoms', [d]) if p.area > 45]).buffer(.3).buffer(-.3)
G = {k: (clean(g), a) for k, (g, a) in G.items()}
KERN = {('A','T'):-70,('T','A'):-90,('A','V'):-80,('V','A'):-90,('L','T'):-60,('R','A'):-10,('T','O'):-20,('O','A'):-30,('P','A'):-80,('F','A'):-70,('L','A'):10,('C','T'):-20,('A','I'):6,('L','O'):-30,('R','O'):-10,('K','A'):-10,('A','N'):0,('N','A'):-10,('E','R'):0}
def svg(word, track=26):
    """(path data, width) of a word, y down, caps 0..700."""
    x, d = 0, []
    for i, ch in enumerate(word):
        if ch == ' ': x += 220; continue
        g, adv = G[ch]; x += KERN.get((word[i - 1], ch), 0) if i else 0
        for p in (g.geoms if hasattr(g, 'geoms') else [g]):
            for ring in (p.exterior, *p.interiors):
                c = list(ring.simplify(.04).coords); d.append('M' + 'L'.join('%.2f %.2f' % (x + a, 700 - b) for a, b in c) + 'Z')
        x += adv + track
    return ''.join(d), x - track
if __name__ == '__main__':
    rows = sys.argv[2:]; y = 40; b = ''
    for r in rows:
        d, w = svg(r); k = min(.2, 1480 / w); b += '<path transform="translate(40 %d) scale(%.4f)" d="%s" fill-rule="evenodd"/>' % (y, k, d); y += 220 * k / .2 * .98
    open(sys.argv[1], 'w').write('<body style="margin:0;background:#8f9b98"><svg width=1560 height=%d fill=#050606>%s</svg>' % (y, b))
