class_name HeadAttacks
extends RefCounted
## Attacks. Each is a static function fired when the head's attack timer runs
## out; it talks to the game screen to spawn shots, lasers or minions.
## To add an attack: write a `_name(h)` function, add it to ATTACKS and
## COOLDOWNS, and add the name to HeadDef.ATTACKS.

const ATTACKS := {
	"spit": "_spit",
	"spray": "_spray",
	"laser": "_laser",
	"minis": "_minis",
	"rain": "_rain",
}
## Seconds between attacks at attack_rate 1.0.
const COOLDOWNS := {
	"none": 999.0,
	"spit": 1.5,
	"spray": 2.6,
	"laser": 4.2,
	"minis": 4.5,
	"rain": 3.2,
}


static func cooldown(attack: String, rate: float) -> float:
	return float(COOLDOWNS.get(attack, 2.0)) / maxf(rate, 0.05) * randf_range(0.8, 1.2)


static func fire(h: Head, attack: String) -> void:
	if h.game == null or not ATTACKS.has(attack):
		return
	HeadAttacks.new().call(ATTACKS[attack], h)


func _spit(h: Head) -> void:
	h.open_jaw(1.0, 0.25)
	Sfx.play("spit", 0.15)
	var from := h.mouth_global()
	var aim := (h.target_position() - from).normalized()
	h.game.spawn_enemy_shot(from, aim * 280.0, h.def.shot_color, 10.0)


func _spray(h: Head) -> void:
	h.open_jaw(1.0, 0.4)
	Sfx.play("spit", 0.1, 2.0, 0.7)
	var from := h.mouth_global()
	var aim := (h.target_position() - from).angle()
	for i in 5:
		var a := aim + deg_to_rad(-34.0 + 17.0 * i)
		h.game.spawn_enemy_shot(from, Vector2.from_angle(a) * 220.0, h.def.shot_color, 9.0)


func _laser(h: Head) -> void:
	h.game.start_laser(h)


func _minis(h: Head) -> void:
	h.open_jaw(1.0, 0.5)
	Sfx.play("pop", 0.1, 0.0, 0.6)
	var from := h.mouth_global()
	for i in 2:
		h.game.spawn_mini(h, from + Vector2(-20.0 + 40.0 * i, 0.0))


func _rain(h: Head) -> void:
	h.shake(0.6)
	Sfx.play("rumble", 0.1)
	h.game.start_rain(h, 6)
