extends Node2D
## The fight: one head versus you.

const DANGER_Y := 610.0
const PLAYER_Y := 665.0
const START_LIVES := 3

var def: HeadDef
var head: Head
var player: Player
var world: Node2D
var fx: Node2D
var camera: Camera2D
var hud: CanvasLayer

var state := "intro"
var lives := START_LIVES
var score := 0
var elapsed := 0.0
var shots_fired := 0
var shots_hit := 0

var bullets: Array[Dictionary] = []
var enemy_shots: Array[Dictionary] = []
var warnings: Array[Dictionary] = []
var laser := {}
var minis: Array[MiniHead] = []

var _trauma := 0.0
var _intro_t := 0.0
var _music_pitch := 1.0

var _name_label: Label
var _score_label: Label
var _message: Label
var _hp_bar: Control
var _lives_icons: Control
var _end_panel: PanelContainer
var _pause_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	def = Game.fight_def if Game.fight_def else Game.selected_head()
	camera = Camera2D.new()
	camera.position = Vector2(640, 360)
	add_child(camera)
	camera.make_current()

	world = Node2D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)

	head = Head.new()
	head.danger_y = DANGER_Y
	world.add_child(head)
	head.setup(def, self)
	head.position = Vector2(640, -head.world_size().y * 0.6)
	head.damaged.connect(_on_head_damaged)
	head.died.connect(_on_head_died)
	head.enraged.connect(_on_head_enraged)

	player = Player.new()
	player.position = Vector2(640, PLAYER_Y)
	player.controllable = false
	player.fired.connect(_on_player_fired)
	world.add_child(player)

	fx = Node2D.new()
	fx.name = "Fx"
	fx.draw.connect(_draw_fx)
	world.add_child(fx)

	_build_hud()
	Sfx.play_music()
	Sfx.set_music_pitch(1.0)
	_show_message("GET READY", UiTheme.CYAN, 1.3)
	Sfx.play("charge", 0.0, -6.0, 0.6)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	Sfx.set_music_pitch(1.0)
	if Game.bg_material:
		Game.bg_material.set_shader_parameter("danger", 0.0)
		Game.bg_material.set_shader_parameter("speed", 1.0)
	if Game.crt_material:
		Game.crt_material.set_shader_parameter("shake", 0.0)


func player_position() -> Vector2:
	return player.global_position if player else Vector2(640, PLAYER_Y)


# --- Main loop ---------------------------------------------------------------

func _process(delta: float) -> void:
	_update_shake(delta)
	if get_tree().paused:
		return
	match state:
		"intro":
			_intro_t += delta
			var k := clampf(_intro_t / 1.2, 0.0, 1.0)
			var top := head.bounds().position.y
			head.position.y = lerpf(-head.world_size().y * 0.6, top, 1.0 - pow(1.0 - k, 3.0))
			if k >= 1.0:
				state = "play"
				head.begin()
				player.controllable = true
				Sfx.play("roar", 0.05, -4.0)
				head.open_jaw(1.0, 0.6)
				add_trauma(0.4)
		"play":
			elapsed += delta
			_update_bullets(delta)
			_update_enemy_shots(delta)
			_update_warnings(delta)
			_update_laser(delta)
			_update_minis()
			_update_tension(delta)
			if head.bottom_y() >= DANGER_Y:
				_lose("It reached the bottom!")
		"over":
			_update_bullets(delta)
			_update_enemy_shots(delta)
	fx.queue_redraw()
	_hp_bar.queue_redraw()
	_lives_icons.queue_redraw()
	_score_label.text = "SCORE %06d" % score


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and state == "play":
		get_tree().paused = not get_tree().paused
		_pause_label.visible = get_tree().paused
		Sfx.play("blip")
	elif event.is_action_pressed("back"):
		_leave()
	elif state == "over" and _end_panel.visible and event.is_action_pressed("confirm"):
		_restart()


func _update_tension(delta: float) -> void:
	var hp_frac := float(head.hp) / float(head.max_hp)
	var closeness := clampf(inverse_lerp(DANGER_Y - 300.0, DANGER_Y, head.bottom_y()), 0.0, 1.0)
	var target_pitch := 1.0 + 0.1 * (1.0 - hp_frac) + (0.04 if head.is_enraged else 0.0)
	_music_pitch = lerpf(_music_pitch, target_pitch, delta * 2.0)
	Sfx.set_music_pitch(_music_pitch)
	if Game.bg_material:
		Game.bg_material.set_shader_parameter("danger", closeness * 0.8)
		Game.bg_material.set_shader_parameter("speed", 1.0 + (1.0 - hp_frac) * 1.5)


