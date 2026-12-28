"""Halo & Horn battle guns and cover, rendered in Cycles (the back-view battle, docs/dev/combat-v2.md).

    blender --background --factory-startup --python tools/blender/guns.py -- <out_dir> <which> [samples]
    python tools/blender/guns.py <out_dir> <which> [samples]      # with Blender as a module (pip install bpy)

which: guns | covers | one name (celestial_rifle ... fallen_needler, cover_celestial ...). Then
tools/blender/finish_guns.py crops and packs them into assets/art/ui/guns/.

The guns float at a heroine's shoulder, so nobody has to hold one: seen from behind and above, barrel
up the screen. Five weapon classes (battle.json "gunner": rifle, scatter, rail, mortar, needler) in
three makes: Halo guns (celestial: pearl, gold, a halo round the barrel), Horn guns (infernal: gunmetal,
two horns flanking the muzzle) and Fallen ones (violet chrome, half a broken halo and one horn). Each
is rendered lit and cold (<name>.png, <name>_cold.png: the glow off, while she reloads). About 5 s
each on 4 CPU cores; OptiX is used where there is one.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
OUT, WHICH = argv[0], argv[1]
SAMPLES = int(argv[2]) if len(argv) > 2 else 48
os.makedirs(OUT, exist_ok=True)

MAKES = ("celestial", "infernal", "fallen")
CLASSES = ("rifle", "scatter", "rail", "mortar", "needler")
# body, trim, dark, glow colour (linear), body roughness / metal
LOOK = {
    "celestial": ((0.50, 0.54, 0.62), (0.90, 0.50, 0.12), (0.07, 0.09, 0.13), (0.02, 0.55, 1.0), 0.18, 0.55),
    "infernal": ((0.050, 0.042, 0.052), (0.55, 0.03, 0.04), (0.015, 0.014, 0.018), (1.0, 0.09, 0.015), 0.24, 0.9),
    "fallen": ((0.17, 0.11, 0.30), (0.55, 0.52, 0.66), (0.03, 0.025, 0.05), (0.42, 0.06, 1.0), 0.16, 0.95),
}


def reset(w, h):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    try:
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        gpu = [d for d in prefs.devices if d.type == "OPTIX"]
        for d in prefs.devices:
            d.use = d.type == "OPTIX"
        sc.cycles.device = "GPU" if gpu else "CPU"
    except TypeError:
        sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.view_settings.view_transform = "Standard"
    # A dark studio with two softboxes in the world itself, so the chrome has something to show.
    world = bpy.data.worlds.new("Studio")
    sc.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = next((n for n in nt.nodes if n.type == "BACKGROUND"), None) or nt.nodes.new("ShaderNodeBackground")
    co, sep = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(co.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Y"], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], bg.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.0, (0.03, 0.035, 0.05, 1)
    e[1].position, e[1].color = 1.0, (0.95, 0.50, 0.55, 1)
    m = ramp.color_ramp.elements.new(0.55)
    m.color = (0.10, 0.09, 0.14, 1)
    bg.inputs[1].default_value = 0.7
    return sc


def material(name, color, rough, metal, glow=0.0, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Coat Roughness"].default_value = 0.05
    if glow > 0:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


def done(ob, mat, bevel=0.0, smooth=True):
    ob.data.materials.append(mat)
    if bevel > 0:
        mod = ob.modifiers.new("Bevel", "BEVEL")
        mod.width, mod.segments, mod.limit_method = bevel, 3, "ANGLE"
    if smooth:
        for p in ob.data.polygons:
            p.use_smooth = True
        if bevel > 0:
            ob.modifiers.new("Normals", "WEIGHTED_NORMAL")
    return ob


def box(mat, at, size, bevel=0.03, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot)
    ob = bpy.context.object
    ob.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return done(ob, mat, bevel)


def tube(mat, a, b, r, r2=None, bevel=0.012, verts=40):
    """A cylinder (or cone, with r2 at the far end) from a to b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=d.length,
                                    location=(a + b) / 2, rotation=d.to_track_quat("Z", "Y").to_euler())
    return done(bpy.context.object, mat, bevel)


