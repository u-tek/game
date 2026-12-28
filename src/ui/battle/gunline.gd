extends Node
## The back-view battle's hands and eyes (docs/dev/combat-v2.md): the squad's line seen from behind, each
## heroine with her floating gun (gun_rig.gd) at her own faction's cover, the camera that pushes in on
## the one the player fires, the sight (sight.gd), everything that flies (fire_layer.gd) and the foes
## moving up-field. The battle screen builds it, feeds it touches and the sim's events, and calls step()
## every frame; the rules (rounds, ammo, cover, breaks) are BattleSim's.
##
## Untouched, the squad fights by itself in a wide shot. Holding the field takes the lead heroine's gun:
## drag to aim, let go to take cover and reload; left alone for AUTO_BACK seconds she goes back to auto.

const GunRig := preload("res://src/ui/battle/gun_rig.gd")
const FireLayer := preload("res://src/ui/battle/fire_layer.gd")
const Sight := preload("res://src/ui/battle/sight.gd")
const BP := preload("res://src/ui/v4/battle/battle_print.gd")

const LINE_ORDER := [2, 0, 3, 1, 4]
## Her height (share of the field) and the spacing along the line (share of the width): wide, in hand.
const TALL_WIDE := 0.31
const TALL_HAND := 0.46
const PITCH_HAND := 0.4
const FOE_TALL := 0.29
const FOE_FRONT_X := [0.3, 0.7]
const FOE_BACK_X := [0.16, 0.5, 0.84]
## The foes come this much closer while a gun is in hand.
const PUSH_IN := 0.13
## Real seconds without a touch before she fights on by herself.
const AUTO_BACK := 1.8
const DRAG_GAIN := 1.55
## How far off a body (and its weak point) still counts, px, by class.
const REACH := {"rifle": 12.0, "needler": 18.0, "scatter": 40.0, "rail": 6.0, "mortar": 46.0}
const CORE_REACH := {"rifle": 9.0, "needler": 12.0, "scatter": 18.0, "rail": 5.0, "mortar": 18.0}
## Her weak point: this far up her height.
const WEAK_UP := 0.68
const CHORUS_RIM := Color(1.0, 0.84, 0.42)
const HOT_CORE := Color(1.0, 0.62, 0.36)

var sim: BattleSim
var views: Dictionary = {}
var screen: Control
var guns: Dictionary = {}
var fire: Node2D
var sight: Control
var covers: Node2D
## The heroine whose gun is (or would be) in the player's hands.
var lead := ""
## A finger is on the field.
var held := false
## 0 the wide shot .. 1 pushed in on the lead.
var hand := 0.0
var speed := 1
var field := Rect2()
var champion := false
var rim := Color(1.0, 0.72, 0.62)

var _line: Array[String] = []
var _cover_of: Dictionary = {}
var _foe_home: Dictionary = {}
var _foe_t: Dictionary = {}
var _target: Dictionary = {}
var _wound: Dictionary = {}
var _volleys: Dictionary = {}
var _down_until: Dictionary = {}
var _cam := 0.0
var _idle := 0.0
var _t := 0.0
var _now := 0.0
var _over := {"uid": "", "core": false}
var _over_x := 0.0
var _marks: Node2D
var _aimed := false
var _w := 720.0


