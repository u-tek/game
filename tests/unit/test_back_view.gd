extends RefCounted
## The battle's back view (docs/dev/combat-v2.md): every look has landmarks read off its picture
## (tools/art_back_rig.py -> data/back_rigs.json) in the order a body has them, one shared rig stands up
## any of them at the same height, and every faction and class has its gun.

const GunRig := preload("res://src/ui/battle/gun_rig.gd")


func test_every_look_has_landmarks(t: TestCtx) -> void:
	var looks: Array[String] = []
	for d: Dictionary in HeroData.all():
		looks.append(str(d.id))
		t.ok(not BackFigure.rig_of(str(d.id)).is_empty(), "%s has a back rig" % d.id)
	for s: Dictionary in SkinData.all():
		if HeroArt.has_skin_art(str(s.hero), str(s.id)):
			looks.append("%s/%s" % [s.hero, s.art])
	var bad: Array[String] = []
	for key in looks:
		var r := BackFigure.rig_of(key.get_slice("/", 0), key.get_slice("/", 1) if "/" in key else "")
		var ys := [r.top, r.chin, r.shoulder, r.waist, r.hip, r.knee, r.sole]
		var ok := ResourceLoader.exists("res://" + str(r.image))
		for i in ys.size() - 1:
			ok = ok and float(ys[i]) < float(ys[i + 1])
		if "/" in key and key.get_slice("/", 1) not in str(r.image):
			ok = false
		if not ok:
			bad.append(key)
	t.eq(bad, [] as Array[String], "every look: its own picture, landmarks from crown to sole (run tools/art_back_rig.py)")


func test_one_rig_fits_everyone(t: TestCtx) -> void:
	for d: Dictionary in HeroData.all():
		var f := HeroArt.make_back(str(d.id)) as BackFigure
		var h := f.get_height()
		t.ok(h > 80.0 and h < 330.0, "%s stands %d px" % [d.id, int(h)])
		var s := f.shoulder(1.0)
		t.ok(s.x > 0.0 and -s.y > h * 0.5 and -s.y < h, "%s: the gun floats beside her shoulder" % d.id)
		t.eq(f.role, str(d.role), "her role picks her gun")
		f.free()


func test_every_gun_exists(t: TestCtx) -> void:
	for f: String in ["celestial", "infernal", "fallen"]:
		t.ok(ResourceLoader.exists(GunRig.DIR + "cover_%s.png" % f), "%s cover" % f)
		for role: String in BattleSim.WEAPONS:
			var id := "%s_%s" % [f, BattleSim.weapon(role).id]
			t.ok(GunRig.meta().has(id) and ResourceLoader.exists(GunRig.DIR + id + ".png")
				and ResourceLoader.exists(GunRig.DIR + id + "_cold.png"), "the %s gun, lit and cold" % id)
