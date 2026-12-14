extends RefCounted
## Sons gerados por código, para o protótipo não depender de arquivos de áudio.
## Para trocar por um som de verdade, coloque um arquivo em res://assets/sons/<nome>.ogg (ou .wav/.mp3)
## com o mesmo nome da função (ex.: scream.ogg). O jogo usa o arquivo no lugar do som gerado.
## Lembre de anotar a licença em CREDITOS.md.

const RATE := 22050
const SOUND_DIR := "res://assets/sons/"

static var _cache: Dictionary = {}


## Devolve o som pelo nome: arquivo em assets/sons se existir, senão o gerado por código.
static func get_sound(sound_name: String) -> AudioStream:
	if _cache.has(sound_name):
		return _cache[sound_name]
	var stream: AudioStream = null
	for ext in ["ogg", "wav", "mp3"]:
		var path: String = SOUND_DIR + sound_name + "." + ext
		if ResourceLoader.exists(path):
			stream = load(path)
			break
	if stream == null:
		var script: GDScript = load("res://scripts/sfx.gd")
		stream = script.call(sound_name)
	_cache[sound_name] = stream
	return stream


static func scream() -> AudioStreamWAV:
	# Grito: ruído + serra descendo de 900 Hz a 260 Hz com tremido.
	var dur := 1.1
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / dur
		var freq: float = lerp(900.0, 260.0, k) * (1.0 + 0.08 * sin(t * TAU * 11.0))
		phase += freq / RATE
		var saw := 2.0 * (phase - floorf(phase)) - 1.0
		var noise := randf_range(-1.0, 1.0)
		var env := minf(t / 0.03, 1.0) * pow(1.0 - k, 1.4)
		data[i] = (saw * 0.55 + noise * 0.45) * env
	return _to_wav(data, false)


static func heartbeat() -> AudioStreamWAV:
	# Tum-tum grave, em loop de 0,85 s.
	var dur := 0.85
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for start in [0.0, 0.2]:
			var tt: float = t - start
			if tt >= 0.0 and tt < 0.14:
				v += sin(tt * TAU * 52.0) * exp(-tt * 28.0)
		data[i] = v * 0.9
	return _to_wav(data, true)


static func step() -> AudioStreamWAV:
	# Passo: estalo curto de ruído abafado.
	var dur := 0.09
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		last = lerp(last, randf_range(-1.0, 1.0), 0.25) # filtro passa-baixa simples
		data[i] = last * exp(-t * 45.0) * 0.9
	return _to_wav(data, false)


static func drone() -> AudioStreamWAV:
	# Ambiente: zumbido grave de prédio velho, em loop de 4 s.
	var dur := 4.0
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		last = lerp(last, randf_range(-1.0, 1.0), 0.02)
		var hum := sin(t * TAU * 50.0) * 0.25 + sin(t * TAU * 100.0) * 0.08
		data[i] = (hum + last * 1.4) * 0.35
	return _to_wav(data, true)


static func pickup() -> AudioStreamWAV:
	# Fusível encaixando: dois bipes curtos subindo.
	var dur := 0.25
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 660.0 if t < 0.11 else 990.0
		data[i] = sin(t * TAU * f) * 0.4 * (1.0 - fmod(t, 0.125) / 0.125)
	return _to_wav(data, false)


static func creak() -> AudioStreamWAV:
	# Rangido de metal/madeira: tom grave que desliza, com aspereza.
	var dur := 2.2
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var phase := 0.0
	var base := randf_range(70.0, 140.0)
	for i in n:
		var t := float(i) / RATE
		var k := t / dur
		var f := base * (1.0 + 0.35 * sin(k * PI * 1.3)) * (1.0 + 0.04 * sin(t * TAU * 23.0))
		phase += f / RATE
		var x := phase - floorf(phase)
		var v := (2.0 * x - 1.0) * 0.5 + sin(phase * TAU * 2.01) * 0.3
		v += randf_range(-1.0, 1.0) * 0.15 * (1.0 + sin(t * TAU * 37.0))
		var env := sin(k * PI) * (0.6 + 0.4 * sin(t * TAU * 3.0))
		data[i] = v * env * 0.55
	return _to_wav(data, false)


