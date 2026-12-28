#!/usr/bin/env python3
"""Fast battle rigs: every heroine's back-view figure from one shared rig and ten numbers.

    python3 tools/art_back_rig.py            # all heroines and skins -> data/back_rigs.json (about 10 s)
    python3 tools/art_back_rig.py --check    # is the file up to date? (a unit test asks the same)
    python3 tools/art_back_rig.py --test     # landmark error against the hand-placed base rigs
    python3 tools/art_back_rig.py --sheet out.png     # the landmarks drawn over the silhouettes

In battle the squad is seen from behind and the guns float at their shoulders, so a figure only has to
breathe, lean, duck behind cover, take a kick and let her hair, wings and cloth trail. One shader does all
of that to any upright picture (src/art/back_figure.gdshader), from landmarks this script reads off the
outline: no hand-placed boxes, no cut-out parts, no hidden areas to repaint, no per-heroine build. A new
look needs only its picture and this script.

Which picture: `<hero dir>/back/<name>.png` (the painted back view; tools/comfy/back.py makes them) when it
exists; otherwise the front painting, mirrored (a figure's outline from behind is the mirror image of her
outline from the front) and backlit, with the back of her hair drawn over her face and chest by the shader
in the hair colour read here, so every look works before it is painted.

Per look: image, painted (true for a real back view), and in image fractions top (crown of the head), chin,
shoulder, waist, hip, knee, sole, the spine's x at the head, hip and sole, half (half her body's width) and hair (the colour of her hair, 0..1).
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HEROES = os.path.join(ROOT, "assets", "art", "heroes")
OUT = os.path.join(ROOT, "data", "back_rigs.json")
# Reading size: outlines need no more, and 200 looks take seconds.
W, H = 256, 512


def looks():
    """(key, image, painted) of every look: "<hero>" and "<hero>/<skin art>" (never the 18+ or layered ones)."""
    for hero in sorted(os.listdir(HEROES)):
        d = os.path.join(HEROES, hero)
        dirs = [(hero, hero, d)]
        sk = os.path.join(d, "skins")
        if os.path.isdir(sk):
            dirs += [("%s/%s" % (hero, a), a, os.path.join(sk, a)) for a in sorted(os.listdir(sk)) if a != "live"]
        for key, name, p in dirs:
            back = os.path.join(p, "back", name + ".png")
            front = os.path.join(p, name + ".png")
            if hero.startswith("_") or not os.path.exists(os.path.join(p, name + ".warp.json")):
                continue
            if os.path.exists(back):
                yield key, back, True
            elif os.path.exists(front):
                yield key, front, False


def runs(row):
    e = np.flatnonzero(np.diff(np.concatenate([[0], row.astype(np.int8), [0]])))
    return list(zip(e[::2], e[1::2]))


def core(mask):
    """The body without thin parts (hair strands, straps, halo, staff): an opening by a 13 px square."""
    def box(m, r, need):
        s = np.pad(np.cumsum(np.cumsum(np.pad(m.astype(np.int32), r), 0), 1), ((1, 0), (1, 0)))
        k = 2 * r + 1
        t = s[k:, k:] - s[:-k, k:] - s[k:, :-k] + s[:-k, :-k]
        return t >= (k * k if need else 1)
    r = 6
    return box(box(mask, r, True), r, False)


def landmarks(path):
    im = Image.open(path).convert("RGBA").resize((W, H), Image.BILINEAR)
    mask = np.asarray(im)[:, :, 3] > 90
    rows = np.flatnonzero(mask.any(1))
    sole = rows[-1]
    body = core(mask)
    # Her feet: the runs just above the soles; the spine's foot is the middle of what stands there.
    cols = np.flatnonzero(mask[max(0, sole - 14):sole + 1].any(0))
    foot_x = float(np.clip((cols[0] + cols[-1]) / 2.0, W * 0.4, W * 0.6))
    # The spine is followed up from the feet: at each row the middle of the body run nearest to it,
    # smoothed, so a wing or a weapon beside her does not pull it.
    ys = np.arange(sole, rows[0] - 1, -1)
    xs, ws = np.zeros(H), np.zeros(H)
    x = foot_x
    for y in ys:
        rr = [r for r in runs(body[y]) if r[1] - r[0] >= 6]
        if rr:
            a, b = min(rr, key=lambda r: 0 if r[0] <= x < r[1] else min(abs(r[0] - x), abs(r[1] - x)))
            if b - a < W * 0.42:
                x += (np.clip((a + b) / 2.0, x - 6, x + 6) - x) * 0.18
            ws[y] = b - a
        xs[y] = x
    # The crown: the highest row where the body run at the spine is still head-sized (not a halo's).
    top = rows[0]
    for y in range(rows[0], sole):
        rr = [r for r in runs(body[y]) if r[0] - 5 <= xs[y] <= r[1] + 5]
        if rr:
            top = y
            break
    L = float(sole - top)
    at = lambda f: int(round(top + L * f))
    pick = lambda f: float(xs[min(at(f), H - 1)])
    half = float(np.median([ws[y] for y in range(at(0.30), at(0.42)) if ws[y] > 0] or [L * 0.2])) / 2.0
    half = float(np.clip(half, L * 0.085, L * 0.13))
    f = lambda v, n: round(float(v) / n, 4)
    return {"top": f(top, H), "chin": f(at(0.150), H), "shoulder": f(at(0.200), H), "waist": f(at(0.375), H),
            "hip": f(at(0.470), H), "knee": f(at(0.715), H), "sole": f(sole, H),
            "x_head": f(pick(0.09), W), "x_hip": f(pick(0.47), W), "x_sole": f(foot_x, W), "half": f(half, W)}


def from_rig(path, r):
    """A front painting already has a rig with her chin and hips placed from her face: take those."""
    src = path[:-4] + ".warp_src.json"
    if not os.path.exists(src):
        return r
    s = json.load(open(src, encoding="utf-8"))
    iw, ih = Image.open(path).size
    piv = {b["name"]: b["pivot"] for b in s["bones"] if "pivot" in b}
    if "head" not in piv or "hips" not in piv:
        return r
    (hx, chin), (px, hip) = piv["head"], piv["hips"]
    sole = r["sole"] * ih
    body = sole - chin
    # Proportions of art_quick_rig.py's body, which these pivots came from.
    y = {"top": chin - 0.175 * body, "chin": chin, "shoulder": chin + 0.07 * body, "waist": chin + 0.24 * body, "hip": hip,
         "knee": hip + 0.46 * (sole - hip)}
    r.update({k: round(v / ih, 4) for k, v in y.items()})
    r.update({"x_head": round(hx / iw, 4), "x_hip": round(px / iw, 4), "half": round(0.115 * (sole - y["top"]) / iw, 4)})
    return r


def hair(path, r):
    """The colour of her hair: beside her face (where hair frames it), without skin tones."""
    im = np.asarray(Image.open(path).convert("RGBA").resize((W, H), Image.BILINEAR)).astype(np.float32)
    head = r["chin"] - r["top"]
    cx, hw = r["x_head"] * W, head * H * 0.5
    y0, y1 = int((r["top"] + 0.22 * head) * H), int((r["chin"] + 0.1 * head) * H)
    ys, xs = np.mgrid[max(y0, 0):max(y1, y0 + 2), 0:W]
    dx = np.abs(xs - cx)
    px = im[ys, xs]
    ok = (px[..., 3] > 200) & (dx > hw * 0.42) & (dx < hw * 1.0)
    c = px[ok][:, :3]
    if len(c) < 12:
        return [0.3, 0.27, 0.32]
    # Skin: warm, light and only half saturated. Hair can be as warm, so skin only goes if enough is left.
    mx, mn = c.max(1), c.min(1)
    sat = (mx - mn) / np.maximum(mx, 1)
    skin = (c[:, 0] > c[:, 1]) & (c[:, 1] > c[:, 2]) & (mx > 185) & (sat > 0.1) & (sat < 0.48)
    if (~skin).sum() > len(c) * 0.25:
        c = c[~skin]
    # The middle of the brighter half: strands in light, not the shadows between them.
    l = c.mean(1)
    c = c[l >= np.median(l)]
    return [round(float(v) / 255.0, 3) for v in np.median(c, 0)]


def one(job):
    key, path, painted = job
    r = landmarks(path)
    if not painted:
        r = from_rig(path, r)
        r["hair"] = hair(path, r)
    r["image"] = os.path.relpath(path, ROOT).replace(os.sep, "/")
    r["painted"] = painted
    return key, r


def build():
    with ProcessPoolExecutor() as ex:
        return dict(ex.map(one, list(looks()), chunksize=8))


def text(rigs):
    lines = ['\t%s: %s' % (json.dumps(k), json.dumps(rigs[k], sort_keys=True)) for k in sorted(rigs)]
    return "{\n" + ",\n".join(lines) + "\n}\n"


def test():
    """The outline reader against the base rigs' face boxes and body pivots (placed by hand from the face), in % of her height."""
    err = {"chin": [], "hip": [], "x_head": []}
    for key, path, painted in looks():
        if "/" in key or painted:
            continue
        r = landmarks(path)
        src = json.load(open(os.path.join(HEROES, key, key + ".warp_src.json")))
        piv = {b["name"]: b["pivot"] for b in src["bones"]}
        if "head" not in piv or "hips" not in piv:
            continue
        L = (r["sole"] - r["top"]) * 2048
        for k, got, want in (("chin", r["chin"] * 2048, piv["head"][1]), ("hip", r["hip"] * 2048, piv["hips"][1]),
                             ("x_head", r["x_head"] * 1024, piv["head"][0])):
            err[k].append((abs(got - want) / L * 100, key))
    for k, v in err.items():
        v.sort()
        print("%-7s median %.1f%%  worst %s" % (k, v[len(v) // 2][0], ", ".join("%s %.1f%%" % (n, e) for e, n in v[-4:][::-1])))


def sheet(rigs, out):
    keys = [k for k in sorted(rigs) if "/" not in k]
    cols, w, h = 14, 128, 256
    sh = Image.new("RGB", (cols * w, -(-len(keys) // cols) * h), (58, 40, 70))
    dr = ImageDraw.Draw(sh)
    for i, k in enumerate(keys):
        r = rigs[k]
        im = Image.open(os.path.join(ROOT, r["image"])).convert("RGBA").resize((w, h))
        ox, oy = i % cols * w, i // cols * h
        sh.paste((20, 20, 26), (ox, oy), im.getchannel("A"))
        for n, c in (("top", "#fff"), ("chin", "#6cf"), ("shoulder", "#6f6"), ("waist", "#fc4"), ("hip", "#f66"), ("knee", "#c6f"), ("sole", "#fff")):
            t = (r[n] - r["top"]) / max(r["sole"] - r["top"], 1e-6)
            x = r["x_head"] + (r["x_hip"] - r["x_head"]) * min(t / 0.47, 1) if t < 0.47 else r["x_hip"] + (r["x_sole"] - r["x_hip"]) * (t - 0.47) / 0.53
            dr.line([(ox + (x - r["half"]) * w, oy + r[n] * h), (ox + (x + r["half"]) * w, oy + r[n] * h)], fill=c)
        dr.text((ox + 3, oy + 3), k, fill="#fff")
    sh.save(out)


def main():
    rigs = {} if "--test" in sys.argv else build()
    if "--check" in sys.argv:
        ok = os.path.exists(OUT) and open(OUT, encoding="utf-8").read() == text(rigs)
        print("back rigs: %s" % ("up to date" if ok else "stale: run tools/art_back_rig.py"))
        return 0 if ok else 1
    if "--test" in sys.argv:
        test()
        return 0
    if "--sheet" in sys.argv:
        sheet(rigs, sys.argv[sys.argv.index("--sheet") + 1])
        return 0
    with open(OUT, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text(rigs))
    print("%d looks (%d painted from behind) -> data/back_rigs.json" % (len(rigs), sum(r["painted"] for r in rigs.values())))
    return 0


if __name__ == "__main__":
    sys.exit(main())
