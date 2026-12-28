class_name BackFigure
extends Node2D
## A heroine seen from behind, for the battle (HeroArt.make_back). Feet at the node origin.
##
## Every heroine and skin shares one rig: a plain grid bent by src/art/back_figure.gdshader from the
## landmarks in data/back_rigs.json (tools/art_back_rig.py reads them off her outline in seconds; there
## is nothing to cut, repaint or place by hand). The guns float beside her (src/ui/battle/gun_rig.gd),
## so her body only stands, leans to the aim, ducks, takes the kick and trails.
## It answers the calls UnitView makes on a HeroSprite; `rig` stays null.

signal vfx_requested(kind: String, global_pos: Vector2, facing: int)

const SHADER := preload("res://src/art/back_figure.gdshader")
const DATA := "res://data/back_rigs.json"
const IMAGE := Vector2(1024, 2048)
## The same size on the field as a HeroSprite at scale 1.
const BASE_SCALE := HeroSprite.BASE_SCALE
const GRID := Vector2i(18, 40)
## The kick's spring (rad/s, damping ratio) and how fast she ducks and leans (1/s).
const KICK_W := 26.0
const KICK_Z := 0.42

static var _rigs: Dictionary = {}

var hero_id := ""
var role := ""
var faction := ""
var facing := 1
var is_dead := false
var rig: Node = null
var holo := false
## A painted back view (false: her front painting, mirrored and backlit, under the back of her hair).
var painted := false
var flash_color := Color(1, 1, 1)
var flash_peak := 0.65
var flash_decay := 6.0
## Where she looks (-1 the left end of the field .. 1 the right) and whether she is down behind her cover.
var aim := 0.0
var ducking := false
## 0.02 in a hit stop or the photo finish, 1 in play.
var speed_scale := 1.0

var _body: Node2D
var _mesh: MeshInstance2D
var _mat: ShaderMaterial
var _m: Dictionary = {}
var _t := 0.0
var _phase := 0.0
var _duck := 0.0
var _lean := 0.0
var _kick := Vector2.ZERO
var _kick_v := Vector2.ZERO
var _trail := Vector2.ZERO
var _trail_v := Vector2.ZERO
var _last := Vector2.INF
var _flap := 0.0
var _gun := 0.0
var _hit := 0.0
var _slump := 0.0
var _cheer := false


## The landmarks of a look: her skin's, else her base look's ({} for a hero without art).
static func rig_of(id: String, skin_art: String = "") -> Dictionary:
	if _rigs.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_rigs = j if j is Dictionary else {}
	return _rigs.get(id + "/" + skin_art, _rigs.get(id, {}))


func setup(id: String, skin_art: String = "") -> void:
	hero_id = id
	var def := HeroData.get_def(id)
	role = str(def.get("role", "striker"))
	faction = str(def.get("faction", "celestial"))
	_phase = float(hash(id) % 1000) * 0.01
	_m = rig_of(id, skin_art)
	var tex: Texture2D = load("res://" + str(_m.image)) if not _m.is_empty() and ResourceLoader.exists("res://" + str(_m.image)) else null
	if tex == null:
		_m = rig_of("uriela")
		tex = load("res://" + str(_m.image))
	painted = bool(_m.painted)
	_body = Node2D.new()
	_body.name = "Body"
	_body.scale = Vector2(BASE_SCALE, BASE_SCALE)
	add_child(_body)
	_mesh = MeshInstance2D.new()
	_mesh.texture = tex
	_mesh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mesh.mesh = _grid(1.0 if painted else -1.0)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mesh.material = _mat
	_body.add_child(_mesh)
	var sole := float(_m.sole)
	var fx := 1.0 if painted else -1.0
	var up := func(k: String) -> float: return (sole - float(_m[k])) * IMAGE.y
	_mat.set_shader_parameter("y_a", Vector4(up.call("chin"), up.call("shoulder"), up.call("waist"), up.call("hip")))
	_mat.set_shader_parameter("y_b", Vector4(up.call("knee"), (float(_m.x_head) - float(_m.x_sole)) * IMAGE.x * fx,
		(float(_m.x_hip) - float(_m.x_sole)) * IMAGE.x * fx, float(_m.half) * IMAGE.x))
	_mat.set_shader_parameter("painted", 1.0 if painted else 0.0)
	_mat.set_shader_parameter("flip", fx)
	_mat.set_shader_parameter("crown", up.call("top"))
	_mat.set_shader_parameter("wave_seed", _phase)
	var hc: Array = _m.get("hair", [0.4, 0.35, 0.4])
	_mat.set_shader_parameter("hair", Color(float(hc[0]), float(hc[1]), float(hc[2])))
	_mat.set_shader_parameter("px", Vector2.ONE / IMAGE)
	_push()