## units: the layer the unit views stand in (the covers go under the squad there); fx: the layer over them.
func build(p_screen: Control, p_sim: BattleSim, p_views: Dictionary, units: Node2D, fx: Node2D) -> void:
	name = "Gunline"
	screen = p_screen
	sim = p_sim
	views = p_views
	covers = Node2D.new()
	covers.name = "Covers"
	units.add_child(covers)
	_marks = Node2D.new()
	_marks.name = "WeakPoints"
	_marks.draw.connect(_draw_marks)
	fx.add_child(_marks)
	fire = FireLayer.new()
	fire.name = "Fire"
	fx.add_child(fire)
	for s: int in LINE_ORDER:
		for u: Dictionary in sim.units:
			if u.side == "ally" and int(u.slot) == s:
				_line.append(str(u.uid))
	lead = _line[clampi(int(_line.size() / 2.0), 0, _line.size() - 1)] if not _line.is_empty() else ""
	for u: Dictionary in sim.units:
		var uid := str(u.uid)
		if u.side != "ally":
			_foe_t[uid] = randf() * 20.0
			continue
		var v: Node2D = views[uid]
		var fig: BackFigure = v.get("sprite")
		var g := GunRig.new()
		g.name = "Gun"
		v.add_child(g)
		guns[uid] = g
		var c := Sprite2D.new()
		c.texture = load(GunRig.DIR + "cover_%s.png" % str(v.get("faction")))
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		c.centered = false
		c.offset = Vector2(-c.texture.get_width() * 0.5, -c.texture.get_height())
		covers.add_child(c)
		_cover_of[uid] = c
		fig.set_rim(rim)
	sight = Sight.new()
	sight.name = "Sight"
	sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func layout(f: Rect2) -> void:
	field = f
	_w = f.size.x
	for uid: String in views:
		var v: Node2D = views[uid]
		var sprite: Node2D = v.get("sprite")
		var slot: int = v.get("slot")
		var base_h := float(sprite.call("get_height")) / maxf(absf(sprite.scale.y), 0.001)
		var k := 1.0
		if str(v.get("side")) == "ally":
			k = f.size.y * TALL_HAND / maxf(base_h, 1.0)
			sprite.scale = Vector2(k, k)
			v.set("depth_scale", 1.0)
			var g: GunRig = guns[uid]
			for c in g.get_children():
				c.queue_free()
			var role := str(sprite.get("role"))
			g.setup(str(v.get("faction")), role, f.size.y * TALL_HAND * 0.42, 1.0)
			g.on_shot = _auto_shot.bind(uid)
		else:
			var back := slot >= 2
			var boss: bool = v.get("is_boss")
			k = f.size.y * FOE_TALL * (0.84 if back else 1.0) * (1.3 if boss else 1.0) / maxf(base_h, 1.0)
			var x := _w * (float(FOE_BACK_X[clampi(slot - 2, 0, 2)]) if back else float(FOE_FRONT_X[clampi(slot, 0, 1)]))
			var y := f.position.y + f.size.y * (0.395 if back else 0.52)
			if champion:
				k = f.size.y * 0.5 / maxf(base_h, 1.0)
				x = _w * 0.5
				y = f.position.y + f.size.y * 0.58
			if boss:
				y = maxf(y, f.position.y + base_h * k + 40.0)
			_foe_home[uid] = Vector2(x, y)
			sprite.scale = Vector2(k, k)
			v.set("depth_scale", 0.86 if back else 0.98)
		v.set("_head_h", float(sprite.call("get_height")))
	if not _aimed:
		sight.set("at", f.position + f.size * Vector2(0.5, 0.36))
	_cam = _cam_want()
	place()


# ------------------------------------------------------------------ the frame

## delta: real seconds; live: the fight's clock is running (not in an ultimate's hold or a hit stop).
func step(delta: float, live: bool, now_ms: float) -> void:
	_t += delta
	_now = now_ms
	fire.set("speed", minf(float(speed), 2.0))
	fire.set("paused", not live)
	if live:
		_hold_the_gun(delta)
		_wind_ups(now_ms)
		for uid: String in _foe_t:
			var v: Node2D = views[uid]
			if not v.get("dead") and not (v.get("statuses") as Dictionary).has("stun"):
				_foe_t[uid] = float(_foe_t[uid]) + delta
	hand = move_toward(hand, 1.0 if sim.gunner() != "" else 0.0, delta * 2.4)
	_cam = lerpf(_cam, _cam_want(), 1.0 - exp(-delta * 7.0))
	place()
	if live:
		_look()
	_pose(now_ms)
	sight.set("held", sim.gunner() != "" and live)
	_marks.queue_redraw()


## The gun in hand: whose, the trigger and what the sight is on.
func _hold_the_gun(delta: float) -> void:
	if held:
		_idle = 0.0
		if sim.gunner() == "":
			take(lead if _alive(lead) else _next_alive())
	elif sim.gunner() != "":
		_idle += delta
		if _idle > AUTO_BACK:
			sim.take_gun("")
	sim.set_trigger(held and sim.gunner() != "")
	sim.set_aim(str(_over.uid), bool(_over.core))


