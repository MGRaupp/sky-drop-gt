extends Node
class_name SfxManager

var muted: bool = false
var _started: bool = false

var _engine_player: AudioStreamPlayer
var _nitro_player: AudioStreamPlayer
var _chime_player: AudioStreamPlayer
var _land_player: AudioStreamPlayer
var _bump_player: AudioStreamPlayer
var _pad_player: AudioStreamPlayer
var _surge_player: AudioStreamPlayer

var _last_bump_ms: int = -1000
var _last_land_ms: int = -1000
var _last_pad_ms: int = -1000
var _last_surge_ms: int = -1000

func _ready() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.stream = _make_engine_wav()
	_engine_player.volume_db = -18.0
	add_child(_engine_player)

	_nitro_player = AudioStreamPlayer.new()
	_nitro_player.stream = _make_nitro_wav()
	_nitro_player.volume_db = -30.0
	add_child(_nitro_player)

	_chime_player = AudioStreamPlayer.new()
	_chime_player.stream = _make_chime_wav()
	_chime_player.volume_db = -11.0
	add_child(_chime_player)

	_land_player = AudioStreamPlayer.new()
	_land_player.stream = _make_land_wav()
	_land_player.volume_db = -12.0
	add_child(_land_player)

	_bump_player = AudioStreamPlayer.new()
	_bump_player.stream = _make_bump_wav()
	_bump_player.volume_db = -12.0
	add_child(_bump_player)

	_pad_player = AudioStreamPlayer.new()
	_pad_player.stream = _make_pad_wav()
	_pad_player.volume_db = -11.0
	add_child(_pad_player)

	_surge_player = AudioStreamPlayer.new()
	_surge_player.stream = _make_surge_wav()
	_surge_player.volume_db = -8.0
	add_child(_surge_player)

func unlock_and_start() -> void:
	if _started:
		return
	_started = true
	if not muted:
		_engine_player.play()
		_nitro_player.play()

func set_muted(m: bool) -> void:
	muted = m
	if muted:
		_engine_player.stop()
		_nitro_player.stop()
	elif _started:
		if not _engine_player.playing:
			_engine_player.play()
		if not _nitro_player.playing:
			_nitro_player.play()

func update_engine(mph: float, gear: int, nitro_active: bool, surge_active: bool, paused: bool) -> void:
	if muted or not _started:
		return
	if not _engine_player.playing:
		_engine_player.play()
	if not _nitro_player.playing:
		_nitro_player.play()
	if paused:
		_engine_player.volume_db = -42.0
		_nitro_player.volume_db = -50.0
		return

	var gear_min := float(maxi(0, gear - 1)) * 42.0
	var gear_norm := clampf((mph - gear_min) / 68.0, 0.0, 1.0)
	var target_pitch := 0.78 + gear_norm * 0.92 + float(gear - 1) * 0.11 + (0.28 if surge_active else (0.14 if nitro_active else 0.0))
	_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, clampf(target_pitch, 0.65, 2.35), 0.14)
	_engine_player.volume_db = lerpf(_engine_player.volume_db, -14.0 + clampf(mph / 280.0, 0.0, 1.0) * 5.0, 0.12)

	var target_nitro_db := -8.5 if surge_active else (-12.0 if nitro_active else -48.0)
	_nitro_player.volume_db = lerpf(_nitro_player.volume_db, target_nitro_db, 0.22)
	_nitro_player.pitch_scale = 1.42 if surge_active else (1.12 + clampf(mph / 280.0, 0.0, 0.45))

func play_stunt() -> void:
	if muted or not _started:
		return
	_chime_player.pitch_scale = 1.05 + randf() * 0.12
	_chime_player.play()

func play_land(impact: float = 1.0) -> void:
	if muted or not _started:
		return
	var now := Time.get_ticks_msec()
	if now - _last_land_ms < 250:
		return
	_last_land_ms = now
	_land_player.volume_db = -14.0 + clampf(impact, 0.0, 1.0) * 6.0
	_land_player.pitch_scale = 0.88 + randf() * 0.16
	_land_player.play()