# --- Bullets and shots -------------------------------------------------------

func _on_player_fired(from: Vector2) -> void:
	if state != "play":
		return
	bullets.append({"pos": from, "vel": Vector2(0, -900)})
	shots_fired += 1
	Sfx.play("shoot", 0.08, -3.0)


func _update_bullets(delta: float) -> void:
	var i := bullets.size() - 1
	while i >= 0:
		var b: Dictionary = bullets[i]
		b.pos += b.vel * delta
		var remove: bool = b.pos.y < -30.0
		if not remove and state == "play":
			for m in minis:
				if is_instance_valid(m) and m.global_position.distance_to(b.pos) < m.radius:
					remove = true
					if m.hurt():
						_pop_mini(m, true)
					else:
						Sfx.play("hit", 0.2, -6.0, 1.5)
					break
			if not remove and (head.hit_test(b.pos) or head.hit_test(b.pos + Vector2(0, 14))):
				remove = true
				shots_hit += 1
				head.damage(1, b.pos)
		if remove:
			bullets.remove_at(i)
		i -= 1


func spawn_enemy_shot(from: Vector2, vel: Vector2, color: Color, radius: float) -> void:
	enemy_shots.append({"pos": from, "vel": vel, "color": color, "r": radius, "kind": "orb", "rot": 0.0, "spin": 0.0})


func _update_enemy_shots(delta: float) -> void:
	var i := enemy_shots.size() - 1
	while i >= 0:
		var s: Dictionary = enemy_shots[i]
		s.pos += s.vel * delta
		if s.kind == "rock":
			s.vel.y += 380.0 * delta
		s.rot += s.spin * delta
		var remove: bool = s.pos.y > 760.0 or s.pos.x < -40.0 or s.pos.x > 1320.0 or s.pos.y < -200.0
		if not remove and state == "play" and player.global_position.distance_to(s.pos) < s.r + Player.HIT_RADIUS:
			if player.invulnerable <= 0.0:
				remove = true
				burst(s.pos, s.color, 12)
				_player_hit()
		if remove:
			enemy_shots.remove_at(i)
		i -= 1


func start_rain(h: Head, count: int) -> void:
	for n in count:
		warnings.append({"x": randf_range(60.0, 1220.0), "t": 0.0, "delay": 0.7 + n * 0.18, "head": h})


func _update_warnings(delta: float) -> void:
	var i := warnings.size() - 1
	while i >= 0:
		var w: Dictionary = warnings[i]
		w.t += delta
		if w.t >= w.delay:
			var tex_size: Vector2 = head.tex_size
			var cell := tex_size / 6.0
			var region := Rect2(Vector2(randi() % 6, randi_range(1, 4)) * cell, cell)
			enemy_shots.append({"pos": Vector2(w.x, -30.0), "vel": Vector2(randf_range(-20, 20), 120.0),
				"color": head.def.shot_color, "r": 16.0, "kind": "rock", "region": region,
				"rot": randf() * TAU, "spin": randf_range(-5.0, 5.0)})
			warnings.remove_at(i)
		i -= 1


func start_laser(h: Head) -> void:
	if not laser.is_empty():
		return
	laser = {"t": 0.0, "charge": 0.9, "fire": 0.6}
	h.busy = 1.6
	h.open_jaw(0.6, 1.5)
	Sfx.play("charge")


func _update_laser(delta: float) -> void:
	if laser.is_empty():
		return
	var was_charging: bool = laser.t < laser.charge
	laser.t += delta
	if was_charging and laser.t >= laser.charge:
		Sfx.play("laser")
		add_trauma(0.35)
	if laser.t >= laser.charge and laser.t < laser.charge + laser.fire:
		for e in head.eye_globals():
			if absf(player.global_position.x - e.x) < 18.0 and player.global_position.y > e.y:
				_player_hit()
				break
	if laser.t >= laser.charge + laser.fire:
		laser = {}


func spawn_mini(h: Head, at: Vector2) -> void:
	var m := MiniHead.new()
	world.add_child(m)
	m.global_position = at
	m.setup(h, self)
	minis.append(m)


func _update_minis() -> void:
	var i := minis.size() - 1
	while i >= 0:
		var m := minis[i]
		if not is_instance_valid(m):
			minis.remove_at(i)
		elif m.global_position.distance_to(player.global_position) < m.radius + Player.HIT_RADIUS and player.invulnerable <= 0.0:
			_pop_mini(m, false)
			_player_hit()
		i -= 1


