"""Her picture: an eclipse for a halo, smoke lit from below, dust; and she is lit by it."""
import numpy as np
from PIL import Image, ImageFilter
W, H = 1072, 1600; rng = np.random.default_rng(4)
def fbm(w, h, base, oct=6, seed=0, sx=1.0, sy=1.0):
    r = np.random.default_rng(seed); out = np.zeros((h, w), np.float32); a, t = 1.0, 0
    for o in range(oct):
        n = base * 2 ** o; g = r.random((max(2, int(n * h / w * sy) + 2), max(2, int(n * sx) + 2))).astype(np.float32)
        out += a * np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC)); t += a; a *= .52
    return out / t
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
y, x = np.mgrid[0:H, 0:W].astype(np.float32)
cx, cy, R = 505, 470, 330
dx, dy = x - cx, y - cy; r = np.hypot(dx, dy); th = np.arctan2(dy, dx)
# streamers: noise in polar space, long and thin
P = fbm(2048, 256, 26, 5, 3, 1, 1.2); P = (P - P.min()) / (P.max() - P.min())
P[:, :200] = P[:, :200] * np.linspace(0, 1, 200) + P[:, -200:] * np.linspace(1, 0, 200) if False else P[:, :200]
u = ((th / (2 * np.pi) + .5) * 2047).astype(int) % 2048; seam = np.minimum(u, 2047 - u) / 120.0
v = np.clip((r - R) / 620 * 255, 0, 255).astype(int); st = P[v, u]; st = np.where(seam < 1, st * seam + P[v, (u + 1024) % 2048] * (1 - seam), st)
d = np.maximum(r - R, 0) / R
cor = np.exp(-d * 26) * 1.5 + np.exp(-d * 5.5) * (0.30 + 0.9 * st ** 2) + np.exp(-d * 1.7) * 0.42 * st ** 2.4 * 2.2
cor *= ss(R - 2.5, R + 2.0, r)
bead = np.exp(-((dx - R * .70) ** 2 + (dy + R * .714) ** 2) / 700) * 2.6 + np.exp(-((dx - R * .70) ** 2 + (dy + R * .714) ** 2) / 16000) * .75
hot = np.stack([cor * 1.02, cor ** 1.45 * .60, cor ** 1.18 * .86], -1)          # white at the limb, rose, then violet
bead *= np.where(r < R, .55, 1)
hot += bead[..., None] * np.array([1, .86, .93])
smoke = fbm(W, H, 3, 7, 11, 1, 1.5); smoke2 = fbm(W, H, 5, 6, 12, 1, .6)
low = ss(640, 1560, y + (smoke - .5) * 760); den = np.clip((smoke * .6 + smoke2 * .4 - .34) * 2.6, 0, 1) * low
img = np.zeros((H, W, 3), np.float32) + np.array([.018, .014, .026])
img += hot
lit = den * (1.0 - ss(700, 1600, y) * .35)
img = img * (1 - den[..., None] * .55) + lit[..., None] ** 1.5 * np.array([.62, .055, .10]) * 1.05
em = np.zeros((H, W), np.float32)                                                 # dust in the light
for k in range(900):
    a, b = rng.normal(cx, 330), rng.uniform(80, H); s = rng.choice([1, 1, 1, 2, 2, 3]); X, Y = int(a), int(b)
    if 4 < X < W - 4 and 4 < Y < H - 4: em[Y:Y + s, X:X + s] += rng.uniform(.15, .9)
em *= np.where(r < R, 0, 1)
img += em[..., None] * np.array([1, .66, .74]) * .8
# her: scale, light, rim
h = Image.open('../../../assets/art/heroes/noctaire/noctaire.png'); k = 1.42; h = h.resize((int(1024 * k), int(2048 * k)), Image.LANCZOS)
ox, oy = cx - int(505 * k) + 20, 300 - int(419 * k)
def place(im): c = Image.new(im.mode, (W + 400, H + 300)); c.paste(im, (ox + 200, oy + 300)); return c          # a margin: she may leave the frame
her = np.asarray(place(h)).astype(np.float32) / 255; A = her[..., 3]; C = her[..., :3]
y2, x2 = np.mgrid[0:H + 300, 0:W + 400].astype(np.float32); X, Y = x2 - 200, y2 - 300
sh = (1 - .62 * ss(760, 1560, Y)) * (1 - .30 * ss(300, 620, np.abs(X - 520))); C = C ** 1.10 * sh[..., None]
C = C * (1 - .30 * ss(900, 1600, Y)[..., None] * np.array([0, 1, .8]))
def rim(rad): return np.clip(A - np.asarray(Image.fromarray((A * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(rad))).astype(np.float32) / 255, 0, 1) * A
gy, gx = np.gradient(np.asarray(Image.fromarray((A * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5))).astype(np.float32) / 255)
n = np.hypot(gx, gy) + 1e-5; dl = np.hypot(X - cx, Y - cy) + 1; face = np.clip((gx * (X - cx) + gy * (Y - cy)) / (n * dl), 0, 1)
up = np.clip(gy / n, 0, 1); rr = rim(7)
C += (rr * (up * .75 + (1 - face) * .15) * (1 - ss(500, 1200, Y)))[..., None] * np.array([1, .72, .86]) * 1.5
C += (rr * np.clip(-gy / n, 0, 1) * ss(700, 1300, Y))[..., None] * np.array([1, .10, .16]) * 1.0
base = np.zeros((H + 300, W + 400, 3), np.float32); base[300:, 200:200 + W] = img
fog = ss(1180, 1640, Y + (np.pad(smoke, ((300, 0), (200, 200)), mode='edge') - .5) * 500)[..., None]
C = C * (1 - fog * .85) + np.array([.17, .012, .028]) * fog * .85
def save(a, f): Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f)
comp = base * (1 - A[..., None]) + C * A[..., None]
save(comp[300:, 200:200 + W], 'win.png'); save(np.dstack([C, A]), 'her.png'); print(ox, oy)
