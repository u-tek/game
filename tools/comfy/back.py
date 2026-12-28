#!/usr/bin/env python3
"""The battle's back views: render every heroine from behind, pick, install. No rig work.

    python tools/comfy/back.py prompts [--heroes a,b]           # read the prompts, render nothing
    python tools/comfy/back.py render [--heroes a,b] [--count 2] [--dry-run]
        run_hero.py --pose back for each heroine without an installed back view (all 40: about 2 min a
        picture on the owner's PC, so 80 min at --count 1; ask the owner first). Existing seeds are
        skipped, so it can be stopped and run again. Sheets: art_src/<id>/back/candidates/. More run_hero.py
        flags go as --name=value (--steps=30).
    python tools/comfy/back.py install <id>:<seed> [<id>:<seed> ...]
    python tools/comfy/back.py install --first                  # the first picture without a check flag, each
        cuts her out, stands her on a 768x1536 canvas in assets/art/heroes/<id>/back/<id>.png and re-reads
        the landmarks (tools/art_back_rig.py). That is the whole rig: import, and she is in the battle.
    python tools/comfy/back.py status

Afterwards: tools/gd --headless --path . --import; python tools/art_lossy.py; import again.
"""
import argparse
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

from PIL import Image  # noqa: E402

import install as I  # noqa: E402
import pipeline as P  # noqa: E402
import post  # noqa: E402
import prompts  # noqa: E402
import roster  # noqa: E402
import run_hero  # noqa: E402

SIZE = (768, 1536)


def installed_path(hero):
    return os.path.join(I.heroes_root(), hero, "back", hero + ".png")


def candidates(hero, dry=False):
    return run_hero.candidate_paths(os.path.join(P.hero_dir(hero, dry), "back", "candidates"), hero)


def place(png):
    """The picture as the game wants it: cut out, soles low on the canvas, at the battle's size."""
    im = Image.open(png)
    if im.mode != "RGBA" or im.getchannel("A").getextrema()[0] == 255:
        im, _ = post.remove_background(im.convert("RGB"))
    out, tr = post.place_on_canvas(im)
    return out.resize(SIZE, Image.LANCZOS), tr


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("cmd", choices=["prompts", "render", "install", "status"])
    ap.add_argument("picks", nargs="*", help="install: <id>:<seed>")
    ap.add_argument("--heroes", default="")
    ap.add_argument("--count", type=int, default=1)
    ap.add_argument("--first", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    a, rest = ap.parse_known_args(argv)
    bible = prompts.load_bible()
    ids = [h for h in a.heroes.split(",") if h] or roster.roster(bible)
    bad = [h for h in ids if h not in bible["heroes"]]
    if bad:
        print("unknown: %s" % ", ".join(bad))
        return 2
    if a.cmd == "prompts":
        for h in ids:
            print("== %s\n%s\n" % (h, prompts.full_body(bible, h, "moss", pose="back")["positive"]))
        return 0
    if a.cmd == "status":
        for h in ids:
            print("%-10s candidates %d  installed %s" % (h, len(candidates(h, a.dry_run)), "yes" if os.path.exists(installed_path(h)) else "no"))
        return 0
    if a.cmd == "render":
        failed = []
        for h in ids:
            if os.path.exists(installed_path(h)) and not a.heroes:
                continue
            args = [h, "--pose", "back", "--count", str(a.count), "--size", "896x1152"] + (["--dry-run"] if a.dry_run else []) + rest
            if run_hero.main(args):
                failed.append(h)
        print("failed: %s" % ", ".join(failed) if failed else "all rendered: look at the sheets, then install")
        return 1 if failed else 0
    picks = []
    if a.first:
        for h in ids:
            for seed, png in candidates(h, a.dry_run):
                if not (((P.read_json(png[:-4] + ".json", {}) or {}).get("check") or {}).get("flags")):
                    picks.append((h, png))
                    break
            else:
                print("%s: no picture without a flag" % h)
    for spec in a.picks:
        h, _, seed = spec.partition(":")
        png = dict(candidates(h, a.dry_run)).get(int(seed or -1)) if h in bible["heroes"] else None
        if png is None:
            print("no picture for %s" % spec)
            return 2
        picks.append((h, png))
    for h, png in picks:
        out, tr = place(png)
        dst = os.path.join(P.hero_dir(h, True), "back", h + ".png") if a.dry_run else installed_path(h)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        out.save(dst)
        print("%s <- %s%s" % (os.path.relpath(dst, ROOT), os.path.basename(png), "  (%s)" % "; ".join(tr["notes"]) if tr["notes"] else ""))
    if picks and not a.dry_run:
        return subprocess.call([sys.executable, os.path.join(ROOT, "tools", "art_back_rig.py")])
    return 0


if __name__ == "__main__":
    sys.exit(main())