## The picture as a grid in rig pixels, soles at the origin, mirrored for a front painting.
func _grid(fx: float) -> ArrayMesh:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var foot := Vector2(float(_m.x_sole), float(_m.sole))
	for y in GRID.y + 1:
		for x in GRID.x + 1:
			var u := Vector2(float(x) / GRID.x, float(y) / GRID.y)
			uv.append(u)
			v.append((u - foot) * IMAGE * Vector2(fx, 1.0))
			if x < GRID.x and y < GRID.y:
				var i := y * (GRID.x + 1) + x
				ix.append_array([i, i + 1, i + GRID.x + 1, i + 1, i + GRID.x + 2, i + GRID.x + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	# Leaning and trailing carry her a little outside her rest box: keep the canvas from culling her early.
	m.custom_aabb = m.get_aabb().grow(260.0)
	return m


# ------------------------------------------------------------------ the gun's side

## The gun at her shoulder fires: her shoulders take the kick (rig px) and the muzzle lights that side.
func recoil(px: float, side: float, col: Color) -> void:
	_kick_v += Vector2(-side * 0.35, 1.0) * px * KICK_W
	_gun = 1.0
	_mat.set_shader_parameter("gun_side", side)
	_mat.set_shader_parameter("gun_light", col)


## The light on her outline: the field's own (the backdrop's sky).
func set_rim(col: Color) -> void:
	_mat.set_shader_parameter("rim", col)


## Her shoulder (where the gun floats beside it), in this node's parent space units, feet at the origin.
func shoulder(side: float) -> Vector2:
	var k := absf(_body.scale.y) * absf(scale.y)
	var sole := float(_m.sole)
	var s := (sole - float(_m.shoulder)) * IMAGE.y * (1.0 - 0.24 * _duck)
	var x := (float(_m.x_head) - float(_m.x_sole)) * IMAGE.x * (1.0 if painted else -1.0) * 0.8
	return Vector2(x + side * float(_m.half) * IMAGE.x * 2.05, -s * 0.93) * k + _kick * k


# ------------------------------------------------------------------ HeroSprite's calls

func set_facing(_dir: int) -> void:
	facing = 1


func set_echo(_on: bool) -> void:
	pass


func set_boss(_on: bool) -> void:
	pass


## Her own height (crown to soles) at the current scale, whatever wings or halo stand above it.
func get_height() -> float:
	return (float(_m.sole) - float(_m.top)) * IMAGE.y * absf(_body.scale.y) * absf(scale.y)


func attack_anim() -> String:
	return "attack_ranged"


func play_idle() -> void:
	pass


func play_attack(_target: Vector2) -> String:
	return "attack_ranged"


func play_ultimate(_target: Vector2 = Vector2.INF) -> String:
	_flap = 0.5
	return "ultimate"


func play_hit() -> void:
	_hit = 1.0
	_kick_v += Vector2(randf_range(-0.4, 0.4), 0.8) * 9.0 * KICK_W


func play_death() -> void:
	is_dead = true


func play_victory() -> void:
	_cheer = true
	ducking = false


func get_point(which: String) -> Vector2:
	var h := get_height()
	return to_global(Vector2(0, -h * (0.92 if which == "head" else 0.7)) / maxf(absf(scale.y), 0.001))


func two_tone(on: bool, dark: Color = Color("141517"), light: Color = Color("ff5c29"), cut: float = 0.45, strength: float = 1.0) -> void:
	_mat.set_shader_parameter("map_dark", dark)
	_mat.set_shader_parameter("map_mid", dark.lerp(light, 0.5))
	_mat.set_shader_parameter("map_light", light)
	_mat.set_shader_parameter("map_cut", cut if painted else 0.25)
	_mat.set_shader_parameter("map_hard", 1.0)
	_mat.set_shader_parameter("map_on", strength if on else 0.0)


func halftone(k: float, col: Color = Color("e9e8e2"), cell: float = 14.0, lift: float = 0.0) -> void:
	_mat.set_shader_parameter("halftone", k)
	_mat.set_shader_parameter("halftone_ink", col)
	_mat.set_shader_parameter("halftone_cell", cell)
	_mat.set_shader_parameter("halftone_lift", lift)


# ------------------------------------------------------------------ motion

func _process(delta: float) -> void:
	if _mat == null:
		return
	var dt := minf(delta, 0.05) * speed_scale
	if dt <= 0.0:
		return
	_t += dt
	var still := not Kit.motion_ok()
	_duck = lerpf(_duck, 1.0 if ducking or is_dead else 0.0, 1.0 - exp(-dt * 13.0))
	_slump = move_toward(_slump, 1.0 if is_dead else 0.0, dt * 2.2)
	_lean = lerpf(_lean, aim * 0.13 + _slump * 0.55, 1.0 - exp(-dt * 7.0))
	# The kick: an under-damped spring, in steps short enough for 30 fps.
	var n := ceili(dt * 240.0)
	for _i in n:
		var s := dt / n
		_kick_v += (-KICK_W * KICK_W * _kick - 2.0 * KICK_Z * KICK_W * _kick_v) * s
		_kick += _kick_v * s
	# Loose parts lag behind how she moves on the field (the camera's pan included).
	var at := global_position
	var vel := (at - _last) / maxf(dt, 0.001) if _last != Vector2.INF else Vector2.ZERO
	_last = at
	var k := maxf(absf(global_scale.y) * BASE_SCALE, 0.01)
	var want := (-vel * 0.045 / k).limit_length(70.0) + Vector2(-_lean * 120.0, -_kick.y * 0.6)
	_trail_v += ((want - _trail) * 90.0 - _trail_v * 9.0) * dt
	_trail += _trail_v * dt
	_flap = lerpf(_flap, 0.12 if _cheer else 0.0, 1.0 - exp(-dt * 3.0))
	_gun = maxf(0.0, _gun - dt * 11.0)
	_hit = maxf(0.0, _hit - dt * flash_decay)
	if still:
		_trail = Vector2.ZERO
	_push()


func _push() -> void:
	var b := sin(_t * 1.75 + _phase)
	_mat.set_shader_parameter("breath", Vector2(b, sin(_t * 0.6 + _phase)))
	_mat.set_shader_parameter("clock", _t + _phase)
	_mat.set_shader_parameter("duck", _duck)
	_mat.set_shader_parameter("lean", _lean)
	_mat.set_shader_parameter("kick", _kick)
	_mat.set_shader_parameter("trail", _trail)
	_mat.set_shader_parameter("flap", _flap + 0.035 * sin(_t * 1.75 + _phase - 0.7) + 0.0022 * _kick.y)
	_mat.set_shader_parameter("gun_flash", _gun)
	_mat.set_shader_parameter("flash", _hit * flash_peak)
	_mat.set_shader_parameter("flash_color", flash_color)