static func knock() -> AudioStreamWAV:
	# Três batidas abafadas numa porta distante.
	var dur := 1.6
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var hits := [0.0, 0.32, 0.64]
	if randf() < 0.4:
		hits = [0.0, 0.18, 0.75, 0.93]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for h in hits:
			var tt: float = t - h
			if tt >= 0.0 and tt < 0.25:
				v += (sin(tt * TAU * 95.0) * 0.8 + randf_range(-1.0, 1.0) * 0.3) * exp(-tt * 30.0)
		data[i] = v * 0.8
	return _to_wav(data, false)


static func drip() -> AudioStreamWAV:
	# Gota caindo: "plic" curto subindo de tom.
	var dur := 0.35
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += (900.0 + 2200.0 * minf(t / 0.05, 1.0)) / RATE
		data[i] = sin(phase * TAU) * exp(-t * 22.0) * 0.5
	return _to_wav(data, false)


static func slam() -> AudioStreamWAV:
	# Porta batendo longe: impacto grave com cauda.
	var dur := 1.4
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		last = lerp(last, randf_range(-1.0, 1.0), 0.08)
		var boom := sin(t * TAU * (55.0 - 20.0 * t)) * exp(-t * 5.0)
		data[i] = (boom * 0.9 + last * 2.0 * exp(-t * 7.0)) * 0.8
	return _to_wav(data, false)


static func whisper() -> AudioStreamWAV:
	# Sussurro sem palavras: ruído filtrado em "sílabas".
	var dur := 1.8
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var hp := 0.0
	var prev := 0.0
	var syl := randf_range(5.0, 8.0)
	for i in n:
		var t := float(i) / RATE
		var x := randf_range(-1.0, 1.0)
		hp = 0.85 * (hp + x - prev) # passa-alta: som de "s" e "ch"
		prev = x
		var env := maxf(sin(t * TAU * syl * 0.5), 0.0) * sin(t / dur * PI)
		data[i] = hp * env * 0.35
	return _to_wav(data, false)


static func breath() -> AudioStreamWAV:
	# Respiração arrastada do monstro, em loop de 3 s.
	var dur := 3.0
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerp(lp, randf_range(-1.0, 1.0), 0.18)
		phase += 48.0 / RATE
		var cyc := fmod(t, 1.5) / 1.5
		var env := pow(sin(cyc * PI), 2.0) * (1.0 if cyc < 0.5 else 0.7)
		var rasp := 0.6 + 0.4 * sin(phase * TAU)
		data[i] = lp * env * rasp * 1.6
	return _to_wav(data, true)


static func skitter() -> AudioStreamWAV:
	# Estalos rápidos, como unhas/juntas batendo no chão.
	var dur := 0.5
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var clicks: Array[float] = []
	for k in 6:
		clicks.append(randf_range(0.0, 0.45))
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for c in clicks:
			var tt: float = t - c
			if tt >= 0.0 and tt < 0.02:
				v += randf_range(-1.0, 1.0) * exp(-tt * 300.0)
		data[i] = v * 0.7
	return _to_wav(data, false)


static func chase_loop() -> AudioStreamWAV:
	# Música de perseguição: pulso grave e duas notas dissonantes, loop de 2 s.
	var dur := 2.0
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in n:
		var t := float(i) / RATE
		var beat := fmod(t, 0.5)
		var pulse := sin(t * TAU * 41.0) * exp(-beat * 9.0)
		var dis := (sin(t * TAU * 220.0) + sin(t * TAU * 233.08)) * 0.08 * (0.6 + 0.4 * sin(t * TAU * 0.5))
		var hiss := randf_range(-1.0, 1.0) * 0.03
		data[i] = (pulse * 0.8 + dis + hiss) * 0.8
	return _to_wav(data, true)


