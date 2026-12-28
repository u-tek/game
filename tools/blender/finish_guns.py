"""Crops tools/blender/guns.py's renders and packs them for the battle.

    python tools/blender/finish_guns.py <render_dir>

Writes assets/art/ui/guns/<name>.png (lit), <name>_cold.png (the same crop) and cover_<make>.png, and
guns.json: per gun its size, its pivot (the point that floats at her shoulder) and its muzzle, in
pixels of the image.
"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "art", "ui", "guns")
GUN_H = 460          # the tallest gun; every gun keeps the same scale (shown about 150-250 px tall)
COVER_W = 760


def main(src):
    os.makedirs(OUT, exist_ok=True)
    guns = sorted(f[:-4] for f in os.listdir(src) if f.endswith(".png") and "_cold" not in f and not f.startswith("cover_"))
    boxes, ims = {}, {}
    for n in guns:
        ims[n] = [Image.open(os.path.join(src, n + s + ".png")).convert("RGBA") for s in ("", "_cold")]
        boxes[n] = ims[n][0].getchannel("A").point(lambda a: 255 if a > 6 else 0).getbbox()
    k = GUN_H / max(b[3] - b[1] for b in boxes.values())
    meta = {}
    for n in guns:
        l, t, r, b = boxes[n]
        w, h = ims[n][0].size
        half = max(w / 2 - l, r - w / 2)                    # keep the barrel on the image's centre line
        box = (int(w / 2 - half) - 2, t - 2, int(w / 2 + half) + 3, b + 2)
        size = (round((box[2] - box[0]) * k), round((box[3] - box[1]) * k))
        for im, s in zip(ims[n], ("", "_cold")):
            im.crop(box).resize(size, Image.LANCZOS).save(os.path.join(OUT, n + s + ".png"), optimize=True)
        meta[n] = {"size": list(size), "pivot": [size[0] // 2, round(size[1] * 0.80)], "muzzle": [size[0] // 2, round(size[1] * 0.07)]}
    for f in sorted(os.listdir(src)):
        if f.startswith("cover_"):
            im = Image.open(os.path.join(src, f)).convert("RGBA")
            im = im.crop(im.getchannel("A").point(lambda a: 255 if a > 6 else 0).getbbox())
            im = im.resize((COVER_W, round(im.height * COVER_W / im.width)), Image.LANCZOS)
            im.save(os.path.join(OUT, f), optimize=True)
            meta[f[:-4]] = {"size": list(im.size)}
    with open(os.path.join(OUT, "guns.json"), "w", newline="\n") as fh:
        json.dump(meta, fh, indent="\t", sort_keys=True)
        fh.write("\n")
    print("%d guns, scale %.3f -> %s" % (len(guns), k, os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main(sys.argv[1])