## What the sight is over; it sticks a little to a foe that moves, and leans to one just beside it.
func _look() -> void:
	if sim.gunner() == "":
		_over = {"uid": "", "core": false}
		return
	var kind := str(sight.get("kind"))
	var at: Vector2 = sight.get("at")
	var was := str(_over.uid)
	if held and was != "" and _alive(was):
		var x := weak_point(was).x
		at.x += (x - _over_x) * 0.75
	var best := ""
	var best_d := INF
	var near := ""
	var near_d := 90.0
	for uid: String in _foe_home:
		if not _alive(uid):
			continue
		var r := _body(uid)
		var d := absf(at.x - r.get_center().x)
		if r.grow(float(REACH[kind])).has_point(at) and d < best_d:
			best = uid
			best_d = d
		var out := (at - at.clamp(r.position, r.end)).length()
		if out > 0.0 and out < near_d:
			near = uid
			near_d = out
	if held and best == "" and near != "":
		at = at.move_toward(_body(near).get_center(), 240.0 * get_process_delta_time())
	sight.set("at", at)
	var core := best != "" and at.distance_to(weak_point(best)) < _body(best).size.y * 0.065 + float(CORE_REACH[kind])
	_over = {"uid": best, "core": core}
	_over_x = weak_point(best).x if best != "" else 0.0
	sight.set("over", "" if best == "" else ("core" if core else "body"))


## A foe's basic attack starts its swing early enough that the shot leaves when it should.
func _wind_ups(now_ms: float) -> void:
	for uid: String in _foe_home:
		var v: Node2D = views[uid]
		if v.get("dead") or _wound.has(uid) or (v.get("statuses") as Dictionary).has("stun"):
			continue
		var lead_ms := float(v.get("release_ms"))
		if lead_ms <= 0.0:
			lead_ms = float(v.get("hit_ms"))
		if lead_ms <= 0.0:
			lead_ms = 360.0
		if float(sim.t_ms + sim.next_attack(uid)) - now_ms <= lead_ms + 120.0:
			_wound[uid] = true
			v.call("play_attack", v.global_position + Vector2((_w * 0.5 - v.position.x) * 0.1, field.size.y * 0.05))


func _pose(now_ms: float) -> void:
	var gunner := sim.gunner()
	var at: Vector2 = sight.get("at")
	for uid: String in guns:
		var v: Node2D = views[uid]
		var fig: BackFigure = v.get("sprite")
		var g: GunRig = guns[uid]
		g.speed = float(speed)
		g.position = fig.shoulder(g.side)
		if v.get("dead"):
			g.visible = false
			continue
		var mark := Vector2.INF
		if uid == gunner:
			mark = screen.get_global_transform() * at
			fig.ducking = not held or g.reloading()
		else:
			var tid := str(_target.get(uid, ""))
			if not _alive(tid):
				tid = _nearest_foe(v.position.x)
			if tid != "":
				mark = views[tid].call("chest_global")
			fig.ducking = now_ms < float(_down_until.get(uid, -1.0))
		g.has_mark = mark != Vector2.INF
		if g.has_mark:
			g.mark = v.to_local(mark)
			fig.aim = clampf((mark.x - v.global_position.x) / (_w * 0.5), -1.0, 1.0)
		(_cover_of[uid] as Sprite2D).modulate = Color(1, 1, 1)


# ------------------------------------------------------------------ the camera

func _cam_want() -> float:
	var mid := (_line.size() - 1) * 0.5
	var at: Vector2 = sight.get("at") if sight else Vector2.ZERO
	var k := smoothstep(0.0, 1.0, hand)
	return lerpf(mid, _line.find(lead) + (at.x / maxf(_w, 1.0) - 0.5) * 0.55, k) if lead != "" else mid


## Puts everyone where the camera sees them.
func place() -> void:
	var k := smoothstep(0.0, 1.0, hand)
	var n := _line.size()
	var pitch := _w * lerpf(clampf(0.84 / maxf(n - 1, 1), 0.205, 0.3), PITCH_HAND, k)
	var z := lerpf(TALL_WIDE / TALL_HAND, 1.0, k)
	for i in n:
		var uid := _line[i]
		var v: Node2D = views[uid]
		# Every other heroine a step up in the wide shot, so shoulders overlap instead of colliding.
		var up := field.size.y * 0.022 * (1.0 - k) * float(i % 2)
		v.position = Vector2(_w * 0.5 + (i - _cam) * pitch, field.end.y + field.size.y * lerpf(-0.012, 0.03, k) - up)
		v.scale = Vector2(z, z)
		var c: Sprite2D = _cover_of[uid]
		var cs := _w * 0.5 / maxf(c.texture.get_width(), 1.0) * z
		c.scale = Vector2(cs, cs)
		c.position = v.position + Vector2(0, -field.size.y * TALL_HAND * 0.17 * z)
	var fz := 1.0 + PUSH_IN * k
	var pan := (_cam - (n - 1) * 0.5) * _w * 0.1
	var hy := field.position.y + field.size.y * 0.24
	for uid: String in _foe_home:
		var h: Vector2 = _foe_home[uid]
		var ft: float = _foe_t[uid]
		var sway := (sin(ft * 0.9) * 0.7 + sin(ft * 1.7 + 1.0) * 0.3) * _w * 0.055 if Kit.motion_ok() else 0.0
		var v: Node2D = views[uid]
		v.position = Vector2(_w * 0.5 + (h.x + sway - _w * 0.5) * fz - pan, hy + (h.y - hy) * fz)
		v.scale = Vector2(fz, fz)


