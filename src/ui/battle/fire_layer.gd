extends Node2D
## Everything that flies in the back-view battle, drawn in one place: tracers, rail beams, mortar
## shells, muzzle flashes, sparks, blast rings and spent casings. Shots shrink as they fly up the field
## and grow as they come at the squad. Points are this layer's own space (the field's).

const GLOW := preload("res://src/ui/battle/battle_fx.gd")
const HOT := Color(1.0, 0.97, 0.88)
const MAX_SPARKS := 220
const MAX_SHELLS := 40

var speed := 1.0
var paused := false

var _shots: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _shells: Array[Dictionary] = []
var _add: Node2D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77
	_add = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add.material = m
	_add.draw.connect(_draw_light)
	add_child(_add)


func clear() -> void:
	for a: Array in [_shots, _flashes, _sparks, _rings, _shells]:
		a.clear()
	queue_redraw()
	_add.queue_redraw()


func live() -> int:
	return _shots.size() + _flashes.size() + _sparks.size() + _rings.size() + _shells.size()


## A round from `a` to `b` in `secs`. away: up the field (near to far), else at the squad.
func shot(kind: String, a: Vector2, b: Vector2, col: Color, secs: float, away: bool = true, size: float = 1.0) -> void:
	match kind:
		"scatter":
			for i in 7:
				var off := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(4.0, 34.0) * size
				_shots.append({"k": "ray", "a": a, "b": b + off, "c": col, "t": 0.0, "d": secs * _rng.randf_range(0.85, 1.1), "w": 5.0 * size, "away": away, "len": 0.5})
		"rail":
			_shots.append({"k": "beam", "a": a, "b": b, "c": col, "t": 0.0, "d": 0.26, "w": 17.0 * size, "away": away, "len": 1.0})
		"mortar":
			_shots.append({"k": "shell", "a": a, "b": b, "c": col, "t": 0.0, "d": secs * 1.3, "w": 30.0 * size, "away": away, "len": 0.3})
		"needler":
			var j := Vector2(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-9.0, 9.0)) * size
			_shots.append({"k": "ray", "a": a, "b": b + j, "c": col, "t": 0.0, "d": secs * 0.9, "w": 4.5 * size, "away": away, "len": 0.42})
		_:
			var j2 := Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-6.0, 6.0)) * size
			_shots.append({"k": "ray", "a": a, "b": b + j2, "c": col, "t": 0.0, "d": secs, "w": 7.0 * size, "away": away, "len": 0.5})


## The ultimate's own shot: a pillar of light from her gun to its mark.
func pillar(a: Vector2, b: Vector2, col: Color) -> void:
	_shots.append({"k": "beam", "a": a, "b": b, "c": col, "t": 0.0, "d": 0.6, "w": 90.0, "away": true, "len": 1.0})
	ring(b, col, 230.0, 0.55)
	sparks(b, col, 26, 900.0)


func muzzle(at: Vector2, dir: Vector2, col: Color, size: float) -> void:
	_flashes.append({"p": at, "a": dir.angle(), "c": col, "t": 0.0, "s": size, "j": _rng.randf_range(0.8, 1.25), "r": _rng.randf() * TAU})


func sparks(at: Vector2, col: Color, n: int, power: float) -> void:
	for i in n:
		if _sparks.size() >= MAX_SPARKS:
			_sparks.pop_front()
		_sparks.append({"p": at, "v": Vector2.from_angle(_rng.randf() * TAU) * power * _rng.randf_range(0.25, 1.0) + Vector2(0, -power * 0.2),
			"c": col, "t": 0.0, "d": _rng.randf_range(0.14, 0.36)})


func ring(at: Vector2, col: Color, radius: float, secs: float = 0.35) -> void:
	_rings.append({"p": at, "c": col, "r": radius, "t": 0.0, "d": secs})


func casing(at: Vector2, side: float, size: float) -> void:
	if _shells.size() >= MAX_SHELLS:
		_shells.pop_front()
	_shells.append({"p": at, "v": Vector2(side * _rng.randf_range(170.0, 330.0), _rng.randf_range(-430.0, -260.0)), "a": _rng.randf() * TAU,
		"w": _rng.randf_range(-22.0, 22.0), "t": 0.0, "s": size, "floor": at.y + _rng.randf_range(210.0, 300.0)})


func _process(delta: float) -> void:
	if paused or live() == 0:
		return
	var dt := delta * speed
	for a: Array in [_shots, _flashes, _rings, _sparks, _shells]:
		for e: Dictionary in a:
			e.t = float(e.t) + dt
	for e in _sparks:
		e.v = (e.v as Vector2) * exp(-dt * 5.0) + Vector2(0, 900.0 * dt)
		e.p = (e.p as Vector2) + (e.v as Vector2) * dt
	for e in _shells:
		e.v = (e.v as Vector2) + Vector2(0, 1900.0 * dt)
		e.p = (e.p as Vector2) + (e.v as Vector2) * dt
		e.a = float(e.a) + float(e.w) * dt
		if (e.p as Vector2).y > float(e.floor) and (e.v as Vector2).y > 0.0:
			e.v = Vector2((e.v as Vector2).x * 0.5, -(e.v as Vector2).y * 0.32)
			e.w = float(e.w) * 0.5
	_shots = _shots.filter(func(e: Dictionary) -> bool: return float(e.t) < float(e.d))
	_flashes = _flashes.filter(func(e: Dictionary) -> bool: return float(e.t) < 0.07)
	_rings = _rings.filter(func(e: Dictionary) -> bool: return float(e.t) < float(e.d))
	_sparks = _sparks.filter(func(e: Dictionary) -> bool: return float(e.t) < float(e.d))
	_shells = _shells.filter(func(e: Dictionary) -> bool: return float(e.t) < 0.9)
	queue_redraw()
	_add.queue_redraw()


