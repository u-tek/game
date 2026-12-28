extends Node2D
## A heroine's gun, floating at her shoulder (tools/blender/guns.py): it turns to its mark, kicks,
## glows while it is loaded and goes cold, tipped up, while it reloads. Nothing holds it, so her body
## never needs a hand on a grip and every heroine can carry every class.
## Classes (battle.json "gunner"): rifle, scatter, rail, mortar, needler; makes: Halo (celestial),
## Horn (infernal) and Fallen.

const DIR := "res://assets/art/ui/guns/"
## Kick per class: px back along the barrel (share of the gun's height), turn (rad), shoulder push (rig px).
const KICK := {"rifle": [0.05, 0.02, 7.0], "needler": [0.035, 0.03, 5.0], "scatter": [0.17, 0.08, 34.0],
	"rail": [0.22, 0.05, 40.0], "mortar": [0.24, 0.06, 46.0]}
## An auto attack's volley: rounds and the gap between them (s).
const VOLLEY := {"rifle": [4, 0.07], "needler": [6, 0.05], "scatter": [1, 0.0], "rail": [1, 0.0], "mortar": [1, 0.0]}
const LIGHT := {"celestial": Color(0.45, 0.9, 1.0), "infernal": Color(1.0, 0.46, 0.2), "fallen": Color(0.74, 0.45, 1.0)}
const SPRING_W := 34.0
const SPRING_Z := 0.5

static var _meta: Dictionary = {}

## Fired once per round of a volley: (this gun).
var on_shot := Callable()
var kind := "rifle"
var color := Color.WHITE
## Which shoulder: 1 right, -1 left.
var side := 1.0
## Where it points (this node's parent space) and whether it has a mark at all.
var mark := Vector2.ZERO
var has_mark := false
var speed := 1.0

var _lit: Sprite2D
var _cold: Sprite2D
var _muzzle := Vector2.ZERO
var _h := 200.0
var _back := 0.0
var _back_v := 0.0
var _twist := 0.0
var _twist_v := 0.0
var _ang := 0.0
var _t := 0.0
var _reload := -1.0
var _reload_len := 1.0
var _glow := 1.0
var _left := 0
var _gap := 0.0
var _next := 0.0


static func meta() -> Dictionary:
	if _meta.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "guns.json"))
		_meta = j if j is Dictionary else {}
	return _meta


## faction and role pick the gun; `height` is its height on the field in px.
func setup(faction: String, role: String, height: float, shoulder_side: float) -> void:
	kind = str(BattleSim.weapon(role).id)
	color = LIGHT.get(faction, Color.WHITE)
	side = shoulder_side
	_t = randf() * 6.0
	var id := "%s_%s" % [faction, kind]
	var m: Dictionary = meta().get(id, {})
	if m.is_empty():
		return
	var size := Vector2(float(m.size[0]), float(m.size[1]))
	var pivot := Vector2(float(m.pivot[0]), float(m.pivot[1]))
	# One scale for all, so a rail stays longer than a scattergun.
	var k := height / 460.0
	_h = size.y * k
	_muzzle = (Vector2(float(m.muzzle[0]), float(m.muzzle[1])) - pivot) * k
	for s: String in ["", "_cold"]:
		var sp := Sprite2D.new()
		sp.texture = load(DIR + id + s + ".png")
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.centered = false
		sp.offset = -pivot
		sp.scale = Vector2(k, k)
		add_child(sp)
		if s == "":
			_lit = sp
		else:
			_cold = sp
	_cold.modulate.a = 0.0


## The muzzle, on the canvas.
func muzzle_global() -> Vector2:
	return to_global(_muzzle)


## Up the barrel, on the canvas.
func aim_dir() -> Vector2:
	return (muzzle_global() - global_position).normalized()


## One round leaves: the kick. Returns the push on her shoulders (rig px).
func kick(k: float = 1.0) -> float:
	var spec: Array = KICK[kind]
	_back_v += float(spec[0]) * _h * SPRING_W * k
	_twist_v += float(spec[1]) * SPRING_W * randf_range(-1.0, 1.0) * k
	_glow = 1.7
	return float(spec[2]) * k


## An auto attack: its rounds one after another, on_shot for each.
func volley() -> void:
	var v: Array = VOLLEY[kind]
	_left = int(v[0])
	_gap = float(v[1])
	_next = 0.0


func reload(secs: float) -> void:
	if secs <= 0.0:
		_reload = -1.0
		return
	_reload = 0.0
	_reload_len = secs
	_left = 0


func reloading() -> bool:
	return _reload >= 0.0


func _process(delta: float) -> void:
	if _lit == null:
		return
	_t += delta
	if _left > 0:
		_next -= delta * speed
		if _next <= 0.0:
			_left -= 1
			_next += _gap
			if on_shot.is_valid():
				on_shot.call(self)
	var n := ceili(minf(delta, 0.05) * 240.0)
	var s := minf(delta, 0.05) / maxf(n, 1)
	for _i in n:
		_back_v += (-SPRING_W * SPRING_W * _back - 2.0 * SPRING_Z * SPRING_W * _back_v) * s
		_back += _back_v * s
		_twist_v += (-SPRING_W * SPRING_W * _twist - 2.0 * SPRING_Z * SPRING_W * _twist_v) * s
		_twist += _twist_v * s
	var want := 0.0
	if has_mark:
		var d := mark - position
		want = clampf(atan2(d.x, -d.y), -0.95, 0.95)
	var tip := 0.0
	var drop := 0.0
	if _reload >= 0.0:
		_reload += delta
		var k := clampf(_reload / _reload_len, 0.0, 1.0)
		# Down and tipped out over the first fifth, held, then a snap back with the glow surging.
		var hold := smoothstep(0.0, 0.2, k) * (1.0 - smoothstep(0.84, 0.97, k))
		tip = side * 0.85 * hold + side * sin(k * PI * 6.0) * 0.05 * hold
		drop = _h * 0.16 * hold
		_glow = 1.0 - hold
		if k >= 1.0:
			_reload = -1.0
			_glow = 2.2
	else:
		_glow = lerpf(_glow, 1.0, 1.0 - exp(-delta * 9.0))
	_ang = lerp_angle(_ang, want, 1.0 - exp(-delta * 16.0))
	rotation = _ang + _twist + tip + (0.02 * sin(_t * 1.3) if Kit.motion_ok() else 0.0)
	var along := Vector2(0, _back).rotated(rotation)
	var bob := Vector2(0, sin(_t * 1.9) * 3.0) if Kit.motion_ok() else Vector2.ZERO
	for sp: Sprite2D in [_lit, _cold]:
		sp.position = (along + bob + Vector2(0, drop)).rotated(-rotation)
	_cold.modulate.a = clampf(1.0 - _glow, 0.0, 1.0)
	var g := maxf(_glow - 1.0, 0.0)
	_lit.modulate = Color(1.0 + 0.5 * g, 1.0 + 0.5 * g, 1.0 + 0.5 * g)
