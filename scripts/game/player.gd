class_name Player
extends Node2D
## The player's neon ship. Drawn with code, so there's no sprite to make.

signal fired(from: Vector2)

const SPEED := 460.0
const ACCEL := 3200.0
const FIRE_COOLDOWN := 0.2
const HIT_RADIUS := 14.0

var velocity := 0.0
var invulnerable := 0.0
var controllable := true
var _cooldown := 0.0
var _t := 0.0
var _gun := 0


func _process(delta: float) -> void:
	_t += delta
	invulnerable = maxf(0.0, invulnerable - delta)
	_cooldown -= delta
	var want := 0.0
	if controllable:
		want = Input.get_axis("move_left", "move_right") * SPEED
	velocity = move_toward(velocity, want, ACCEL * delta)
	position.x = clampf(position.x + velocity * delta, 40.0, 1240.0)
	if position.x <= 40.0 or position.x >= 1240.0:
		velocity = 0.0
	rotation = velocity / SPEED * 0.18
	if controllable and Input.is_action_pressed("fire") and _cooldown <= 0.0:
		_cooldown = FIRE_COOLDOWN
		_gun = 1 - _gun
		fired.emit(global_position + Vector2(-9.0 if _gun == 0 else 9.0, -18.0).rotated(rotation))
	visible = invulnerable <= 0.0 or fmod(_t, 0.12) < 0.07
	queue_redraw()


func _draw() -> void:
	var body := PackedVector2Array([
		Vector2(0, -26), Vector2(10, -6), Vector2(30, 8), Vector2(30, 14),
		Vector2(10, 10), Vector2(6, 16), Vector2(-6, 16), Vector2(-10, 10),
		Vector2(-30, 14), Vector2(-30, 8), Vector2(-10, -6),
	])
	# Thruster flame.
	var flame := 10.0 + sin(_t * 50.0) * 4.0 + absf(velocity) / SPEED * 4.0
	draw_colored_polygon(PackedVector2Array([Vector2(-5, 16), Vector2(5, 16), Vector2(0, 16 + flame)]), Color(1.0, 0.55, 0.1, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(-2.5, 16), Vector2(2.5, 16), Vector2(0, 16 + flame * 0.6)]), Color(1, 1, 0.7))
	draw_colored_polygon(body, Color(0.03, 0.0, 0.1))
	var closed := body.duplicate()
	closed.append(body[0])
	draw_polyline(closed, Color(0.0, 0.94, 1.0, 0.25), 7.0, true)
	draw_polyline(closed, Color(0.0, 0.94, 1.0), 2.5, true)
	draw_circle(Vector2(0, -6), 4.0, Color(1.0, 0.17, 0.84))
