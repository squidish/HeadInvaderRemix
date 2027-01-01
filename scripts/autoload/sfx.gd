extends Node
## Music player plus a tiny sfxr-style synth: every sound effect is generated
## from a few numbers when the game starts, so there are no sound files to
## manage. Tweak the recipes in _build_sounds() to change how things sound.

const RATE := 22050
const MUSIC_PATH := "res://assets/music/city_lights_rushing_by.ogg"

var music: AudioStreamPlayer
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _sounds := {}
var _music_bus := -1
var _lowpass_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in 20:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	add_child(music)
	var stream = load(MUSIC_PATH)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	music.stream = stream
	music.volume_db = -6.0
	_build_sounds()


func _process(delta: float) -> void:
	if _lowpass_timer > 0.0:
		_lowpass_timer -= delta
		if _lowpass_timer <= 0.0:
			AudioServer.set_bus_effect_enabled(_music_bus, 0, false)


func play_music() -> void:
	if music.stream and not music.playing:
		music.play()


## Bends the music's speed and pitch: 1.0 is normal, higher is more frantic.
func set_music_pitch(p: float) -> void:
	music.pitch_scale = clampf(p, 0.05, 4.0)


## Briefly muffles the music, like your ears ringing after a hit.
func muffle_music(seconds: float) -> void:
	AudioServer.set_bus_effect_enabled(_music_bus, 0, true)
	_lowpass_timer = seconds


func play(sound: String, pitch_jitter := 0.0, volume_db := 0.0, pitch := 1.0) -> void:
	if not _sounds.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _sounds[sound]
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.05, pitch + randf_range(-pitch_jitter, pitch_jitter))
	p.play()


func _setup_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	_music_bus = AudioServer.get_bus_index("Music")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 600.0
	AudioServer.add_bus_effect(_music_bus, lp, 0)
	AudioServer.set_bus_effect_enabled(_music_bus, 0, false)
	var sfx_bus := AudioServer.get_bus_index("SFX")
	AudioServer.set_bus_volume_db(sfx_bus, -4.0)


# --- The synth ---------------------------------------------------------------

func _build_sounds() -> void:
	_sounds["shoot"] = _synth({"dur": 0.11, "f0": 1100.0, "f1": 260.0, "wave": "square", "vol": 0.22, "duty": 0.3})
	_sounds["hit"] = _synth({"dur": 0.09, "f0": 320.0, "f1": 90.0, "wave": "square", "noise": 0.5, "vol": 0.3})
	_sounds["hurt"] = _synth({"dur": 0.5, "f0": 420.0, "f1": 50.0, "wave": "saw", "noise": 0.35, "vol": 0.45, "vib_hz": 30.0, "vib": 0.08})
	_sounds["explode"] = _synth({"dur": 1.4, "f0": 90.0, "f1": 30.0, "wave": "noise", "vol": 0.7, "lowpass": 0.08, "decay": 2.2})
	_sounds["pop"] = _synth({"dur": 0.12, "f0": 900.0, "f1": 180.0, "wave": "sine", "noise": 0.2, "vol": 0.4})
	_sounds["roar"] = _synth({"dur": 0.9, "f0": 200.0, "f1": 60.0, "wave": "saw", "noise": 0.3, "vol": 0.5, "vib_hz": 16.0, "vib": 0.15, "decay": 0.8})
	_sounds["chomp"] = _synth({"dur": 0.07, "f0": 170.0, "f1": 80.0, "wave": "square", "vol": 0.25})
	_sounds["spit"] = _synth({"dur": 0.14, "f0": 420.0, "f1": 980.0, "wave": "sine", "noise": 0.45, "vol": 0.35, "lowpass": 0.4})
	_sounds["charge"] = _synth({"dur": 0.8, "f0": 180.0, "f1": 1300.0, "wave": "sine", "vol": 0.3, "vib_hz": 24.0, "vib": 0.04, "decay": 0.0, "attack": 0.6})
	_sounds["laser"] = _synth({"dur": 0.55, "f0": 110.0, "f1": 95.0, "wave": "saw", "noise": 0.15, "vol": 0.4, "vib_hz": 55.0, "vib": 0.2, "decay": 0.6})
	_sounds["teleport"] = _synth({"dur": 0.28, "f0": 1600.0, "f1": 180.0, "wave": "sine", "vol": 0.3, "vib_hz": 40.0, "vib": 0.25})
	_sounds["rumble"] = _synth({"dur": 0.5, "f0": 60.0, "f1": 40.0, "wave": "noise", "vol": 0.45, "lowpass": 0.05})
	_sounds["blip"] = _synth({"dur": 0.05, "f0": 700.0, "f1": 700.0, "wave": "square", "vol": 0.18, "decay": 0.3})
	_sounds["select"] = _seq([[660.0, 0.06], [990.0, 0.1]], "square", 0.2)
	_sounds["win"] = _seq([[523.0, 0.12], [659.0, 0.12], [784.0, 0.12], [1047.0, 0.4]], "square", 0.22)
	_sounds["lose"] = _seq([[392.0, 0.2], [330.0, 0.2], [262.0, 0.2], [196.0, 0.6]], "saw", 0.25)


func _synth(o: Dictionary) -> AudioStreamWAV:
	var dur: float = o.get("dur", 0.2)
	var n := int(dur * RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	_render_into(samples, 0, n, o)
	return _to_wav(samples)


func _seq(notes: Array, wave: String, vol: float) -> AudioStreamWAV:
	var total := 0.0
	for note in notes:
		total += note[1]
	var samples := PackedFloat32Array()
	samples.resize(int(total * RATE))
	var start := 0
	for note in notes:
		var n := int(note[1] * RATE)
		_render_into(samples, start, n, {"f0": note[0], "f1": note[0], "wave": wave, "vol": vol, "decay": 0.6, "duty": 0.25})
		start += n
	return _to_wav(samples)


func _render_into(out: PackedFloat32Array, start: int, n: int, o: Dictionary) -> void:
	var f0: float = o.get("f0", 440.0)
	var f1: float = o.get("f1", f0)
	var wave: String = o.get("wave", "square")
	var vol: float = o.get("vol", 0.3)
	var noise_mix: float = o.get("noise", 0.0)
	var vib_hz: float = o.get("vib_hz", 0.0)
	var vib: float = o.get("vib", 0.0)
	var duty: float = o.get("duty", 0.5)
	var decay: float = o.get("decay", 1.0)
	var attack: float = o.get("attack", 0.01)
	var lowpass: float = o.get("lowpass", 1.0)
	var phase := 0.0
	var lp := 0.0
	var noise_val := 0.0
	var noise_phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(f0, f1, t)
		if vib_hz > 0.0:
			f *= 1.0 + vib * sin(TAU * vib_hz * float(i) / RATE)
		phase = fmod(phase + f / RATE, 1.0)
		# Noise is sample-and-hold at the current pitch, which sounds crunchier.
		noise_phase += f * 8.0 / RATE
		if noise_phase >= 1.0:
			noise_phase = fmod(noise_phase, 1.0)
			noise_val = randf_range(-1.0, 1.0)
		var s := 0.0
		match wave:
			"square":
				s = 1.0 if phase < duty else -1.0
			"saw":
				s = phase * 2.0 - 1.0
			"sine":
				s = sin(TAU * phase)
			"noise":
				s = noise_val
		s = lerpf(s, noise_val, noise_mix)
		lp += (s - lp) * lowpass
		var env := minf(1.0, t / maxf(attack, 0.0001)) * pow(1.0 - t, decay)
		out[start + i] = lp * env * vol


func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav
