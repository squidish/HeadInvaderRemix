class_name HeadMoves
extends RefCounted
## Movement patterns. Each one is a static function that moves the head a
## little every frame. Per-head scratch data lives in `h.mstate`.
## To add a movement: write a `_name(h, dt)` function, add it to STEPS, and
## add the name to HeadDef.MOVEMENTS.

const STEPS := {
	"march": "_march",
	"sine": "_sine",
	"teleport": "_teleport",
	"orbit": "_orbit",
	"dive": "_dive",
	"bounce": "_bounce",
}


static func step(h: Head, movement: String, dt: float) -> void:
	var fn: String = STEPS.get(movement, "_march")
	HeadMoves.new().call(fn, h, dt)


## Called when the head switches movement (start of fight, enraged).
static func reset(h: Head) -> void:
	h.mstate = {"t": 0.0, "base_y": h.position.y}


func _march(h: Head, dt: float) -> void:
	var b := h.bounds()
	h.position.x += h.dir * h.speed * dt
	if h.position.x >= b.end.x and h.dir > 0:
		_edge(h, b.end.x, 26.0)
	elif h.position.x <= b.position.x and h.dir < 0:
		_edge(h, b.position.x, 26.0)


func _sine(h: Head, dt: float) -> void:
	var b := h.bounds()
	h.mstate.t += dt
	h.mstate.base_y += 7.0 * dt
	h.position.x += h.dir * h.speed * dt
	if h.position.x >= b.end.x and h.dir > 0:
		_edge(h, b.end.x, 0.0)
		h.mstate.base_y += 16.0
	elif h.position.x <= b.position.x and h.dir < 0:
		_edge(h, b.position.x, 0.0)
		h.mstate.base_y += 16.0
	h.position.y = h.mstate.base_y + sin(h.mstate.t * 2.2) * 45.0


func _teleport(h: Head, dt: float) -> void:
	var b := h.bounds()
	h.mstate.t += dt
	var interval := clampf(260.0 / h.speed, 1.2, 4.0)
	h.position.y += h.speed * 0.12 * dt
	h.position.x += sin(h.mstate.t * 3.0) * 20.0 * dt
	var left: float = interval - h.mstate.t
	h.set_glitch(clampf(1.0 - left / 0.4, 0.0, 1.0) if left < 0.4 else 0.0)
	if h.mstate.t >= interval:
		h.mstate.t = 0.0
		var target := Vector2(
			randf_range(b.position.x, b.end.x),
			clampf(h.position.y + randf_range(-50.0, 70.0), b.position.y, b.end.y))
		h.teleport_to(target)


func _orbit(h: Head, dt: float) -> void:
	var b := h.bounds()
	if not h.mstate.has("centre"):
		h.mstate.centre = h.position + Vector2(0, 0)
		h.mstate.angle = 0.0
	var radius := minf(150.0, b.size.x * 0.25)
	h.mstate.t += dt
	h.mstate.angle += dt * h.speed / 110.0 * h.dir
	var centre: Vector2 = h.mstate.centre
	centre.y += 9.0 * dt
	centre.x = lerpf(b.position.x + radius, b.end.x - radius, 0.5 + 0.5 * sin(h.mstate.t * 0.35))
	h.mstate.centre = centre
	h.position = centre + Vector2(cos(h.mstate.angle), sin(h.mstate.angle) * 0.6) * radius
	h.position.x = clampf(h.position.x, b.position.x, b.end.x)
	h.face(1 if cos(h.mstate.angle + PI / 2.0) * h.dir > 0 else -1)


func _dive(h: Head, dt: float) -> void:
	var b := h.bounds()
	if not h.mstate.has("phase"):
		h.mstate.phase = "hover"
		h.mstate.home_y = h.position.y
	h.mstate.t += dt
	match h.mstate.phase:
		"hover":
			h.position.x += h.dir * h.speed * 0.8 * dt
			if h.position.x >= b.end.x:
				h.dir = -1
			elif h.position.x <= b.position.x:
				h.dir = 1
			h.face(h.dir)
			h.mstate.home_y += 5.0 * dt
			h.position.y = lerpf(h.position.y, h.mstate.home_y, 4.0 * dt)
			if h.mstate.t > clampf(300.0 / h.speed, 1.5, 4.0):
				h.mstate.phase = "dive"
				h.mstate.t = 0.0
				h.mstate.target_x = clampf(h.target_position().x, b.position.x, b.end.x)
				h.open_jaw(1.0, 0.5)
				Sfx.play("roar", 0.1, -8.0, 1.6)
		"dive":
			var k := minf(h.mstate.t / 0.55, 1.0)
			h.position.x = lerpf(h.position.x, h.mstate.target_x, 6.0 * dt)
			# Swoop down, but never so far that the swoop alone loses you the game.
			h.position.y = minf(h.mstate.home_y + sin(k * PI) * 190.0, maxf(h.mstate.home_y, b.end.y))
			if k >= 1.0:
				h.mstate.phase = "hover"
				h.mstate.t = 0.0
				h.mstate.home_y += 24.0


func _bounce(h: Head, dt: float) -> void:
	var b := h.bounds()
	if not h.mstate.has("vel"):
		h.mstate.vel = Vector2(h.dir, 0.7).normalized()
		h.mstate.floor = minf(b.position.y + 160.0, b.end.y)
	h.mstate.floor = minf(h.mstate.floor + 6.0 * dt, b.end.y + 200.0)
	var v: Vector2 = h.mstate.vel
	h.position += v * h.speed * 1.3 * dt
	if h.position.x > b.end.x:
		v.x = -absf(v.x)
		Sfx.play("blip", 0.2, -10.0)
	elif h.position.x < b.position.x:
		v.x = absf(v.x)
		Sfx.play("blip", 0.2, -10.0)
	if h.position.y < b.position.y:
		v.y = absf(v.y)
	elif h.position.y > h.mstate.floor:
		v.y = -absf(v.y)
	h.mstate.vel = v
	h.face(1 if v.x > 0 else -1)


func _edge(h: Head, x: float, drop: float) -> void:
	h.position.x = x
	h.dir = -h.dir
	h.face(h.dir)
	h.position.y += drop
	h.speed += 8.0
	h.open_jaw(0.5, 0.15)