func _pop_mini(m: MiniHead, by_player: bool) -> void:
	burst(m.global_position, def.outline, 20)
	Sfx.play("pop", 0.2)
	if by_player:
		score += 50
	minis.erase(m)
	m.queue_free()


# --- Events ------------------------------------------------------------------

func _on_head_damaged(_h: Head, at: Vector2) -> void:
	score += 10
	burst(at, Color(1.0, 0.95, 0.6), 8, 260.0)
	var hp_frac := float(head.hp) / float(head.max_hp)
	Sfx.play("hit", 0.1, -2.0, 1.2 - hp_frac * 0.4)
	add_trauma(0.08)


func _on_head_enraged(_h: Head) -> void:
	_show_message("ENRAGED!", Color(1.0, 0.2, 0.3), 1.2)
	Sfx.play("roar")
	add_trauma(0.7)
	burst(head.global_position, Color(1.0, 0.2, 0.3), 50, 500.0)


func _on_head_died(_h: Head) -> void:
	state = "over"
	player.controllable = false
	laser = {}
	warnings.clear()
	for m in minis:
		if is_instance_valid(m):
			burst(m.global_position, def.outline, 10)
			m.queue_free()
	minis.clear()
	var shatter := Shatter.new()
	world.add_child(shatter)
	shatter.setup(head)
	burst(head.global_position, def.outline, 90, 700.0)
	burst(head.global_position, Color(1.0, 0.9, 0.5), 60, 400.0)
	head.visible = false
	head.active = false
	Sfx.play("explode")
	add_trauma(1.0)
	Engine.time_scale = 0.3
	get_tree().create_timer(0.8, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	var time_bonus := maxi(0, 3000 - int(elapsed * 20.0))
	var life_bonus := lives * 500
	score += 1000 + time_bonus + life_bonus
	var best := Game.submit_score(def.id, score) if def.id != "" else false
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	Sfx.play("win")
	_show_end(true, [
		"Head destroyed       +1000",
		"Time bonus           +%d" % time_bonus,
		"Lives bonus          +%d" % life_bonus,
		"Accuracy             %d%%" % _accuracy(),
	], best)


func _player_hit() -> void:
	if player.invulnerable > 0.0 or state != "play":
		return
	lives -= 1
	player.invulnerable = 1.8
	Sfx.play("hurt")
	Sfx.muffle_music(0.7)
	add_trauma(0.6)
	burst(player.global_position, UiTheme.CYAN, 30, 350.0)
	if lives <= 0:
		_lose("Out of lives!")


func _lose(reason: String) -> void:
	if state == "over":
		return
	state = "over"
	player.controllable = false
	player.visible = false
	player.set_process(false)
	burst(player.global_position, UiTheme.CYAN, 60, 500.0)
	burst(player.global_position, Color(1.0, 0.6, 0.2), 40, 300.0)
	Sfx.play("explode", 0.0, -3.0, 1.3)
	add_trauma(0.9)
	head.active = false
	# Tape-stop the music, and let the head laugh at you.
	var tw := create_tween()
	tw.tween_method(Sfx.set_music_pitch, _music_pitch, 0.3, 1.4)
	for n in 6:
		get_tree().create_timer(0.3 + n * 0.22).timeout.connect(_laugh)
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	Sfx.play("lose")
	if def.id != "":
		Game.submit_score(def.id, score)
	_show_end(false, [reason, "Head HP left        %d / %d" % [head.hp, head.max_hp], "Accuracy            %d%%" % _accuracy()], false)


func _laugh() -> void:
	if is_instance_valid(head):
		head.open_jaw(1.0, 0.1)
		Sfx.play("chomp", 0.1)


func _accuracy() -> int:
	return int(round(100.0 * shots_hit / maxf(1.0, shots_fired)))


func _restart() -> void:
	Game.start_fight(def, Game.return_screen)


func _leave() -> void:
	if Game.return_screen == "designer":
		Game.change_screen("designer", {"keep": true})
	else:
		Game.change_screen("menu")


# --- Juice -------------------------------------------------------------------

func add_trauma(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)


func _update_shake(delta: float) -> void:
	_trauma = maxf(0.0, _trauma - delta * 1.6)
	var s := _trauma * _trauma
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 22.0 * s
	if Game.crt_material:
		Game.crt_material.set_shader_parameter("shake", s)


func burst(at: Vector2, color: Color, amount := 20, speed := 320.0) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.7
	p.spread = 180.0
	p.direction = Vector2.UP
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 500)
	p.damping_min = 40.0
	p.damping_max = 120.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 5.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1))
	ramp.set_color(1, Color(color, 0.0))
	ramp.add_point(0.25, color)
	p.color_ramp = ramp
	world.add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2, false).timeout.connect(p.queue_free)


