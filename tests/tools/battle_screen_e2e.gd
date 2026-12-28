extends SceneTree
## End-to-end check of the core-loop screens through the real main scene (headless):
##   tools/gd --headless --path . -s tests/tools/battle_screen_e2e.gd -- --fresh
## Runs: campaign Fight -> battle at 1x to the result panel -> Next Stage -> Skip -> Retry ->
## leave mid-fight; then manual ultimates on a replay at 4x. Checks that every battle reports
## to Game.complete_stage exactly once and ends on a result panel. Exit code 1 on failure.

var _fails: Array[String] = []
var _cutins := 0
var _cutin_skipped := false
var _game: Node
var _ui: Node


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		printerr("E2E: timed out")
		quit(2))
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://src/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	_game = root.get_node("Game")
	_ui = root.get_node("UI")
	_game.set_setting("battle_speed", 1)
	_game.set_setting("auto_ultimates", true)

	# Campaign -> Fight on the current stage, watched to the end at 1x.
	_ui.go("campaign", {"intro": false})
	await create_timer(0.5).timeout
	var idx: int = _game.cleared_count()
	var before := _results()
	_ui.current.call("_fight", idx)
	await process_frame
	_check(_ui.current_name == "battle", "Fight did not open the battle")
	await _wait_result(_ui.current, "1x stage %d" % idx)
	_check(_results() - before == 1, "1x battle reported %d results" % (_results() - before))
	_check(_cutins > 0, "a heroine's ultimate played its cut-in at 1x")

	# Next Stage, then Skip.
	var won: bool = bool(_ui.current.get("_sim").outcome().victory)
	if won and idx + 1 < _game.stages().size():
		_ui.current.call("_on_result_action", "next")
		await process_frame
		_check(_ui.current_name == "battle" or _ui.current_name == "campaign", "Next did not navigate")
	if _ui.current_name == "battle":
		before = _results()
		await create_timer(1.5).timeout
		_ui.current.call("_skip")
		await _wait_result(_ui.current, "skip")
		_check(_results() - before == 1, "skipped battle reported %d results" % (_results() - before))
		# Retry, then leave mid-fight: one defeat.
		_ui.current.call("_on_result_action", "retry")
		await process_frame
		before = _results()
		await create_timer(2.0).timeout
		_ui.go("home")
		await create_timer(0.3).timeout
		_check(_results() - before == 1, "leaving mid-fight reported %d results" % (_results() - before))

	await _by_hand()

	# The Champion: Retreat after a few seconds keeps the damage dealt and returns to the Front.
	_game.model.state.campaign.cleared = maxi(int(_game.model.state.campaign.cleared), WarRules.UNLOCK_CLEARED)
	if str(_game.war().side) == "":
		_game.war_choose_side("heaven")
	_ui.go("battle", {"mode": "champion"})
	await create_timer(4.0).timeout
	if _ui.current_name == "battle":
		var dmg0 := int((_game.war().champion as Dictionary).get("damage", 0))
		_ui.current.call("_ask_retreat")
		await process_frame
		var yes := _find_text(root, "Retreat")
		_check(yes != null, "the retreat question for the Champion")
		if yes:
			yes.pressed.emit()
		await create_timer(0.5).timeout
		_check(int((_game.war().champion as Dictionary).get("damage", 0)) > dmg0, "a Champion retreat keeps the damage dealt")
		_check(_ui.current_name == "front", "a Champion retreat returns to the Front (got %s)" % _ui.current_name)
	else:
		_check(false, "the Champion fight did not open")

	# Manual ultimates at 4x on the first stage: tap every ready portrait.
	_game.set_setting("battle_speed", 4)
	_game.set_setting("auto_ultimates", false)
	before = _results()
	_ui.go("battle", {"stage_index": 0})
	await _wait_result(_ui.current, "manual 4x", true)
	_check(_results() - before == 1, "manual battle reported %d results" % (_results() - before))
	_check(_cutin_skipped, "a tap skipped a cut-in and the fight went on")
	_game.set_setting("auto_ultimates", true)
	_game.set_setting("battle_speed", 1)

	for f in _fails:
		printerr("E2E FAIL ", f)
	print("E2E: %d failures" % _fails.size())
	quit(1 if _fails.size() > 0 else 0)


