class_name MiniHead
extends Node2D
## A little copy of the boss that wobbles down toward the player.

var hp := 2
var radius := 22.0
var vel := Vector2(0, 120)
var game: Node
var _t := 0.0
var _flash := 0.0
var _sprite: Sprite2D


func setup(head: Head, game_screen: Node) -> void:
	game = game_screen
	_sprite = Sprite2D.new()
	_sprite.texture = head.def.get_texture()
	_sprite.material = head.upper.material.duplicate()
	_sprite.material.set_shader_parameter("use_hole", false)
	_sprite.material.set_shader_parameter("outline_px", clampf(2.0 / (52.0 / head.tex_size.y), 1.0, 20.0))
	_sprite.scale = Vector2.ONE * 52.0 / head.tex_size.y
	add_child(_sprite)
	radius = 52.0 * 0.42
	vel = Vector2(randf_range(-90.0, 90.0), randf_range(-160.0, -60.0))
	_t = randf() * 10.0


func _process(delta: float) -> void:
	_t += delta
	var target: Vector2 = game.player_position() if game else global_position + Vector2(0, 100)
	var want := Vector2(clampf(target.x - global_position.x, -1.0, 1.0) * 120.0 + sin(_t * 4.0) * 80.0, 150.0)
	vel = vel.lerp(want, minf(1.0, delta * 1.5))
	position += vel * delta
	rotation = sin(_t * 6.0) * 0.3
	_sprite.scale.y = absf(_sprite.scale.x) * (1.0 + sin(_t * 12.0) * 0.08)
	_flash = maxf(0.0, _flash - delta * 8.0)
	_sprite.material.set_shader_parameter("flash", _flash)
	if position.y > 780.0:
		queue_free()


func hurt() -> bool:
	hp -= 1
	_flash = 1.0
	return hp <= 0
