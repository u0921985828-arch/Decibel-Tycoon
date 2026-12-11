extends Node
## Efectos de sonido sintetizados en código: no hay ficheros de audio.
## Cada sonido es una onda corta de 16 bits generada una vez al arrancar.
## Si el dispositivo no tiene salida de audio, Godot cae al driver dummy y
## los play() no hacen nada: el juego sigue funcionando igual.

const RATE := 22050
const POOL := 4
const POOL_3D := 3

var enabled: bool = true
var _players: Array[AudioStreamPlayer] = []
var _players_3d: Array[AudioStreamPlayer3D] = []
var _streams: Dictionary = {}
var _next: int = 0
var _next_3d: int = 0


func _ready() -> void:
	add_to_group("sfx")
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for i in POOL_3D:
		var p3 := AudioStreamPlayer3D.new()
		add_child(p3)
		_players_3d.append(p3)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	# generar la pista cuesta unas décimas de segundo: tras el primer frame
	_start_music.call_deferred()
	_streams = {
		"click": _tone(0.09, [[880.0, 440.0]], 0.5, 0.35, 0.0),
		"crank": _tone(0.05, [[1400.0, 900.0]], 0.7, 0.25, 0.6),
		"craft": _tone(0.07, [[620.0, 620.0]], 0.8, 0.2, 0.0),
		"buy": _tone(0.22, [[660.0, 660.0], [990.0, 990.0]], 0.9, 0.3, 0.0),
		"reform": _tone(0.32, [[120.0, 60.0]], 0.9, 0.5, 0.2),
		"build": _tone(0.5, [[523.0, 523.0], [659.0, 659.0], [784.0, 784.0]], 0.6, 0.3, 0.0),
		"error": _tone(0.14, [[220.0, 180.0]], 1.2, 0.25, 0.0),
		"arrival": _tone(0.1, [[500.0, 700.0], [700.0, 900.0]], 0.5, 0.3, 0.0),
	}


func play(sound_name: String) -> void:
	if not enabled or not _streams.has(sound_name):
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _streams[sound_name]
	var vol: float = GameState.settings["volume"]
	p.volume_db = linear_to_db(maxf(vol, 0.0001)) - 6.0
	p.play()


## Igual que play(), pero desde un punto del mundo (la dinamo, el desguace,
## la línea...): PENDIENTE.md A.4 pedía que estos puestos sonaran desde
## donde están en vez de siempre pegados a la cámara.
func play_at(sound_name: String, pos: Vector3) -> void:
	if not enabled or not _streams.has(sound_name):
		return
	var p := _players_3d[_next_3d]
	_next_3d = (_next_3d + 1) % POOL_3D
	p.stream = _streams[sound_name]
	var vol: float = GameState.settings["volume"]
	p.volume_db = linear_to_db(maxf(vol, 0.0001)) - 6.0
	p.global_position = pos
	p.play()


## Un tono con envolvente exponencial. `chord` es una lista de [f_ini, f_fin]
## que suenan en secuencia, repartiendo la duración a partes iguales.
## `noise` mezcla ruido blanco (0 = tono puro, 1 = solo ruido).
func _tone(dur: float, chord: Array, decay: float, vol: float, noise: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var seg := n / float(chord.size())
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for i in n:
		var idx := mini(int(i / seg), chord.size() - 1)
		var local := (i - idx * seg) / seg
		var f: float = lerpf(chord[idx][0], chord[idx][1], local)
		phase += TAU * f / RATE
		var t := float(i) / n
		var env := exp(-decay * t * 6.0) * minf(1.0, float(i) / 40.0)
		var s := sin(phase) * (1.0 - noise) + rng.randf_range(-1.0, 1.0) * noise
		var v := clampf(s * env * vol, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


## ---------------- música de fondo (sintetizada, bucle de 20 s) ----------------

const MUSIC_RATE := 11025
var _music: AudioStreamPlayer


func _start_music() -> void:
	await get_tree().process_frame
	_music.stream = _build_music()
	apply_music_volume()
	if enabled:
		_music.play()


func apply_music_volume() -> void:
	var v: float = float(GameState.settings.get("music", 0.5))
	_music.volume_db = linear_to_db(maxf(v, 0.0001)) - 12.0
	_music.stream_paused = v <= 0.001


func _hz(semi_from_a4: float) -> float:
	return 440.0 * pow(2.0, semi_from_a4 / 12.0)


## Am7 – Fmaj7 – Cmaj7 – G6: pad lento, bajo y arpegio suave. Empieza y acaba
## en silencio para que el bucle no tenga corte.
func _build_music() -> AudioStreamWAV:
	var chords := [
		{"bass": -24.0, "notes": [-12.0, -9.0, -5.0, -2.0]},   # A C E G
		{"bass": -28.0, "notes": [-16.0, -12.0, -9.0, -5.0]},  # F A C E
		{"bass": -33.0 + 9.0, "notes": [-9.0, -5.0, -2.0, 2.0]}, # C E G B
		{"bass": -26.0, "notes": [-14.0, -10.0, -7.0, -5.0]},  # G B D E
	]
	var chord_len := 5.0
	var n := int(chord_len * chords.size() * MUSIC_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for ci in chords.size():
		var ch: Dictionary = chords[ci]
		var c0 := int(ci * chord_len * MUSIC_RATE)
		var cn := int(chord_len * MUSIC_RATE)
		var phases: Array = []
		for k in 4:
			phases.append(0.0)
		var ph_bass := 0.0
		var arp := [0, 2, 1, 3, 2, 1, 3, 2]
		var step := int(0.625 * MUSIC_RATE)
		for i in cn:
			var t := float(i) / MUSIC_RATE
			var env := minf(1.0, t / 1.4) * minf(1.0, (chord_len - t) / 1.4)
			var v := 0.0
			for k in 4:
				var f := _hz(ch["notes"][k])
				phases[k] += TAU * f / MUSIC_RATE
				v += (sin(phases[k]) + 0.28 * sin(phases[k] * 2.0 + 0.5) + 0.12 * sin(phases[k] * 3.0)) * 0.11
			v *= env
			ph_bass += TAU * _hz(ch["bass"]) / MUSIC_RATE
			v += sin(ph_bass) * 0.26 * env
			# arpegio: nota corta cada 0,625 s
			var ai := i / step
			var at := float(i - ai * step) / MUSIC_RATE
			var af := _hz(ch["notes"][arp[ai % arp.size()]] + 12.0)
			v += sin(TAU * af * at) * exp(-5.0 * at) * 0.13 * minf(1.0, at * 400.0)
			data.encode_s16((c0 + i) * 2, int(clampf(v * 0.8, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MUSIC_RATE
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w
