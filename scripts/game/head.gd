class_name Head
extends Node2D
## A head, built as a cut-out puppet from one picture: the picture is split
## into an upper piece and a hinged jaw (using the jaw rectangle from its
## HeadDef), with optional googly eyes drawn on top. Movement and attacks come
## from HeadMoves / HeadAttacks.

signal damaged(head: Head, at: Vector2)
signal died(head: Head)
signal enraged(head: Head)

const HEAD_SHADER := preload("res://shaders/head.gdshader")
const MOUTH_SHADER := preload("res://shaders/mouth.gdshader")

var def: HeadDef
var game: Node = null
var preview := false
var active := false

var max_hp := 40
var hp := 40
var speed := 100.0
var dir := 1
var movement := "march"
var attack := "none"
var attack_rate := 1.0
var is_enraged := false
var busy := 0.0
var mstate := {}
var danger_y := 600.0

var tex_size := Vector2.ONE
var base_scale := 1.0
var polygons: Array[PackedVector2Array] = []

var puppet: Node2D
var upper: Sprite2D
var jaw: Sprite2D
var mouth: Sprite2D
var eyes: Node2D
var _materials: Array[ShaderMaterial] = []

var _jaw_rect := Rect2()
var _hinge := Vector2.ZERO
var _jaw_open := 0.0
var _jaw_target := 0.0
var _jaw_hold := 0.0
var _talk_timer := 1.0
var _face := 1.0
var _face_vis := 1.0
var _squash := Vector2.ONE
var _recoil := 0.0
var _flash := 0.0
var _shake := 0.0
var _t := 0.0
var _attack_timer := 2.0
var _last_pos := Vector2.ZERO
var _pupils: Array[Vector2] = []
var _pupil_vel: Array[Vector2] = []
var _mouth_glow := 0.0


func setup(head_def: HeadDef, game_screen: Node = null, is_preview := false) -> void:
	def = head_def
	game = game_screen
	preview = is_preview
	var tex := def.get_texture()
	if tex == null:
		push_error("Head has no picture: " + def.name)
		return
	tex_size = Vector2(tex.get_size())
	base_scale = def.height / tex_size.y
	max_hp = def.hp
	hp = max_hp
	speed = def.speed
	movement = def.movement
	attack = def.attack
	attack_rate = def.attack_rate
	_build_puppet(tex)
	if not preview:
		_build_polygons()
	_last_pos = position


func _build_puppet(tex: Texture2D) -> void:
	puppet = Node2D.new()
	puppet.name = "Puppet"
	add_child(puppet)

	_jaw_rect = Rect2(def.jaw.position * tex_size, def.jaw.size * tex_size)
	match def.hinge:
		"left":
			_hinge = _jaw_rect.position
		"right":
			_hinge = Vector2(_jaw_rect.end.x, _jaw_rect.position.y)
		_:
			_hinge = Vector2(_jaw_rect.get_center().x, _jaw_rect.position.y)

	# The dark inside of the mouth sits behind the face, cut to the jaw's shape.
	mouth = Sprite2D.new()
	mouth.name = "Mouth"
	mouth.texture = tex
	mouth.centered = false
	mouth.region_enabled = true
	mouth.region_rect = _jaw_rect
	mouth.position = _jaw_rect.position - tex_size * 0.5
	var mm := ShaderMaterial.new()
	mm.shader = MOUTH_SHADER
	mm.set_shader_parameter("glow_color", def.shot_color)
	mm.set_shader_parameter("region", Vector4(def.jaw.position.x, def.jaw.position.y, def.jaw.size.x, def.jaw.size.y))
	mouth.material = mm
	puppet.add_child(mouth)

	upper = Sprite2D.new()
	upper.name = "Upper"
	upper.texture = tex
	upper.material = _make_material(true)
	puppet.add_child(upper)

	jaw = Sprite2D.new()
	jaw.name = "Jaw"
	jaw.texture = tex
	jaw.centered = false
	jaw.region_enabled = true
	jaw.region_rect = _jaw_rect
	jaw.offset = _jaw_rect.position - _hinge
	jaw.position = _hinge - tex_size * 0.5
	jaw.material = _make_material(false)
	puppet.add_child(jaw)

	eyes = Node2D.new()
	eyes.name = "Eyes"
	eyes.draw.connect(_draw_eyes)
	puppet.add_child(eyes)
	for e in def.eyes:
		_pupils.append(Vector2.ZERO)
		_pupil_vel.append(Vector2.ZERO)
	_apply_puppet_transform()