## How far the picture behind them slides and grows with the camera: (offset px, scale).
func backdrop() -> Array:
	var k := smoothstep(0.0, 1.0, hand)
	return [-(_cam - (_line.size() - 1) * 0.5) * _w * 0.035, 1.12 + 0.05 * k]


# ------------------------------------------------------------------ touches

## A finger comes down at p (the screen's space).
func press(p: Vector2) -> void:
	held = true
	_idle = 0.0
	var foe := foe_at(p)
	# Up-field the sight goes to the finger; lower down the thumb steers it from where it is.
	if foe != "" or p.y < field.position.y + field.size.y * 0.56:
		sight.set("at", _clamp_at(p + (Vector2(0, -26) if foe != "" else Vector2(0, -56))))
	elif not _aimed:
		var f := _nearest_foe(_w * 0.5)
		if f != "":
			sight.set("at", _clamp_at(_body(f).get_center()))
	_aimed = true


func drag(rel: Vector2) -> void:
	if held:
		sight.set("at", _clamp_at((sight.get("at") as Vector2) + rel * DRAG_GAIN))


func release() -> void:
	held = false


func _clamp_at(p: Vector2) -> Vector2:
	return p.clamp(field.position + Vector2(24, 24), Vector2(field.end.x - 24, field.position.y + field.size.y * 0.72))


## Hands the player her gun. False when she can't (down, or already in hand).
func take(uid: String) -> bool:
	if uid == "" or not _alive(uid) or not sim.take_gun(uid):
		return false
	lead = uid
	_idle = 0.0
	var w := BattleSim.weapon(str(sim.unit(uid).role))
	sight.set("kind", str(w.id))
	sight.set("rounds", int(w.rounds))
	sight.set("ammo", int(sim.unit(uid).ammo))
	sight.set("reload", -1.0)
	sight.set("_reload_len", 0.0)
	if screen.has_method("_layout_order"):
		screen.call("_layout_order")
	return true


func foe_at(p: Vector2) -> String:
	var best := ""
	var best_d := INF
	for uid: String in _foe_home:
		if _alive(uid) and _body(uid).grow(10.0).has_point(p):
			var d := absf(p.x - _body(uid).get_center().x)
			if d < best_d:
				best = uid
				best_d = d
	return best


func ally_at(p: Vector2) -> String:
	var best := ""
	var best_d := INF
	for uid: String in _line:
		if _alive(uid) and _body(uid).has_point(p):
			var d := absf(p.x - _body(uid).get_center().x)
			if d < best_d:
				best = uid
				best_d = d
	return best


## A unit's body on the screen (its middle third: wings and cloth don't count).
func _body(uid: String) -> Rect2:
	var v: Node2D = views[uid]
	var h := float(v.get("_head_h")) * v.scale.y
	var foot := _to_screen(v.to_global((v.call("body_offset") as Vector2)))
	var bw := h * (0.34 if _foe_home.has(uid) else 0.4)
	return Rect2(foot.x - bw * 0.5, foot.y - h, bw, h)


## A foe's weak point on the screen.
func weak_point(uid: String) -> Vector2:
	var v: Node2D = views[uid]
	return _to_screen(v.to_global((v.call("body_offset") as Vector2) + Vector2(0, -float(v.get("_head_h")) * WEAK_UP)))


func _to_screen(g: Vector2) -> Vector2:
	return screen.get_global_transform().affine_inverse() * g


func _alive(uid: String) -> bool:
	return uid != "" and views.has(uid) and not bool(views[uid].get("dead")) and int(views[uid].get("hp")) > 0


func _next_alive() -> String:
	for uid: String in _line:
		if _alive(uid):
			return uid
	return ""


func _nearest_foe(x: float) -> String:
	var best := ""
	var best_d := INF
	for uid: String in _foe_home:
		if _alive(uid):
			var d := absf(views[uid].position.x - x)
			if d < best_d:
				best = uid
				best_d = d
	return best


