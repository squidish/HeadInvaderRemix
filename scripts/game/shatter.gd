class_name Shatter
extends Node2D
## Breaks a head into a grid of picture shards that fly apart and fall.

const GRID := 8
const LIFE := 2.2

var _pieces: Array[Dictionary] = []
var _t := 0.0


func setup(head: Head) -> void:
	var tex := head.def.get_texture()
	var img := head.def.get_image()
	var size := head.tex_size
	var cell := size / GRID
	var centre := head.global_position
	for gy in GRID:
		for gx in GRID:
			var region := Rect2(Vector2(gx, gy) * cell, cell)
			if img:
				var c := Vector2i(region.get_center())
				c = c.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)
				if img.get_pixelv(c).a < 0.3:
					continue
			var s := Sprite2D.new()
			s.texture = tex
			s.region_enabled = true
			s.region_rect = region
			s.material = head.upper.material.duplicate()
			s.material.set_shader_parameter("use_hole", false)
			s.material.set_shader_parameter("flash", 0.6)
			var local := region.get_center() - size * 0.5
			s.global_position = head.puppet.to_global(local)
			s.scale = head.puppet.scale
			s.rotation = head.puppet.global_rotation
			add_child(s)
			var out := (s.global_position - centre).normalized()
			_pieces.append({
				"node": s,
				"vel": out * randf_range(150.0, 480.0) + Vector2(0, -randf_range(100.0, 300.0)),
				"spin": randf_range(-8.0, 8.0),
			})


func _process(delta: float) -> void:
	_t += delta
	for p in _pieces:
		var s: Sprite2D = p.node
		p.vel.y += 700.0 * delta
		s.position += p.vel * delta
		s.rotation += p.spin * delta
		s.material.set_shader_parameter("flash", maxf(0.0, 0.6 - _t * 1.5))
		s.material.set_shader_parameter("alpha_mult", clampf((LIFE - _t) / 0.6, 0.0, 1.0))
	if _t > LIFE:
		queue_free()
