extends Node
class_name SfxManager

var muted: bool = false
var _started: bool = false
var _engine_player: AudioStreamPlayer
var _nitro_player: AudioStreamPlayer
var _fx_player: AudioStreamPlayer
var _bump_player: AudioStreamPlayer
var _diamond_player: AudioStreamPlayer

var _diamond_wav: AudioStreamWAV
var _land_wav: AudioStreamWAV
var _bump_wav: AudioStreamWAV
var _pad_wav: AudioStreamWAV
var _chain_count: int = 0
var _last_diamond_ms: int = 0
var _last_bump_ms: int = 0

func _ready() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.stream = _make_engine_wav()
	_engine_player.volume_db = -14.0
	add_child(_engine_player)

	_nitro_player = AudioStreamPlayer.new()
	_nitro_player.stream = _make_nitro_wav()
	_nitro_player.volume_db = -30.0
	add_child(_nitro_player)

	_fx_player = AudioStreamPlayer.new()
	_fx_player.volume_db = -6.0
	add_child(_fx_player)

	_bump_player = AudioStreamPlayer.new()
	_bump_player.volume_db = -7.0
	add_child(_bump_player)

	_diamond_player = AudioStreamPlayer.new()
	_diamond_player.volume_db = -5.0
	add_child(_diamond_player)

	_diamond_wav = _make_chime_wav()
	_land_wav = _make_land_wav()
	_bump_wav = _make_bump_wav()
	_pad_wav = _make_pad_wav()

func unlock_and_start() -> void:
	if _started:
		return
	_started = true
	if not muted:
		if not _engine_player.playing:
			_engine_player.play()
		if not _nitro_player.playing:
			_nitro_player.play()

func set_muted(m: bool) -> void:
	muted = m
	AudioServer.set_bus_mute(0, muted)
	if not muted and _started:
		if not _engine_player.playing:
			_engine_player.play()
		if not _nitro_player.playing:
			_nitro_player.play()

func update_engine(mph: float, gear: int, nitro_active: bool, paused: bool) -> void:
	if not _started or muted or paused:
		if _engine_player.playing and paused:
			_engine_player.volume_db = -80.0
			_nitro_player.volume_db = -80.0
		return
	if not _engine_player.playing:
		_engine_player.play()
	if not _nitro_player.playing:
		_nitro_player.play()

	var gear_min := [0.0, 0.0, 42.0, 78.0, 115.0, 155.0, 198.0, 250.0]
	var gear_max := [42.0, 46.0, 84.0, 122.0, 162.0, 206.0, 260.0, 340.0]
	var g := clampi(gear, 1, 7)
	var frac := clampf((mph - gear_min[g]) / maxf(1.0, gear_max[g] - gear_min[g]), 0.0, 1.0)
	var target_pitch := 0.72 + frac * 0.92 + (0.18 if nitro_active else 0.0)
	_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, clampf(target_pitch, 0.55, 2.2), 0.18)
	_engine_player.volume_db = lerpf(_engine_player.volume_db, -13.0 if mph > 10.0 else -20.0, 0.15)

	var nitro_db := -7.5 if nitro_active else -50.0
	_nitro_player.volume_db = lerpf(_nitro_player.volume_db, nitro_db, 0.22)
	_nitro_player.pitch_scale = lerpf(_nitro_player.pitch_scale, 1.35 if nitro_active else 0.85, 0.15)

func play_diamond() -> void:
	if muted or not _started:
		return
	var now := Time.get_ticks_msec()
	if now - _last_diamond_ms < 1400:
		_chain_count = mini(_chain_count + 1, 7)
	else:
		_chain_count = 0
	_last_diamond_ms = now
	_diamond_player.stream = _diamond_wav
	_diamond_player.pitch_scale = 1.0 + float(_chain_count) * 0.065
	_diamond_player.play()

func play_land(impact: float = 1.0) -> void:
	if muted or not _started:
		return
	_fx_player.stream = _land_wav
	_fx_player.pitch_scale = clampf(0.85 + impact * 0.2, 0.75, 1.2)
	_fx_player.play()

func play_bump(intensity: float = 0.7) -> void:
	if muted or not _started:
		return
	var now := Time.get_ticks_msec()
	if now - _last_bump_ms < 380:
		return
	_last_bump_ms = now
	_bump_player.stream = _bump_wav
	_bump_player.pitch_scale = clampf(0.92 + intensity * 0.22, 0.82, 1.25)
	_bump_player.play()

func play_pad() -> void:
	if muted or not _started:
		return
	_fx_player.stream = _pad_wav
	_fx_player.pitch_scale = 1.05
	_fx_player.play()

func _make_wav(samples: PackedByteArray, rate: int, loop: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = samples
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size() / 2
	return wav

func _make_engine_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 4410
	var data := PackedByteArray()
	data.resize(count * 2)
	var base_freq := 110.0
	for i in range(count):
		var t := float(i) / float(rate)
		var v := 0.42 * sin(TAU * base_freq * t)
		v += 0.28 * sin(TAU * base_freq * 2.0 * t)
		v += 0.16 * sin(TAU * base_freq * 3.0 * t)
		v += 0.08 * sin(TAU * base_freq * 4.0 * t)
		data.encode_s16(i * 2, int(clampf(v * 0.65, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate, true)

func _make_nitro_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 11025
	var data := PackedByteArray()
	data.resize(count * 2)
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in range(count):
		var t := float(i) / float(rate)
		var n := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.72 + n * 0.28
		var tone := 0.22 * sin(TAU * 180.0 * t) + 0.15 * sin(TAU * 360.0 * t)
		data.encode_s16(i * 2, int(clampf((lp * 0.6 + tone) * 0.6, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate, true)

func _make_chime_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 6615
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 11.0)
		var v := (0.55 * sin(TAU * 1318.5 * t) + 0.45 * sin(TAU * 1975.5 * t)) * env
		data.encode_s16(i * 2, int(clampf(v * 0.75, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate, false)

func _make_land_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 5512
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var freq := lerpf(135.0, 38.0, minf(1.0, t * 5.0))
		phase += TAU * freq / float(rate)
		var v := sin(phase) * exp(-t * 14.0)
		data.encode_s16(i * 2, int(clampf(v * 0.85, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate, false)

func _make_bump_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 3800
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var freq := lerpf(190.0, 58.0, minf(1.0, t * 7.5))
		phase += TAU * freq / float(rate)
		var v := sin(phase) * exp(-t * 18.0)
		data.encode_s16(i * 2, int(clampf(v * 0.78, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate, false)

func _make_pad_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 6615
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var freq := lerpf(320.0, 960.0, minf(1.0, t * 3.5))
		phase += TAU * freq / float(rate)
		var env := exp(-t * 6.5) * minf(1.0, t * 40.0)
		var v := (0.65 * sin(phase) + 0.35 * sin(phase * 2.0)) * env
		data.encode_s16(i * 2, int(clampf(v * 0.75, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate, false)