# ------------------------------------------------------------------ the sim's events

func light(uid: String) -> Color:
	return GunRig.LIGHT.get(str(views[uid].get("faction")), Color.WHITE) if views.has(uid) else Color.WHITE


## An ally's basic attack on auto: her gun's volley at `target`, the first round landing with the damage.
func auto_attack(uid: String, target: String) -> void:
	if not guns.has(uid):
		return
	_target[uid] = target
	_down_until.erase(uid)
	var g: GunRig = guns[uid]
	if g.reloading():
		g.reload(0.0)
	g.volley()
	_volleys[uid] = int(_volleys.get(uid, 0)) + 1


func _auto_shot(g: GunRig, uid: String) -> void:
	var tid := str(_target.get(uid, ""))
	if not views.has(tid) or views[uid].get("dead"):
		return
	_leave(uid, g, views[tid].call("chest_global"), 0.13, 0.75)
	var near := uid == lead
	UI.sfx("gun_" + g.kind, randf_range(0.94, 1.06), -5.0 if near else -10.0)
	# Now and then, between volleys, she ducks and changes the magazine (for the eye only).
	if g._left == 0 and int(_volleys[uid]) % 4 == 0 and uid != sim.gunner():
		g.reload(0.9 / float(speed))
		_down_until[uid] = _now + 900.0


## A hand-fired round (shown as soon as the sim has it: its damage follows when it lands).
func round_fired(ev: Dictionary, flight: float) -> void:
	var uid := str(ev.src)
	if not guns.has(uid):
		return
	var g: GunRig = guns[uid]
	var to: Vector2 = screen.get_global_transform() * (sight.get("at") as Vector2)
	_leave(uid, g, to, flight, 1.0)
	sight.set("ammo", int(ev.ammo))
	sight.call("fired")
	UI.sfx("gun_" + g.kind, randf_range(0.95, 1.05))


func _leave(uid: String, g: GunRig, to: Vector2, flight: float, k: float) -> void:
	var fig: BackFigure = views[uid].get("sprite")
	var z: float = views[uid].scale.y
	fig.recoil(g.kick(k), g.side, g.color)
	var m: Vector2 = fire.to_local(g.muzzle_global())
	var heavy := g.kind in ["scatter", "rail", "mortar"]
	fire.call("shot", g.kind, m, fire.to_local(to), g.color, maxf(flight, 0.07), true, z)
	fire.call("muzzle", m, g.aim_dir(), g.color, (64.0 if heavy else 36.0) * z)
	if g.kind in ["rifle", "needler", "scatter"]:
		fire.call("casing", fire.to_local(g.global_position), g.side, z * (1.5 if heavy else 1.0))


func reloading(ev: Dictionary) -> void:
	var uid := str(ev.unit)
	if not guns.has(uid):
		return
	var secs := float(ev.ms) / 1000.0 / float(speed)
	(guns[uid] as GunRig).reload(secs)
	if uid != sim.gunner():
		return
	if secs > 0.0:
		sight.call("start_reload", secs)
		UI.sfx("mag_out")
	else:
		sight.set("ammo", int(sight.get("rounds")))
		UI.sfx("mag_in")


## A foe's shot leaves for `target`, to land in `flight` seconds.
func foe_shot(uid: String, target: String, flight: float) -> void:
	_wound.erase(uid)
	if not views.has(uid) or not views.has(target) or views[uid].get("dead"):
		return
	var v: Node2D = views[uid]
	var from: Vector2 = fire.to_local(v.call("hand_global"))
	var to: Vector2 = fire.to_local(struck_at(target))
	var kind := str(BattleSim.weapon(str((v.get("sprite") as Node).get("role"))).id)
	fire.call("shot", kind, from, to, BP.SIG.lerp(light(uid), 0.25), flight, false, 0.9)
	fire.call("muzzle", from, (to - from).normalized(), BP.SIG, 30.0)
	UI.sfx("gun_foe", randf_range(0.92, 1.08))


## Where a shot at her lands: her back, or the top of her cover while she is down behind it.
func struck_at(uid: String) -> Vector2:
	var v: Node2D = views[uid]
	if sim.in_cover(uid) and _cover_of.has(uid):
		var c: Sprite2D = _cover_of[uid]
		return c.to_global(Vector2(randf_range(-0.2, 0.2) * c.texture.get_width(), -c.texture.get_height() * 0.8))
	return v.call("chest_global")