def ring(mat, at, major, minor, rot=(math.pi / 2, 0, 0), arc=None):
    """A torus across the barrel; arc = (from, to) in degrees keeps only that part (a broken halo)."""
    if arc is None:
        bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=96, minor_segments=20,
                                         location=at, rotation=rot)
        return done(bpy.context.object, mat)
    pts = []
    n = 40
    for i in range(n + 1):
        t = math.radians(arc[0] + (arc[1] - arc[0]) * i / n)
        pts.append((at[0] + major * math.cos(t), at[1], at[2] + major * math.sin(t)))
    return curve(mat, pts, [minor] * (n + 1))


def curve(mat, pts, radii):
    cu = bpy.data.curves.new("Curve", "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.use_fill_caps = "3D", 1.0, 6, True
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for p, xyz, r in zip(sp.points, pts, radii):
        p.co, p.radius = (*xyz, 1), r
    sp.use_smooth = True
    ob = bpy.data.objects.new("Curve", cu)
    bpy.context.scene.collection.objects.link(ob)
    cu.materials.append(mat)
    return ob


def horn(mat, band, root, side, length=1.0, size=0.11):
    """A ribbed ram's horn from `root`, out to the side, forward and back in at the tip."""
    pts, radii = [], []
    n = 140
    for i in range(n + 1):
        t = i / n
        a = t * 2.75
        out = 0.52 * math.sin(a) * length
        fwd = 1.12 * t * length + 0.10 * math.sin(a * 1.3)
        pts.append((root[0] + side * out, root[1] + fwd, root[2] + 0.34 * math.sin(t * 2.2) * length))
        radii.append(size * (1 - t) ** 0.75 * (1.0 + 0.07 * abs(math.sin(t * 34.0))) + 0.004)
    curve(mat, pts, radii)
    ring(band, (root[0] + side * 0.02, root[1] + 0.03, root[2]), size * 1.02, 0.02)


def fin(mat, at, side, n=6, k=1.0):
    """A small steel wing: overlapping feather blades fanned back from a shoulder, the longest on top."""
    for i in range(n):
        a = math.radians(112 - i * 15)
        ln = (0.92 - i * 0.10) * k
        c = (at[0] + side * math.sin(a) * ln * 0.5, at[1] - math.cos(a) * ln * 0.5, at[2] + 0.10 - 0.025 * i)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=c, rotation=(0, side * 0.25, side * a))
        ob = bpy.context.object
        ob.scale = (0.088 * k, ln * 0.5, 0.022)
        done(ob, mat)


def detail(body, dark, trim, y0, y1, w, top):
    """Machined detail on a body's top: vent slots, two panel lines, a bolt at each corner."""
    n = 5
    for i in range(n):
        y = y0 + (y1 - y0) * (0.12 + 0.09 * i)
        for s in (-1, 1):
            box(dark, (s * w * 0.31, y, top), (w * 0.20, 0.035, 0.016), 0.004, (0, 0, s * 0.35))
    for k in (0.60, 0.80):
        box(dark, (0, y0 + (y1 - y0) * k, top - 0.004), (w * 0.94, 0.012, 0.016), 0.002)
    for s in (-1, 1):
        for y in (y0 + 0.07, y1 - 0.07):
            tube(trim, (s * w * 0.38, y, top - 0.01), (s * w * 0.38, y, top + 0.018), 0.022, 0.018, 0.0, 12)


def light(kind, at, energy, size, color):
    ld = bpy.data.lights.new("L", kind)
    ld.energy, ld.color = energy, color
    if kind == "AREA":
        ld.size = size
    ob = bpy.data.objects.new("L", ld)
    ob.location = at
    ob.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(ob)