func _draw_fx() -> void:
	# Danger line: fades in as the head gets close.
	var close := clampf(inverse_lerp(DANGER_Y - 250.0, DANGER_Y, head.bottom_y()), 0.0, 1.0) if head.visible else 0.0
	var dash_col := Color(1.0, 0.15, 0.3, 0.15 + 0.6 * close * (0.6 + 0.4 * sin(elapsed * 12.0)))
	var x := 0.0
	while x < 1280.0:
		fx.draw_line(Vector2(x, DANGER_Y), Vector2(x + 24.0, DANGER_Y), dash_col, 2.0)
		x += 40.0
	for b in bullets:
		var p: Vector2 = b.pos
		fx.draw_line(p, p + Vector2(0, 16), Color(1.0, 0.9, 0.3, 0.3), 8.0)
		fx.draw_line(p, p + Vector2(0, 16), Color(1.0, 1.0, 0.8), 3.0)
	var tex := def.get_texture()
	for s in enemy_shots:
		var p: Vector2 = s.pos
		var c: Color = s.color
		if s.kind == "rock":
			var region: Rect2 = s.region
			var sz := Vector2(34, 34)
			fx.draw_set_transform(p, s.rot)
			fx.draw_rect(Rect2(-sz * 0.5 - Vector2(3, 3), sz + Vector2(6, 6)), Color(c, 0.5))
			fx.draw_texture_rect_region(tex, Rect2(-sz * 0.5, sz), region)
			fx.draw_set_transform(Vector2.ZERO)
		else:
			var r: float = s.r
			fx.draw_circle(p, r * 2.0, Color(c, 0.15))
			fx.draw_circle(p, r * 1.3, Color(c, 0.4))
			fx.draw_circle(p, r, c)
			fx.draw_circle(p, r * 0.5, Color(1, 1, 1, 0.9))
	for w in warnings:
		var a: float = 0.4 + 0.6 * absf(sin(w.t * 14.0))
		fx.draw_colored_polygon(PackedVector2Array([Vector2(w.x - 12, 8), Vector2(w.x + 12, 8), Vector2(w.x, 30)]), Color(1.0, 0.3, 0.2, a))
		fx.draw_line(Vector2(w.x, 30), Vector2(w.x, 720), Color(1.0, 0.3, 0.2, 0.08 * a), 24.0)
	if not laser.is_empty() and head.visible:
		var charging: bool = laser.t < laser.charge
		for e in head.eye_globals():
			if charging:
				var k: float = laser.t / laser.charge
				var flicker := 0.3 + 0.7 * absf(sin(laser.t * 40.0))
				fx.draw_line(e, Vector2(e.x, 720), Color(1.0, 0.1, 0.3, 0.35 * k * flicker), 2.0)
				fx.draw_circle(e, 4.0 + 14.0 * k, Color(1.0, 0.2, 0.4, 0.6))
				fx.draw_circle(e, 2.0 + 7.0 * k, Color(1, 1, 1, 0.9))
			else:
				var w := 30.0 + sin(laser.t * 60.0) * 4.0
				fx.draw_line(e, Vector2(e.x, 720), Color(1.0, 0.1, 0.3, 0.35), w * 1.6)
				fx.draw_line(e, Vector2(e.x, 720), Color(1.0, 0.2, 0.4, 0.8), w)
				fx.draw_line(e, Vector2(e.x, 720), Color(1.0, 0.95, 0.95), w * 0.35)
				fx.draw_circle(e, w * 0.7, Color(1, 1, 1))