## A blow on a heroine: sparks where it lands (off her cover while she is behind it).
func struck(uid: String, heavy: bool) -> void:
	var at := fire.to_local(struck_at(uid))
	fire.call("sparks", at, Color(1.0, 0.8, 0.55) if sim.in_cover(uid) else BP.SIG, 10 if heavy else 6, 460.0)


func landed(uid: String, src: String, core: bool, kill: bool) -> void:
	var g: GunRig = guns.get(src)
	if g == null or not views.has(uid):
		return
	var by_hand := src == sim.gunner()
	var at: Vector2 = fire.to_local(screen.get_global_transform() * (sight.get("at") as Vector2) if by_hand and str(_over.uid) == uid else views[uid].call("chest_global"))
	var heavy := g.kind in ["scatter", "rail", "mortar"]
	fire.call("sparks", at, HOT_CORE if core else g.color, 12 if heavy or core else 5, 620.0 if heavy else 420.0)
	if g.kind == "mortar":
		fire.call("ring", at, g.color, 150.0)
	elif g.kind == "rail" or core:
		fire.call("ring", at, HOT_CORE if core else g.color, 62.0, 0.22)
	if by_hand:
		sight.call("hit", core, kill)
		if core:
			UI.sfx("weak", randf_range(0.97, 1.03))


## An ultimate landing on the field: the pillar from her gun.
func ultimate(uid: String, target: String) -> void:
	if not guns.has(uid) or not views.has(target):
		return
	var g: GunRig = guns[uid]
	g.kick(1.6)
	fire.call("pillar", fire.to_local(g.muzzle_global()), fire.to_local(views[target].call("chest_global")), g.color)


func set_chorus(on: bool) -> void:
	for uid: String in guns:
		(views[uid].get("sprite") as BackFigure).set_rim(CHORUS_RIM if on else rim)


func unwind(uid: String) -> void:
	_wound.erase(uid)


func finish() -> void:
	held = false
	sim.take_gun("")
	sight.set("held", false)
	for uid: String in guns:
		(views[uid].get("sprite") as BackFigure).ducking = false


# ------------------------------------------------------------------ weak points

## In hand: a printed diamond on each foe's weak point; one about to cast gets the break ring, filling
## as rounds land on it.
func _draw_marks() -> void:
	if hand <= 0.02 or sim.winner != "":
		return
	var f := Kit.font("mono_bold")
	for uid: String in _foe_home:
		if not _alive(uid):
			continue
		var p: Vector2 = _marks.get_global_transform().affine_inverse() * (screen.get_global_transform() * weak_point(uid))
		var on := str(_over.uid) == uid and bool(_over.core)
		var r := 8.0 + (2.0 * sin(_t * 5.0) if not on else 4.0)
		var a := hand
		for plate: Array in [[BP.INK, Vector2(2, 2), 3.0], [BP.SIG if on else BP.PAPER, Vector2.ZERO, 0.0]]:
			var c: Vector2 = p + plate[1]
			var rr: float = r + float(plate[2])
			_marks.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -rr), c + Vector2(rr, 0), c + Vector2(0, rr), c + Vector2(-rr, 0)]), Color(plate[0], a * (0.95 if float(plate[2]) == 0.0 else 0.7)))
		if not sim.can_break(uid):
			continue
		var pulse := 0.5 + 0.5 * sin(_t * 11.0)
		var rad := 40.0 + 5.0 * pulse
		_marks.draw_arc(p, rad, 0, TAU, 44, Color(BP.INK, 0.65 * a), 8.0, true)
		_marks.draw_arc(p, rad, 0, TAU, 44, Color(BP.SIG, (0.35 + 0.25 * pulse) * a), 4.0, true)
		var done := clampf(float(sim.unit(uid).brk) / float(BattleSim.BREAK_MS), 0.0, 1.0)
		if done > 0.0:
			_marks.draw_arc(p, rad, -PI * 0.5, -PI * 0.5 + TAU * done, 44, Color(BP.PAPER, a), 7.0, true)
		var tw := f.get_string_size("BREAK", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var tag := Rect2(p + Vector2(-tw * 0.5 - 7.0, rad + 6.0), Vector2(tw + 14.0, 21.0))
		_marks.draw_rect(tag, Color(BP.SIG, a))
		_marks.draw_string(f, tag.position + Vector2(7, 16), "BREAK", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(BP.PAPER, a))