func play_bump(intensity: float = 0.7) -> void:
	if muted or not _started:
		return
	var now := Time.get_ticks_msec()
	if now - _last_bump_ms < 350:
		return
	_last_bump_ms = now
	_bump_player.volume_db = -15.0 + clampf(intensity, 0.0, 1.0) * 6.5
	_bump_player.pitch_scale = 0.88 + randf() * 0.20
	_bump_player.play()

func play_pad() -> void:
	if muted or not _started:
		return
	var now := Time.get_ticks_msec()
	if now - _last_pad_ms < 220:
		return
	_last_pad_ms = now
	_pad_player.pitch_scale = 1.02 + randf() * 0.12
	_pad_player.play()

func play_surge() -> void:
	if muted or not _started:
		return
	var now := Time.get_ticks_msec()
	if now - _last_surge_ms < 300:
		return
	_last_surge_ms = now
	_surge_player.pitch_scale = 1.0
	_surge_player.play()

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
	var base_freq := 112.0
	for i in range(count):
		var t := float(i) / float(rate)
		var v := 0.42 * sin(TAU * base_freq * t)
		v += 0.28 * sin(TAU * base_freq * 2.0 * t)
		v += 0.16 * sin(TAU * base_freq * 3.0 * t)
		v += 0.08 * sin(TAU * base_freq * 4.0 * t)
		data.encode_s16(i * 2, int(clampf(v * 0.65, -1.0, 1.0) * 30000.0))
	return _make_wav(data, rate, true)

func _make_nitro_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 8820
	var data := PackedByteArray()
	data.resize(count * 2)
	var seed_v := 1337
	var lp := 0.0
	for i in range(count):
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var n := (float(seed_v % 2000) / 1000.0) - 1.0
		lp = lp * 0.72 + n * 0.28
		var t := float(i) / float(rate)
		var whine := 0.22 * sin(TAU * 420.0 * t) + 0.12 * sin(TAU * 840.0 * t)
		data.encode_s16(i * 2, int(clampf((lp * 0.75 + whine) * 0.7, -1.0, 1.0) * 28000.0))
	return _make_wav(data, rate, true)

func _make_chime_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 5500
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 11.0)
		var f := 880.0 if t < 0.08 else 1320.0
		var v := (sin(TAU * f * t) + 0.45 * sin(TAU * f * 1.5 * t)) * env * 0.55
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 28000.0))
	return _make_wav(data, rate, false)

func _make_land_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 4800
	var data := PackedByteArray()
	data.resize(count * 2)
	var seed_v := 4242
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 16.0)
		var f := lerpf(150.0, 48.0, minf(1.0, t * 7.0))
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var n := ((float(seed_v % 2000) / 1000.0) - 1.0) * 0.25
		var v := (sin(TAU * f * t) * 0.85 + n) * env
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	return _make_wav(data, rate, false)

func _make_bump_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 3800
	var data := PackedByteArray()
	data.resize(count * 2)
	var seed_v := 9911
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 20.0)
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var n := ((float(seed_v % 2000) / 1000.0) - 1.0) * 0.55
		var v := (sin(TAU * 135.0 * t) * 0.55 + n) * env
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 29000.0))
	return _make_wav(data, rate, false)

func _make_pad_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 6200
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 8.0)
		var f := lerpf(420.0, 1180.0, minf(1.0, t * 4.5))
		var v := (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t)) * env * 0.55
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 29000.0))
	return _make_wav(data, rate, false)

func _make_surge_wav() -> AudioStreamWAV:
	var rate := 22050
	var count := 9600
	var data := PackedByteArray()
	data.resize(count * 2)
	var seed_v := 7788
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 4.8)
		var f := lerpf(160.0, 720.0, minf(1.0, t * 3.8))
		var sub := sin(TAU * lerpf(95.0, 42.0, minf(1.0, t * 5.0)) * t) * 0.55
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		var n := ((float(seed_v % 2000) / 1000.0) - 1.0) * 0.25
		var v := (sub + sin(TAU * f * t) * 0.45 + n) * env
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 31000.0))
	return _make_wav(data, rate, false)