func _make_material(with_hole: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HEAD_SHADER
	m.set_shader_parameter("tint", def.tint)
	m.set_shader_parameter("outline_color", def.outline)
	# Keep the outline about 3 screen pixels thick whatever the picture size.
	m.set_shader_parameter("outline_px", clampf(3.0 / base_scale, 1.0, 12.0))
	m.set_shader_parameter("use_hole", with_hole)
	m.set_shader_parameter("hole", Vector4(def.jaw.position.x, def.jaw.position.y, def.jaw.size.x, def.jaw.size.y))
	_materials.append(m)
	return m


func _build_polygons() -> void:
	polygons.clear()
	var img := def.get_image()
	if img == null:
		return
	var bm := BitMap.new()
	bm.create_from_image_alpha(img, 0.5)
	var polys := bm.opaque_to_polygons(Rect2i(Vector2i.ZERO, img.get_size()), 2.0)
	var half := tex_size * 0.5
	for p in polys:
		var shifted := PackedVector2Array()
		for v in p:
			shifted.append(v - half)
		polygons.append(shifted)
	if polygons.is_empty():
		polygons.append(PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]))


# --- Per frame ---------------------------------------------------------------

func _process(delta: float) -> void:
	if def == null or puppet == null:
		return
	_t += delta
	if active and not preview:
		if busy > 0.0:
			busy -= delta
		else:
			HeadMoves.step(self, movement, delta)
		_attack_timer -= delta
		if _attack_timer <= 0.0 and busy <= 0.0:
			_attack_timer = HeadAttacks.cooldown(attack, attack_rate)
			if attack != "none":
				HeadAttacks.fire(self, attack)
	_animate(delta)
	_last_pos = position


func _animate(delta: float) -> void:
	# Jaw: open toward the target, hold, then close. Idle heads "talk".
	if _jaw_hold > 0.0:
		_jaw_hold -= delta
	else:
		_jaw_target = 0.0
		_talk_timer -= delta
		if _talk_timer <= 0.0:
			_talk_timer = randf_range(0.8, 2.5)
			open_jaw(randf_range(0.2, 0.5), randf_range(0.08, 0.2))
	_jaw_open = lerpf(_jaw_open, _jaw_target, minf(1.0, delta * 18.0))

	_flash = maxf(0.0, _flash - delta * 12.0)
	_squash = _squash.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
	_recoil = lerpf(_recoil, 0.0, minf(1.0, delta * 10.0))
	_shake = maxf(0.0, _shake - delta)
	_mouth_glow = maxf(0.0, _mouth_glow - delta * 1.5)
	_face_vis = lerpf(_face_vis, _face, minf(1.0, delta * 14.0))
	for m in _materials:
		m.set_shader_parameter("flash", _flash)
	_apply_puppet_transform()
	_update_pupils(delta)
	eyes.queue_redraw()
	var mm := mouth.material as ShaderMaterial
	mm.set_shader_parameter("glow", 0.3 + _mouth_glow * 0.7)


func _apply_puppet_transform() -> void:
	var breathe := 1.0 + sin(_t * 2.3) * 0.015
	var flip := _face_vis if absf(_face_vis) > 0.05 else 0.05
	puppet.scale = Vector2(base_scale * flip, base_scale * breathe) * _squash
	puppet.rotation = sin(_t * 1.7) * 0.05 + (position.x - _last_pos.x) * 0.004
	var jitter := Vector2.ZERO
	if _shake > 0.0:
		jitter = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 6.0 * minf(_shake * 3.0, 1.0)
	puppet.position = Vector2(0.0, _recoil) + jitter
	var open := _jaw_open
	match def.hinge:
		"left":
			jaw.rotation = open * 0.45
			jaw.position = _hinge - tex_size * 0.5 + Vector2(0, open * _jaw_rect.size.y * 0.1)
		"right":
			jaw.rotation = -open * 0.45
			jaw.position = _hinge - tex_size * 0.5 + Vector2(0, open * _jaw_rect.size.y * 0.1)
		_:
			jaw.rotation = 0.0
			jaw.position = _hinge - tex_size * 0.5 + Vector2(0, open * _jaw_rect.size.y * 0.4)


func _update_pupils(delta: float) -> void:
	if def.eye_style == "none" or def.eyes.is_empty():
		return
	var r := def.eye_size * tex_size.x
	var target_local := eyes.to_local(target_position())
	var head_vel := (position - _last_pos) / maxf(delta, 0.0001)
	for i in def.eyes.size():
		var centre := def.eyes[i] * tex_size - tex_size * 0.5
		var want := (target_local - centre)
		var limit := r * (0.45 if def.eye_style == "googly" else 0.5)
		want = want.normalized() * minf(want.length(), limit)
		# Springy pupils that lag behind when the head moves.
		var accel := (want - _pupils[i]) * 160.0 - _pupil_vel[i] * 9.0
		accel -= Vector2(head_vel.x * signf(puppet.scale.x), head_vel.y) / maxf(base_scale, 0.05) * 6.0
		_pupil_vel[i] += accel * delta
		_pupils[i] += _pupil_vel[i] * delta
		_pupils[i] = _pupils[i].limit_length(limit)