# --- HUD ---------------------------------------------------------------------

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var root := Control.new()
	root.theme = Game.theme
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	_name_label = Label.new()
	_name_label.text = def.name.to_upper()
	_name_label.label_settings = UiTheme.neon(Game.title_font, 22, Color.WHITE, def.outline)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.position = Vector2(340, 6)
	_name_label.size = Vector2(600, 30)
	root.add_child(_name_label)

	_hp_bar = Control.new()
	_hp_bar.position = Vector2(340, 40)
	_hp_bar.size = Vector2(600, 16)
	_hp_bar.draw.connect(_draw_hp_bar)
	root.add_child(_hp_bar)

	_lives_icons = Control.new()
	_lives_icons.position = Vector2(20, 14)
	_lives_icons.size = Vector2(200, 40)
	_lives_icons.draw.connect(_draw_lives)
	root.add_child(_lives_icons)

	_score_label = Label.new()
	_score_label.label_settings = UiTheme.neon(Game.mono_font, 34, UiTheme.YELLOW, Color(1.0, 0.4, 0.0))
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.position = Vector2(960, 6)
	_score_label.size = Vector2(300, 40)
	root.add_child(_score_label)

	_message = Label.new()
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.size = Vector2(1280, 140)
	_message.position = Vector2(0, 250)
	_message.pivot_offset = Vector2(640, 70)
	_message.visible = false
	root.add_child(_message)

	_pause_label = Label.new()
	_pause_label.text = "PAUSED\n\nP to resume   ESC to quit"
	_pause_label.label_settings = UiTheme.neon(Game.title_font, 48, Color.WHITE, UiTheme.PINK)
	_pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_label.size = Vector2(1280, 300)
	_pause_label.position = Vector2(0, 240)
	_pause_label.visible = false
	root.add_child(_pause_label)

	_end_panel = PanelContainer.new()
	_end_panel.visible = false
	root.add_child(_end_panel)


func _draw_hp_bar() -> void:
	var r := Rect2(Vector2.ZERO, _hp_bar.size)
	_hp_bar.draw_rect(r.grow(3), Color(0, 0, 0, 0.6))
	var frac := float(head.hp) / float(head.max_hp)
	var segments := 40
	var w := r.size.x / segments
	var col := UiTheme.CYAN.lerp(Color(1.0, 0.15, 0.3), 1.0 - frac) if not head.is_enraged else Color(1.0, 0.15, 0.3)
	for i in segments:
		var filled := float(i) / segments < frac
		var seg := Rect2(Vector2(i * w + 1, 0), Vector2(w - 2, r.size.y))
		_hp_bar.draw_rect(seg, col if filled else Color(col, 0.12))
	_hp_bar.draw_rect(r.grow(3), Color(col, 0.6), false, 1.5)


func _draw_lives() -> void:
	for i in START_LIVES:
		var c := UiTheme.CYAN if i < lives else Color(0.3, 0.3, 0.4, 0.5)
		var o := Vector2(16 + i * 40, 16)
		var pts := PackedVector2Array([o + Vector2(0, -12), o + Vector2(14, 10), o + Vector2(0, 5), o + Vector2(-14, 10), o + Vector2(0, -12)])
		_lives_icons.draw_polyline(pts, c, 2.5, true)


func _show_message(text: String, color: Color, seconds: float) -> void:
	_message.text = text
	_message.label_settings = UiTheme.neon(Game.title_font, 84, Color.WHITE, color)
	_message.visible = true
	_message.scale = Vector2(2.2, 2.2)
	_message.modulate.a = 0.0
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_message, "scale", Vector2.ONE, 0.35)
	tw.parallel().tween_property(_message, "modulate:a", 1.0, 0.2)
	tw.tween_interval(seconds)
	tw.tween_property(_message, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func(): _message.visible = false)


func _show_end(won: bool, lines: Array, new_best: bool) -> void:
	for c in _end_panel.get_children():
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_end_panel.add_child(box)
	var title := Label.new()
	title.text = "YOU WIN!" if won else "YOU LOSE!"
	title.label_settings = UiTheme.neon(Game.title_font, 64, Color.WHITE, UiTheme.CYAN if won else Color(1.0, 0.2, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for line in lines:
		var l := Label.new()
		l.text = line
		l.add_theme_font_size_override("font_size", 28)
		box.add_child(l)
	var total := Label.new()
	total.text = "SCORE %d%s" % [score, "   NEW BEST!" if new_best else ("   best %d" % Game.best_score(def.id) if def.id != "" else "")]
	total.label_settings = UiTheme.neon(Game.mono_font, 40, UiTheme.YELLOW, Color(1.0, 0.4, 0.0))
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(total)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	var again := Button.new()
	again.text = "Fight again  [Enter]"
	again.pressed.connect(_restart)
	again.focus_mode = Control.FOCUS_NONE
	row.add_child(again)
	var back := Button.new()
	back.text = ("Back to designer" if Game.return_screen == "designer" else "Choose head") + "  [Esc]"
	back.pressed.connect(_leave)
	back.focus_mode = Control.FOCUS_NONE
	row.add_child(back)
	_end_panel.visible = true
	_end_panel.reset_size()
	await get_tree().process_frame
	_end_panel.position = (Vector2(1280, 720) - _end_panel.size) * 0.5