## The solid things: spent casings.
func _draw() -> void:
	for e in _shells:
		var a := 1.0 - smoothstep(0.6, 0.9, float(e.t))
		draw_set_transform(e.p, float(e.a), Vector2.ONE * float(e.s))
		draw_rect(Rect2(-7, -3, 14, 6), Color(0.16, 0.09, 0.05, a))
		draw_rect(Rect2(-6, -2, 12, 2), Color(1.0, 0.8, 0.42, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_light() -> void:
	var glow: Texture2D = GLOW.glow_texture()
	for e in _shots:
		var k := clampf(float(e.t) / float(e.d), 0.0, 1.0)
		var a: Vector2 = e.a
		var b: Vector2 = e.b
		var near := 1.0 if bool(e.away) else 0.38
		var far := 0.38 if bool(e.away) else 1.0
		var c: Color = e.c
		var w := float(e.w)
		match str(e.k):
			"beam":
				var f := pow(1.0 - k, 1.6)
				_streak(a, b, w * near * f, w * far * f, Color(c, 0.85 * f), Color(c, 0.85 * f))
				_streak(a, b, w * 0.36 * near * f, w * 0.36 * far * f, Color(HOT, f), Color(HOT, f))
				_blob(glow, b, w * 5.0 * far * (0.6 + k), Color(c, 0.8 * f))
			"shell":
				var p := a.lerp(b, k) + Vector2(0, -sin(k * PI) * a.distance_to(b) * 0.12)
				var s := w * lerpf(near, far, k)
				_blob(glow, p, s * 5.0, Color(c, 0.8))
				_add.draw_circle(p, s * 0.55, HOT, true, -1.0, true)
				var q := a.lerp(b, maxf(k - 0.16, 0.0)) + Vector2(0, -sin(maxf(k - 0.16, 0.0) * PI) * a.distance_to(b) * 0.12)
				_streak(q, p, 1.0, s, Color(c, 0.0), Color(c, 0.75))
			_:
				var head := minf(k * (1.0 + float(e.len)), 1.0)
				var tail := maxf(k * (1.0 + float(e.len)) - float(e.len), 0.0)
				var p0 := a.lerp(b, tail)
				var p1 := a.lerp(b, head)
				_streak(p0, p1, w * lerpf(near, far, tail) * 0.4, w * lerpf(near, far, head) * 1.9, Color(c, 0.0), Color(c, 0.75))
				_streak(p0, p1, 0.5, w * lerpf(near, far, head) * 0.8, Color(HOT, 0.0), Color(HOT, 1.0))
	for e in _flashes:
		var k := float(e.t) / 0.07
		var s := float(e.s) * float(e.j) * (1.0 - k * 0.5)
		var c: Color = e.c
		var at: Vector2 = e.p
		_blob(glow, at, s * 3.4, Color(c, 0.75 * (1.0 - k)))
		# A star of tongues, the longest up the barrel.
		for i in 6:
			var ang := float(e.a) + (0.0 if i == 0 else float(e.r) + i * TAU / 5.0)
			var l := s * (1.7 if i == 0 else 0.75)
			var d := Vector2.from_angle(ang)
			var n := d.orthogonal() * s * (0.2 if i == 0 else 0.11)
			_add.draw_polygon(PackedVector2Array([at - n, at + d * l, at + n, at - d * s * 0.1]),
				PackedColorArray([Color(c, 0.9), Color(c, 0.0), Color(c, 0.9), Color(HOT, 1.0)]))
		_add.draw_circle(at, s * 0.24 * (1.0 - k), HOT, true, -1.0, true)
	for e in _rings:
		var k := float(e.t) / float(e.d)
		var r := float(e.r) * (1.0 - pow(1.0 - k, 3.0))
		var c: Color = e.c
		_add.draw_arc(e.p, maxf(r, 1.0), 0, TAU, 48, Color(c, 0.9 * (1.0 - k)), lerpf(float(e.r) * 0.16, 1.0, k), true)
		_blob(glow, e.p, float(e.r) * 1.7, Color(c, 0.7 * pow(1.0 - k, 2.0)))
	for e in _sparks:
		var k := float(e.t) / float(e.d)
		var v: Vector2 = e.v
		_add.draw_line(e.p, (e.p as Vector2) - v * 0.028, Color(e.c, 1.0 - k), 2.6, true)


func _blob(tex: Texture2D, at: Vector2, size: float, col: Color) -> void:
	_add.draw_texture_rect(tex, Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), false, col)


## A tapered streak with a colour at each end.
func _streak(a: Vector2, b: Vector2, wa: float, wb: float, ca: Color, cb: Color) -> void:
	if a.distance_squared_to(b) < 1.0:
		return
	var n := (b - a).normalized().orthogonal()
	_add.draw_polygon(PackedVector2Array([a - n * wa * 0.5, b - n * wb * 0.5, b + n * wb * 0.5, a + n * wa * 0.5]), PackedColorArray([ca, cb, cb, ca]))