func _draw_eyes() -> void:
	if def.eye_style == "none":
		return
	var r := def.eye_size * tex_size.x
	for i in def.eyes.size():
		var c := def.eyes[i] * tex_size - tex_size * 0.5
		var p := c + _pupils[i]
		if def.eye_style == "googly":
			var white := Color(1.0, 0.82, 0.85) if is_enraged else Color.WHITE
			eyes.draw_circle(c, r, white)
			eyes.draw_arc(c, r, 0, TAU, 32, Color(0.05, 0.0, 0.1), maxf(r * 0.12, 1.5))
			eyes.draw_circle(p, r * (0.42 if not is_enraged else 0.3), Color(0.05, 0.0, 0.08))
			eyes.draw_circle(p + Vector2(-r, -r) * 0.12, r * 0.1, Color.WHITE)
		else:
			var pr := r * (0.35 if not is_enraged else 0.25)
			eyes.draw_circle(p, pr, Color(0.05, 0.0, 0.08))
			eyes.draw_circle(p + Vector2(-pr, -pr) * 0.35, pr * 0.3, Color(1, 1, 1, 0.9))
			if is_enraged:
				eyes.draw_circle(p, pr * 0.45, Color(1.0, 0.1, 0.2))


# --- Used by movements, attacks and the game screen -------------------------

## Rectangle the head's centre is kept inside.
func bounds() -> Rect2:
	var half := world_size() * 0.5
	var left := half.x * 0.8 + 10.0
	var right := 1280.0 - half.x * 0.8 - 10.0
	var top := 66.0 + half.y * 0.85
	var bottom := maxf(top, danger_y - half.y - 30.0)
	return Rect2(left, top, maxf(right - left, 1.0), bottom - top)


func world_size() -> Vector2:
	return tex_size * base_scale


func bottom_y() -> float:
	return position.y + world_size().y * 0.42


func face(d: int) -> void:
	_face = 1.0 if d >= 0 else -1.0


func open_jaw(amount: float, hold: float) -> void:
	_jaw_target = maxf(_jaw_target, amount)
	_jaw_hold = maxf(_jaw_hold, hold)
	_mouth_glow = maxf(_mouth_glow, amount)


func shake(seconds: float) -> void:
	_shake = maxf(_shake, seconds)


func set_glitch(v: float) -> void:
	for m in _materials:
		m.set_shader_parameter("glitch", v)


func teleport_to(target: Vector2) -> void:
	if game:
		game.burst(global_position, def.outline, 30)
	Sfx.play("teleport", 0.1)
	position = target
	_last_pos = target
	set_glitch(0.0)
	_squash = Vector2(0.6, 1.5)
	if game:
		game.burst(global_position, def.outline, 30)


func target_position() -> Vector2:
	if game and game.has_method("player_position"):
		return game.player_position()
	return get_global_mouse_position()


func mouth_global() -> Vector2:
	return puppet.to_global(_jaw_rect.get_center() - tex_size * 0.5)


func eye_globals() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for e in def.eyes:
		out.append(puppet.to_global(e * tex_size - tex_size * 0.5))
	if out.is_empty():
		out.append(puppet.to_global(Vector2(0, -tex_size.y * 0.1)))
	return out


func hit_test(global_point: Vector2) -> bool:
	if hp <= 0:
		return false
	var p := puppet.to_local(global_point)
	for poly in polygons:
		if Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false


func damage(amount: int, at: Vector2) -> void:
	if hp <= 0:
		return
	hp -= amount
	_flash = 0.55
	_squash = Vector2(1.08, 0.92)
	_recoil = -8.0
	position.y -= 1.0
	damaged.emit(self, at)
	if hp <= 0:
		died.emit(self)
	elif not is_enraged and hp <= max_hp / 2:
		enrage()


func enrage() -> void:
	is_enraged = true
	if def.enraged_movement != "":
		movement = def.enraged_movement
	if def.enraged_attack != "":
		attack = def.enraged_attack
	speed *= def.enraged_speed_mult
	attack_rate *= def.enraged_rate_mult
	HeadMoves.reset(self)
	_attack_timer = 1.2
	var red := def.tint.lerp(Color(1.0, 0.55, 0.55), 0.6)
	for m in _materials:
		m.set_shader_parameter("tint", red)
		m.set_shader_parameter("outline_color", Color(1.0, 0.15, 0.3))
	(mouth.material as ShaderMaterial).set_shader_parameter("glow_color", Color(1.0, 0.1, 0.3))
	open_jaw(1.0, 0.9)
	shake(0.9)
	enraged.emit(self)


func begin(start_delay := 1.5) -> void:
	active = true
	HeadMoves.reset(self)
	_attack_timer = start_delay + randf_range(0.0, 0.8)