def camera(target, elev, scale, dist=12.0):
    cd = bpy.data.cameras.new("Cam")
    cd.type, cd.ortho_scale = "ORTHO", scale
    ob = bpy.data.objects.new("Cam", cd)
    e = math.radians(elev)
    ob.location = Vector(target) + Vector((0, -math.cos(e) * dist, math.sin(e) * dist))
    ob.rotation_euler = (Vector(target) - ob.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.scene.camera = ob


def gun(make, cls, lit):
    sc = reset(560, 640)
    body_c, trim_c, dark_c, glow_c, rough, metal = LOOK[make]
    body = material("Body", body_c, rough, metal, coat=0.8)
    trim = material("Trim", trim_c, 0.18, 1.0, coat=0.3)
    dark = material("Dark", dark_c, 0.35, 0.8)
    glow = material("Glow", glow_c, 0.3, 0.0, 2.6) if lit else material("Glow", tuple(c * 0.10 for c in glow_c), 0.25, 0.2)
    # Muzzle position (y, z) and radius per class, for the make's dressing.
    if cls == "rifle":
        box(body, (0, -0.55, 0), (0.42, 1.25, 0.40), 0.07)
        box(body, (0, 0.35, 0.03), (0.30, 0.75, 0.30), 0.06)
        for s in (-1, 1):
            tube(dark, (s * 0.085, 0.6, 0.04), (s * 0.085, 1.72, 0.04), 0.055)
            tube(trim, (s * 0.085, 1.56, 0.04), (s * 0.085, 1.80, 0.04), 0.075)
            box(glow, (s * 0.216, -0.5, 0.06), (0.012, 0.85, 0.05), 0.004)
        box(glow, (0, 0.62, 0.19), (0.05, 0.5, 0.02), 0.006)
        box(dark, (0.30, -0.35, -0.02), (0.18, 0.42, 0.26), 0.04)
        box(trim, (0, -0.62, 0.23), (0.14, 0.95, 0.05), 0.02)
        box(dark, (0, -0.35, 0.30), (0.09, 0.40, 0.09), 0.02)
        detail(body, dark, trim, -1.16, 0.06, 0.42, 0.203)
        tube(dark, (0, 0.55, -0.12), (0, 1.30, -0.12), 0.07)
        mz, mr = (1.55, 0.04), 0.20
    elif cls == "scatter":
        box(body, (0, -0.55, 0), (0.62, 1.05, 0.50), 0.10)
        for x in (-0.15, 0.15):
            for z in (-0.08, 0.20):
                tube(dark, (x, -0.05, z), (x, 1.12, z), 0.135, 0.15)
                tube(glow, (x, 1.06, z), (x, 1.13, z), 0.10)
                tube(trim, (x, 0.88, z), (x, 1.10, z), 0.158)
        box(trim, (0, 0.30, 0.06), (0.72, 0.16, 0.62), 0.04)
        box(glow, (0, -0.55, 0.255), (0.36, 0.07, 0.02), 0.005)
        box(glow, (0, -0.40, 0.255), (0.36, 0.07, 0.02), 0.005)
        box(dark, (0, -0.95, 0.16), (0.40, 0.30, 0.34), 0.06)
        detail(body, dark, trim, -0.80, 0.0, 0.62, 0.253)
        mz, mr = (0.95, 0.06), 0.34
    elif cls == "rail":
        box(body, (0, -0.85, 0), (0.34, 0.95, 0.40), 0.07)
        for s in (-1, 1):
            box(body, (s * 0.115, 0.75, 0.02), (0.085, 2.35, 0.20), 0.03)
            box(trim, (s * 0.165, 0.95, 0.02), (0.025, 1.7, 0.09), 0.008)
        tube(glow, (0, -0.4, 0.02), (0, 1.86, 0.02), 0.032)
        for y in (0.05, 0.55, 1.05, 1.55):
            box(dark, (0, y, 0.02), (0.30, 0.08, 0.26), 0.02)
        tube(dark, (0, -1.05, 0.33), (0, -0.40, 0.33), 0.085)
        tube(glow, (0, -1.09, 0.33), (0, -1.04, 0.33), 0.065)
        detail(body, dark, trim, -1.30, -0.40, 0.34, 0.203)
        mz, mr = (1.72, 0.02), 0.20
    elif cls == "mortar":
        tube(body, (0, -0.95, 0), (0, 0.10, 0), 0.40, 0.46, 0.06)
        tube(body, (0, 0.10, 0), (0, 0.95, 0), 0.40, 0.47, 0.03)
        tube(dark, (0, 0.90, 0), (0, 1.02, 0), 0.40)
        tube(glow, (0, 0.98, 0), (0, 1.035, 0), 0.34)
        for y in (-0.62, 0.10, 0.80):
            ring(trim, (0, y, 0), 0.455, 0.045)
        for s in (-1, 1):
            tube(dark, (s * 0.46, -0.55, 0.10), (s * 0.46, 0.45, 0.10), 0.085)
            tube(glow, (s * 0.46, -0.30, 0.10), (s * 0.46, 0.20, 0.10), 0.088)
        box(dark, (0, -0.35, 0.44), (0.16, 0.6, 0.10), 0.03)
        mz, mr = (0.86, 0.0), 0.50
    else:
        tube(body, (0, -1.0, 0), (0, -0.15, 0), 0.31, 0.31, 0.07)
        for i in range(6):
            a = math.tau * i / 6 + 0.3
            x, z = 0.17 * math.cos(a), 0.17 * math.sin(a)
            tube(dark, (x, -0.2, z), (x, 1.42, z), 0.052)
            tube(trim, (x, 1.36, z), (x, 1.46, z), 0.062)
        for y in (0.25, 0.80, 1.28):
            tube(trim, (0, y, 0), (0, y + 0.07, 0), 0.25)
        tube(glow, (0, -0.15, 0), (0, 1.3, 0), 0.07)
        ring(glow, (0, -0.42, 0), 0.315, 0.026)
        ring(glow, (0, -0.72, 0), 0.315, 0.026)
        tube(dark, (0.36, -0.95, -0.05), (0.36, -0.30, -0.05), 0.15)
        mz, mr = (1.12, 0.0), 0.30
    y, z = mz
    if make == "celestial":
        ring(trim, (0, y, z), mr + 0.17, 0.030)
        ring(glow, (0, y - 0.20, z), mr + 0.30, 0.020)
        for s in (-1, 1):
            fin(body, (s * 0.24, -0.35, 0.10), s)
    elif make == "infernal":
        for s in (-1, 1):
            horn(material("Horn", (0.17, 0.012, 0.018), 0.28, 0.4, coat=1.0), trim, (s * (mr + 0.02), y - 0.95, z + 0.02), s, 1.08, 0.155)
            for i in range(3):
                tube(trim, (s * 0.22, -0.95 + i * 0.22, 0.16), (s * 0.44, -1.06 + i * 0.22, 0.26), 0.05, 0.002, 0.0)
    else:
        ring(trim, (0, y, z), mr + 0.20, 0.030, arc=(20, 205))
        ring(glow, (0, y - 0.16, z), mr + 0.30, 0.018, arc=(60, 170))
        horn(material("Horn", (0.05, 0.04, 0.08), 0.2, 0.8, coat=1.0), trim, (mr + 0.02, y - 0.95, z + 0.02), 1, 1.08, 0.155)
        fin(body, (-0.24, -0.35, 0.10), -1)
    light("AREA", (-3, -3, 5), 210, 3.0, (1.0, 0.97, 0.94))
    light("AREA", (3.5, 4, 3), 430, 2.5, (1.0, 0.42, 0.50))
    light("AREA", (-3.5, 4, 2), 300, 2.0, (0.45, 0.66, 1.0))
    camera((0, 0.25, 0.05), 52, 3.05)
    return sc


def cover(make):
    sc = reset(900, 420)
    body_c, trim_c, dark_c, glow_c, rough, metal = LOOK[make]
    glow = material("Glow", glow_c, 0.3, 0.0, 2.4)
    trim = material("Trim", trim_c, 0.2, 1.0, coat=0.3)
    dark = material("Dark", dark_c, 0.45, 0.6)
    if make == "celestial":
        # A pearl parapet: a capped slab on balusters, gold band, a halo set in the middle.
        body = material("Body", (0.72, 0.74, 0.80), 0.28, 0.0, coat=0.7)
        box(body, (0, 0, 1.00), (4.3, 0.52, 0.22), 0.06)
        box(body, (0, 0, 0.10), (4.3, 0.56, 0.24), 0.05)
        box(trim, (0, -0.02, 0.86), (4.2, 0.50, 0.05), 0.015)
        for i in range(9):
            x = -1.92 + i * 0.48
            if abs(x) > 0.5:
                tube(body, (x, 0, 0.2), (x, 0, 0.5), 0.10, 0.17)
                tube(body, (x, 0, 0.5), (x, 0, 0.86), 0.17, 0.08)
        box(body, (0, 0, 0.52), (1.0, 0.44, 0.75), 0.04)
        ring(trim, (0, -0.25, 0.52), 0.27, 0.030)
        ring(glow, (0, -0.25, 0.52), 0.19, 0.018)
    elif make == "infernal":
        # A riot wall of black iron plates with spikes and a hot seam.
        body = material("Body", (0.05, 0.045, 0.055), 0.32, 0.85, coat=0.4)
        for i in range(5):
            x = -1.72 + i * 0.86
            box(body, (x, 0.02 * (i % 2), 0.55), (0.80, 0.24, 1.10 + 0.10 * (i % 2)), 0.05, (0, 0, 0))
            for dx in (-0.28, 0.28):
                for z in (0.16, 0.94):
                    tube(trim, (x + dx, -0.10, z), (x + dx, -0.17, z), 0.035)
            tube(trim, (x, 0, 1.08), (x, 0.04, 1.42), 0.075, 0.004, 0.0)
            for k in range(4):
                box(dark, (x, -0.13, 0.66 + 0.055 * k), (0.42, 0.03, 0.022), 0.006)
            box(trim, (x, -0.13, 0.20), (0.62, 0.02, 0.012), 0.003)
        box(glow, (0, -0.125, 0.56), (4.2, 0.02, 0.022), 0.004)
        box(dark, (0, -0.10, 0.32), (4.3, 0.16, 0.10), 0.03)
    else:
        # A fallen slab: cracked pieces leaning on each other, a chain of violet light in the cracks.
        body = material("Body", (0.10, 0.085, 0.15), 0.42, 0.3, coat=0.3)
        for x, w, h, r in ((-1.72, 0.92, 1.02, 0.05), (-0.86, 0.80, 1.20, -0.04), (0.02, 0.92, 0.94, 0.03),
                           (0.90, 0.80, 1.14, -0.05), (1.72, 0.84, 0.92, 0.06)):
            box(body, (x, 0, h / 2), (w * 0.95, 0.42, h), 0.07, (0, r, 0))
        for x in (-1.28, -0.43, 0.48, 1.32):
            box(glow, (x, -0.10, 0.52), (0.028, 0.02, 0.92), 0.004, (0, 0.04 if x < 0 else -0.05, 0))
        ring(trim, (0.35, -0.24, 0.62), 0.36, 0.028, arc=(30, 250))
    light("AREA", (0, 5, 4), 620, 5.0, (1.0, 0.60, 0.62))
    light("AREA", (-4, -4, 4), 260, 4.0, (0.80, 0.86, 1.0))
    camera((0, 0, 0.60), 14, 4.75)
    return sc


names = ["%s_%s" % (m, c) for m in MAKES for c in CLASSES]
covers = ["cover_" + m for m in MAKES]
todo = names if WHICH == "guns" else covers if WHICH == "covers" else WHICH.split(",")
for name in todo:
    if name.startswith("cover_"):
        jobs = [(name, cover(name[6:]))]
        jobs[0][1].render.filepath = os.path.join(OUT, name + ".png")
        bpy.ops.render.render(write_still=True)
        continue
    make, cls = name.split("_")
    for lit in (True, False):
        sc = gun(make, cls, lit)
        sc.render.filepath = os.path.join(OUT, name + ("" if lit else "_cold") + ".png")
        bpy.ops.render.render(write_still=True)
