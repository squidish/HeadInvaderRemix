extends Node
## Plays the game by itself: every head is fought by a simple bot, then the
## designer makes, saves and fights a new head. Run it with:
##   godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
## Optional: -- --shots=DIR saves screenshots (needs a real renderer, not --headless).

var main: Node
var shots_dir := ""
var failures: Array[String] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
			DirAccess.make_dir_recursive_absolute(shots_dir)
	if shots_dir != "":
		# Skip drawing frames we don't save (needs --fixed-fps; remove if the
		# game ever uses GPU particles).
		RenderingServer.render_loop_enabled = false
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	_run.call_deferred()


func _run() -> void:
	await _frames(30)
	await _shot("menu")
	print("Heads found: ", Game.heads.size())
	_check(Game.heads.size() >= 3, "expected at least 3 built-in heads")
	for i in Game.heads.size():
		Game.selected_index = i
		var def := Game.selected_head()
		if def.user_made:
			continue
		var result := await _fight(def, 90.0)
		print("  %-22s -> %s" % [def.name, result])
	await _designer_test()
	Input.action_release("fire")
	print("FAILURES: ", failures.size())
	for f in failures:
		print("  - ", f)
	get_tree().quit(1 if failures.size() > 0 else 0)


func _fight(def: HeadDef, max_seconds: float) -> String:
	Game.start_fight(def, "menu")
	await _frames(5)
	var screen: Node = main.get_node("Screen").get_child(0)
	_check(screen.has_method("player_position"), "game screen did not open for " + def.name)
	var t := 0.0
	var shot_taken := false
	var enraged_shot := false
	Input.action_press("fire")
	while t < max_seconds and screen.state != "over":
		# Bot: chase the head, but dodge shots that are close.
		var px: float = screen.player.position.x
		var hx: float = screen.head.position.x
		var go := signf(hx - px) if absf(hx - px) > 20.0 else 0.0
		for s in screen.enemy_shots:
			if s.pos.y > 520.0 and absf(s.pos.x - px) < 50.0:
				go = 1.0 if s.pos.x < px else -1.0
		Input.action_release("move_left")
		Input.action_release("move_right")
		if go < 0.0:
			Input.action_press("move_left")
		elif go > 0.0:
			Input.action_press("move_right")
		await get_tree().process_frame
		t += get_process_delta_time()
		if not shot_taken and t > 3.0:
			shot_taken = true
			await _shot("fight_" + def.id)
		if not enraged_shot and screen.head.is_enraged:
			enraged_shot = true
			await _frames(20)
			await _shot("enraged_" + def.id)
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("fire")
	var outcome: String = "timeout"
	if screen.state == "over":
		outcome = "WIN" if screen.head.hp <= 0 else "lose"
	var summary := "%s  score=%d hp=%d/%d lives=%d t=%.1fs" % [outcome, screen.score, screen.head.hp, screen.head.max_hp, screen.lives, t]
	await _frames(150)
	await _shot("end_" + def.id)
	return summary


func _designer_test() -> void:
	# Clear out leftovers from an earlier, interrupted run.
	for h in Game.heads.duplicate():
		if h.user_made and h.name == "Smoke Test Head":
			Game.delete_user_head(h)
	Game.change_screen("designer", {"new": true})
	await _frames(10)
	var d: Node = main.get_node("Screen").get_child(0)
	# Make a test picture: a face-ish blob on a flat background.
	var img := Image.create(300, 360, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.6, 0.3))
	for y in 360:
		for x in 300:
			if Vector2(x - 150, (y - 180) * 0.8).length() < 120:
				img.set_pixel(x, y, Color(0.95, 0.7, 0.5))
	for e in [Vector2(110, 150), Vector2(190, 150)]:
		for y in range(-12, 12):
			for x in range(-12, 12):
				if Vector2(x, y).length() < 12:
					img.set_pixelv(Vector2i(e) + Vector2i(x, y), Color(0.1, 0.1, 0.1))
	var path := OS.get_user_data_dir().path_join("smoke_face.png")
	img.save_png(path)
	d.load_image_file(path)
	await _frames(5)
	d._remove_bg()
	await _frames(5)
	var cleaned: Image = d.def.get_image()
	_check(cleaned.get_pixel(2, cleaned.get_height() / 2).a < 0.1 or cleaned.get_width() < 300, "background removal did nothing")
	d.def.jaw = Rect2(0.3, 0.62, 0.4, 0.25)
	d.def.eyes = [Vector2(0.33, 0.36), Vector2(0.67, 0.36)] as Array[Vector2]
	d.def.movement = "bounce"
	d.def.attack = "laser"
	d.def.name = "Smoke Test Head"
	d._changed()
	await _frames(20)
	await _shot("designer")
	d._save()
	await _frames(5)
	var found: HeadDef = null
	for h in Game.heads:
		if h.name == "Smoke Test Head":
			found = h
	_check(found != null, "saved head not found in library")
	if found:
		print("Saved head: ", found.json_path)
		var result := await _fight(found, 40.0)
		print("  %-22s -> %s" % [found.name, result])
		Game.delete_user_head(found)
		for h in Game.heads:
			_check(h.name != "Smoke Test Head", "delete failed")
	Game.change_screen("menu")
	await _frames(10)


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		push_error("CHECK FAILED: " + msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	if shots_dir == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shots_dir.path_join(shot_name + ".png"))
	RenderingServer.render_loop_enabled = false
