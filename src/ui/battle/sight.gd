extends Control
## The player's sight, printed over the field in the poster's ink and signal: a reticle for her weapon
## class, the magazine as a ring of rounds with the count beside it, the reload sweeping round the same
## ring, and a tick for each hit (signal on a weak point). `at` is the aim point in this control's space.

const BP := preload("res://src/ui/v4/battle/battle_print.gd")
const RADIUS := {"rifle": 34.0, "needler": 44.0, "scatter": 62.0, "rail": 26.0, "mortar": 54.0}

var at := Vector2.ZERO
var kind := "rifle"
var rounds := 30
var ammo := 30
## 0..1 while she reloads, else -1.
var reload := -1.0
## What is under it: "" | "body" | "core".
var over := ""
var firing := false
## 0 hidden .. 1 in hand.
var show_k := 0.0
var held := false

var _bloom := 0.0
var _hit := 0.0
var _core := 0.0
var _kill := 0.0
var _reload_t := 0.0
var _reload_len := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func fired() -> void:
	_bloom = minf(_bloom + {"rifle": 0.25, "needler": 0.2, "scatter": 1.0, "rail": 1.0, "mortar": 1.0}[kind], 1.0)


func hit(core: bool, kill: bool) -> void:
	_hit = 1.0
	if core:
		_core = 1.0
	if kill:
		_kill = 1.0


func start_reload(secs: float) -> void:
	_reload_t = 0.0
	_reload_len = secs


func _process(delta: float) -> void:
	show_k = move_toward(show_k, 1.0 if held else 0.0, delta * (9.0 if held else 3.0))
	_bloom = maxf(0.0, _bloom - delta * 5.0)
	_hit = maxf(0.0, _hit - delta * 7.0)
	_core = maxf(0.0, _core - delta * 6.0)
	_kill = maxf(0.0, _kill - delta * 2.5)
	if _reload_len > 0.0:
		_reload_t += delta
		reload = clampf(_reload_t / _reload_len, 0.0, 1.0)
		if reload >= 1.0:
			_reload_len = 0.0
			reload = -1.0
	visible = show_k > 0.01
	if visible:
		queue_redraw()


func _draw() -> void:
	var a := show_k
	var r: float = float(RADIUS[kind]) + _bloom * 12.0
	var hot := over == "core"
	var key := Color(BP.SIG if over != "" else BP.PAPER, a)
	var under := Color(BP.INK, 0.65 * a)
	# Everything is printed twice: an ink plate a little out of register, then the colour.
	for pass_i in 2:
		var c := under if pass_i == 0 else key
		var o := at + (Vector2(2, 2) if pass_i == 0 else Vector2.ZERO)
		var w := 4.0 if pass_i == 0 else 3.0
		match kind:
			"rail":
				for q in 4:
					var d := Vector2.from_angle(q * PI * 0.5)
					draw_line(o + d * (r * 0.5), o + d * (r + 46.0), c, w, true)
				draw_arc(o, r, 0, TAU, 40, c, w * 0.7, true)
			"scatter":
				for q in 4:
					draw_arc(o, r, q * PI * 0.5 + 0.35, q * PI * 0.5 + PI * 0.5 - 0.35, 14, c, w * 1.4, true)
			"mortar":
				draw_arc(o, r, 0, TAU, 48, c, w * 0.7, true)
				for q in 3:
					var d := Vector2.from_angle(-PI * 0.5 + q * TAU / 3.0)
					draw_line(o + d * (r - 14.0), o + d * (r + 12.0), c, w * 1.3, true)
			"needler":
				for q in 6:
					var d := Vector2.from_angle(q * TAU / 6.0)
					draw_line(o + d * r, o + d * (r + 12.0), c, w, true)
			_:
				for q in 4:
					var d := Vector2.from_angle(q * PI * 0.5)
					draw_line(o + d * r, o + d * (r + 18.0), c, w, true)
		draw_circle(o, 4.5 if hot else 3.0, c, true, -1.0, true)
	# The magazine: one mark per round on a ring (a big magazine in groups), the spent ones faint.
	var ring := float(RADIUS[kind]) + 34.0
	var marks := mini(rounds, 30)
	var left := ceili(float(ammo) * marks / maxf(rounds, 1.0))
	if reload >= 0.0:
		left = int(reload * marks)
	for i in marks:
		var d := Vector2.from_angle(-PI * 0.5 + TAU * i / marks)
		var on := i < left
		draw_line(at + d * ring, at + d * (ring + (9.0 if on else 5.0)), Color(BP.INK, 0.5 * a), 5.0, true)
		draw_line(at + d * ring, at + d * (ring + (9.0 if on else 5.0)), Color(BP.PAPER, (0.95 if on else 0.25) * a), 2.5, true)
	var f := Kit.font("compressed")
	var tx := at + Vector2(ring + 20.0, 16.0)
	if tx.x > size.x - 92.0:
		tx.x = at.x - ring - 92.0
	var txt := "%02d" % ammo if reload < 0.0 else "RELOAD"
	var fs := 46 if reload < 0.0 else 30
	var low := reload < 0.0 and ammo * 5 <= rounds
	draw_string(f, tx + Vector2(3, 3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(BP.INK, 0.8 * a))
	draw_string(f, tx, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(BP.SIG if low or reload >= 0.0 else BP.PAPER, a))
	# Hit marks: four short strokes, longer and in signal on a weak point.
	var hk := maxf(_hit, _kill)
	if hk > 0.0:
		var hc := BP.SIG if _core > 0.0 or _kill > 0.0 else BP.PAPER
		var l := 10.0 + 8.0 * _core + 16.0 * _kill
		for q in 4:
			var d := Vector2.from_angle(PI * 0.25 + q * PI * 0.5)
			draw_line(at + d * 13.0 + Vector2(2, 2), at + d * (13.0 + l) + Vector2(2, 2), Color(BP.INK, 0.7 * hk * a), 5.0, true)
			draw_line(at + d * 13.0, at + d * (13.0 + l), Color(hc, hk * a), 4.0, true)