static func telefone() -> AudioStreamWAV:
	# Telefone antigo tocando ao longe: cinco toques de duas notas, bem abafado.
	var dur := 6.0
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in n:
		var t := float(i) / RATE
		var cycle := fmod(t, 1.2)
		var v := 0.0
		if cycle < 0.8 and t < 5.8:
			var warble := 1.0 if fmod(cycle, 0.08) < 0.04 else 0.0
			var f := 480.0 + 160.0 * warble
			v = (sin(t * TAU * f) + 0.5 * sin(t * TAU * f * 2.0)) * 0.25
		data[i] = v
	return _to_wav(data, false)


static func elevador() -> AudioStreamWAV:
	# Elevador subindo: motor grave, cabos rangendo e um "ding" no fim.
	var dur := 5.5
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.6) * minf(1.0, (dur - 0.6 - t) / 0.8)
		env = maxf(env, 0.0)
		low = low * 0.97 + randf_range(-1.0, 1.0) * 0.03
		var v := (sin(t * TAU * 52.0) * 0.35 + sin(t * TAU * 104.0 + sin(t * 3.0)) * 0.15 + low * 2.0) * env
		if t > dur - 0.55:
			var tt := t - (dur - 0.55)
			v += sin(tt * TAU * 1320.0) * exp(-tt * 5.0) * 0.45
		data[i] = v * 0.6
	return _to_wav(data, false)


static func ding() -> AudioStreamWAV:
	# "Ding" de elevador chegando: sino curto com harmônico, vai sumindo.
	var dur := 1.4
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := sin(t * TAU * 1175.0) * 0.5 + sin(t * TAU * 2350.0) * 0.18 + sin(t * TAU * 1760.0) * 0.12
		data[i] = v * exp(-t * 3.2) * 0.7
	return _to_wav(data, false)


static func vidro() -> AudioStreamWAV:
	# Garrafa quebrando: estalo forte e cacos tilintando (vários tons agudos curtos).
	var dur := 1.1
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var pings := []
	for k in 14:
		pings.append([r.randf_range(0.0, 0.7), r.randf_range(2500.0, 6500.0), r.randf_range(0.15, 0.4)])
	for i in n:
		var t := float(i) / RATE
		var v := r.randf_range(-1.0, 1.0) * exp(-t * 30.0) * 0.9 # estalo
		for p in pings:
			var dt: float = t - p[0]
			if dt > 0.0:
				v += sin(dt * TAU * p[1]) * exp(-dt * 25.0) * p[2]
		data[i] = v * 0.6
	return _to_wav(data, false)


static func raspar() -> AudioStreamWAV:
	# Corpo se espremendo numa fresta: roupa raspando no reboco.
	var dur := 1.4
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, r.randf_range(-1.0, 1.0), 0.12)
		data[i] = lp * (0.5 + 0.5 * sin(t * TAU * 2.2)) * sin(PI * t / dur) * 0.8
	return _to_wav(data, false)


static func choque() -> AudioStreamWAV:
	# Cama elétrica ligada: zumbido grave de transformador com estalos de faísca.
	var dur := 7.0
	var n := int(RATE * dur)
	var data := PackedFloat32Array()
	data.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var crack := 0.0
	for i in n:
		var t := float(i) / RATE
		var hum := sin(t * TAU * 60.0) * 0.35 + sin(t * TAU * 120.0) * 0.25 + sin(t * TAU * 180.0) * 0.1
		if r.randf() < 0.0009:
			crack = 1.0
		crack *= 0.996
		var v := hum * (0.6 + 0.4 * sin(t * 3.0)) + r.randf_range(-1.0, 1.0) * crack * 0.9
		data[i] = v * minf(1.0, t * 3.0) * minf(1.0, (dur - t) * 3.0) * 0.6
	return _to_wav(data, false)


static func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav
