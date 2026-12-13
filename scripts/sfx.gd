extends RefCounted
## Sons gerados por código, para o protótipo não depender de arquivos de áudio.
## Na fase de arte e som, trocar por gravações reais (Freesound CC0, Sonniss, sua voz distorcida).

const RATE := 22050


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
