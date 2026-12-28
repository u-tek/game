extends SceneTree
## How much a player's own hands change a fight (docs/dev/combat-v2.md): the same close fights on auto
## and by a bot that plays like a person: it fires one gun (a sight that is on the weak point part of the
## time), goes for BREAK when a ring shows, ducks to reload and casts ultimates by hand.
##   tools/gd --headless --path . -s tests/tools/hand_bot.gd -- seeds=30 [stage=24]

const TEAM := ["uriela", "lucen", "kessa", "brakka", "liora"]
const STAGES := [6, 14, 24, 36, 48]
const ON_WEAK_BP := 5500
const REACT_MS := 400
## auto; the gun on the nearest foe, on the weakest, and going for BREAK first; ultimates by hand; it all.
const PLAYS := ["auto", "nearest", "weakest", "gun", "ultimates", "both"]


func _init() -> void:
	var seeds := 30
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			seeds = int(a.get_slice("=", 1))
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("stage="):
			only = a.get_slice("=", 1)
	for si: int in STAGES:
		if only != "" and int(only) != si:
			continue
		var line := "%-5s" % StageData.stage(si).id
		for how: String in PLAYS:
			# The lowest level that wins half the fights this way.
			var lo := 1
			var hi := 240
			while lo < hi:
				var mid := (lo + hi) / 2
				if float(_run(si, mid, seeds, how).win) >= 50.0:
					hi = mid
				else:
					lo = mid + 1
			var r := _run(si, lo, seeds, how)
			line += " | %s lv %d: %d%% %.0f s, breaks %.1f, chorus %.1f, her share %d%%" % [how, lo, r.win, r.s, r.breaks, r.chorus, r.share]
		print(line)
	quit()


func _setup(si: int, lv: int, sd: int) -> Dictionary:
	var st: Dictionary = StageData.stage(si)
	var allies: Array = []
	for i in TEAM.size():
		allies.append({"hero_id": TEAM[i], "level": lv, "stars": 1 + lv / 30, "slot": i, "uid": "a%d" % i})
	return {"seed": sd, "allies": allies, "enemies": (st.enemies as Array).duplicate(true), "auto_ultimates": true}


func _run(si: int, lv: int, seeds: int, how: String) -> Dictionary:
	var gun := how in ["nearest", "weakest", "gun", "both"]
	var breaks := how in ["gun", "both"]
	var casts := how in ["ultimates", "both"]
	var r := {"win": 0, "s": 0.0, "breaks": 0.0, "chorus": 0.0, "share": 0.0}
	for sd in seeds:
		var setup := _setup(si, lv, 1000 + sd)
		setup.auto_ultimates = not casts
		var sim := BattleSim.new(setup)
		var her := "a0"
		var since := {}
		var swing := sd * 131
		while not sim.is_over():
			if gun:
				if sim.gunner() == "":
					her = ""
					for u: Dictionary in sim.units:
						if u.side == "ally" and u.alive and (her == "" or str(u.role) == "striker"):
							her = str(u.uid)
					sim.take_gun(her)
				var foe := ""
				for u: Dictionary in sim.units:
					if u.side == "enemy" and u.alive:
						var ring := breaks and sim.can_break(str(u.uid))
						var had := breaks and foe != "" and sim.can_break(foe)
						if foe == "" or (ring and not had) or (how != "nearest" and ring == had and int(u.hp) < int(sim.unit(foe).hp)):
							foe = str(u.uid)
				swing += 7
				var g: Dictionary = sim.unit(sim.gunner())
				sim.set_aim(foe, (swing * 2654435 % 10000) < ON_WEAK_BP)
				sim.set_trigger(int(g.get("reload", 0)) <= 0)
			if casts:
				for u: Dictionary in sim.units:
					var uid := str(u.uid)
					if sim.can_ultimate(uid):
						since[uid] = int(since.get(uid, sim.t_ms))
						if sim.t_ms - int(since[uid]) >= REACT_MS:
							sim.request_ultimate(uid)
							since.erase(uid)
			for e: Dictionary in sim.step():
				if e.type == "break":
					r.breaks += 1.0
				elif e.type == "chorus":
					r.chorus += 1.0
		var o := sim.outcome()
		r.win += 1 if o.victory else 0
		r.s += float(o.duration_ms) / 1000.0
		var total := 0
		for uid: String in o.damage_dealt:
			total += int(o.damage_dealt[uid]) if uid.begins_with("a") else 0
		r.share += 100.0 * float(o.damage_dealt.get("a0", 0)) / maxf(float(total), 1.0)
	for k: String in r:
		r[k] = float(r[k]) / float(seeds)
	r.win = int(float(r.win) * 100.0)
	r.share = int(r.share)
	return r