## The gun in the player's hands: a finger down on a foe fires, letting go is cover and a reload, left
## alone she fights on by herself; a tap on another heroine's card takes hers. The fight still ends once.
func _by_hand() -> void:
	var before := _results()
	_ui.go("battle", {})
	await create_timer(2.0).timeout
	var scr: Node = _ui.current
	if _ui.current_name != "battle" or str(scr.get("_phase")) != "fight":
		_check(false, "the by-hand fight did not start")
		return
	var sim: BattleSim = scr.get("_sim")
	var line: Node = scr.get("_line")
	var foe := ""
	for u: Dictionary in sim.units:
		if u.side == "enemy" and u.alive and foe == "":
			foe = str(u.uid)
	_check(sim.gunner() == "", "a fight starts on auto")
	var at: Vector2 = line.call("weak_point", foe)
	_finger(scr, at, true)
	await create_timer(0.7).timeout
	var her := sim.gunner()
	_check(her != "", "a finger on the field takes a gun")
	if her != "":
		_check(int(sim.unit(her).ammo) < int(BattleSim.weapon(str(sim.unit(her).role)).rounds) or int(sim.unit(her).reload) > 0, "holding fires rounds")
		_check(not sim.in_cover(her), "out of cover while firing")
		var was: Vector2 = line.get("sight").get("at")
		var mm := InputEventMouseMotion.new()
		mm.position = at + Vector2(60, 0)
		mm.relative = Vector2(60, 0)
		scr.call("_gui_input", mm)
		_check((line.get("sight").get("at") as Vector2).x > was.x + 40.0, "a drag moves the sight")
		_finger(scr, at + Vector2(60, 0), false)
		await create_timer(0.35).timeout
		_check(sim.in_cover(her) or sim.gunner() == "", "letting go is cover")
		await create_timer(2.2).timeout
		_check(sim.gunner() == "" or str(scr.get("_phase")) != "fight", "left alone she goes back to auto")
	for uid: String in scr.get("_portraits"):
		if str(scr.get("_phase")) == "fight" and uid != her and bool(sim.unit(uid).alive) and int(scr.get("_views")[uid].get("energy")) < 1000:
			scr.call("_on_portrait", uid)
			_check(sim.gunner() == uid, "a tap on her card takes her gun")
			break
	if str(scr.get("_phase")) == "fight":
		scr.call("_skip")
	await _wait_result(scr, "by hand")
	_check(sim.gunner() == "", "the gun is put down at the end")
	_check(_results() - before == 1, "by-hand battle reported %d results" % (_results() - before))


func _finger(scr: Node, at: Vector2, down: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	mb.position = at
	scr.call("_gui_input", mb)


func _find_text(from: Node, text: String) -> Button:
	for n in from.find_children("*", "Button", true, false):
		if (n as Button).text == text and (n as Button).is_visible_in_tree():
			return n as Button
	return null


func _results() -> int:
	return int(_game.counter("battles_won")) + int(_game.counter("battles_lost"))


func _wait_result(scr: Node, label: String, tap_ultimates: bool = false) -> void:
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(scr) and str(scr.get("_phase")) != "result":
		await create_timer(0.1).timeout
		# A heroine's cut-in on the overlay: counted; in the by-hand run a tap skips it (its contact
		# must still land, or the fight would hang and never reach the result).
		if is_instance_valid(scr):
			for c in scr.get("_overlay").get_children():
				if c.has_method("contact_time") and not c.has_meta("e2e_seen"):
					c.set_meta("e2e_seen", true)
					_cutins += 1
					if tap_ultimates:
						c.call("skip")
						_cutin_skipped = true
		if tap_ultimates and is_instance_valid(scr):
			var views: Dictionary = scr.get("_views")
			for uid: String in scr.get("_portraits"):
				var v: Node = views[uid]
				if int(v.get("energy")) >= 1000 and not v.get("dead"):
					scr.call("_on_portrait", uid)
		if Time.get_ticks_msec() - t0 > 120000:
			_check(false, "%s: no result after 120 s" % label)
			return
	if not is_instance_valid(scr):
		_check(false, "%s: screen freed before the result" % label)
		return
	await create_timer(0.3).timeout
	var panel := false
	for c in scr.get("_overlay").get_children():
		if c.has_method("show_victory"):
			panel = true
	var out: Dictionary = scr.get("_sim").outcome()
	print("E2E %s: victory=%s battle=%d ms real=%d ms" % [label, out.victory, out.duration_ms, Time.get_ticks_msec() - t0])
	_check(panel, "%s: no result panel" % label)


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails.append(msg)
