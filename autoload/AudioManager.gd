extends Node

## Zero-asset procedural 16-bit cozy fantasy AudioManager for Godot 4.
## Synthesizes crisp PCM SFX AND seamless looping Sephiria-style 16-bit BGM (Hub + Battle)!

const SAMPLE_RATE := 22050
const PENTATONIC := [587.3, 659.3, 784.0, 880.0, 1046.5, 1174.7, 1318.5, 1568.0]

var _pool: Array[AudioStreamPlayer] = []
var _pool_idx := 0
var _clips: Dictionary = {}
var _coin_step := 0
var _last_coin_ms := 0

var _bgm_player: AudioStreamPlayer
var _bgm_tracks: Dictionary = {}
var _current_bgm: String = ""

func _ready() -> void:
	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_pool.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -14.5
	add_child(_bgm_player)

	_bake_all_clips()
	_bake_bgm_tracks()
	GameState.state_changed.connect(_sync_bgm_mute)

func _bake_all_clips() -> void:
	_clips["slash"] = _make_sweep(420.0, 180.0, 0.08, "triangle", 0.35, 0.25)
	_clips["hit"] = _make_sweep(260.0, 140.0, 0.05, "square", 0.22, 0.08)
	_clips["crit"] = _make_sweep(460.0, 960.0, 0.09, "square", 0.32, 0.12)
	_clips["kill"] = _make_sweep(280.0, 560.0, 0.08, "triangle", 0.28, 0.05)
	_clips["crystal"] = _make_sweep(1046.0, 1760.0, 0.13, "sine", 0.30, 0.0)
	_clips["mimic"] = _make_arpeggio([523.2, 659.3, 784.0, 1046.5], 0.065, "triangle", 0.32)
	_clips["finish"] = _make_arpeggio([523.2, 659.3, 784.0, 1046.5], 0.09, "triangle", 0.35)
	_clips["click"] = _make_sweep(560.0, 740.0, 0.05, "triangle", 0.25, 0.0)
	_clips["foil_rip"] = _make_foil_crinkle(0.055, 0.34)
	_clips["pack_burst"] = _make_arpeggio([392.0, 523.2, 659.3, 1046.5], 0.055, "triangle", 0.38)
	_clips["flip_common"] = _make_sweep(460.0, 620.0, 0.09, "triangle", 0.26, 0.14)
	_clips["flip_rare"] = _make_arpeggio([523.2, 659.3, 784.0], 0.06, "triangle", 0.30)
	_clips["flip_epic"] = _make_arpeggio([587.3, 740.0, 880.0, 1174.7], 0.06, "triangle", 0.34)
	_clips["flip_legendary"] = _make_arpeggio([523.2, 659.3, 784.0, 1046.5, 1318.5, 1568.0], 0.055, "sine", 0.38)
	_clips["star_up"] = _make_arpeggio([587.3, 740.0, 880.0, 1174.7, 1480.0], 0.055, "square", 0.24)
	_clips["frost"] = _make_sweep(940.0, 1520.0, 0.11, "triangle", 0.25, 0.20)
	_clips["lightning"] = _make_sweep(1350.0, 380.0, 0.09, "square", 0.20, 0.12)
	_clips["dagger"] = _make_sweep(920.0, 460.0, 0.055, "triangle", 0.22, 0.05)
	_clips["meteor"] = _make_sweep(190.0, 52.0, 0.22, "square", 0.34, 0.35)
	_clips["starbeam"] = _make_arpeggio([659.3, 987.8, 1318.5], 0.055, "sine", 0.30)
	_clips["talent"] = _make_arpeggio([659.3, 987.8, 1318.5], 0.06, "triangle", 0.32)
	# Stage 3 new SFX: Boss roar, Boss slam, Breeze boost, Card suspense charge!
	_clips["boss_spawn"] = _make_arpeggio([220.0, 277.2, 329.6, 440.0, 329.6], 0.095, "square", 0.32)
	_clips["boss_slam"] = _make_sweep(165.0, 38.0, 0.26, "square", 0.42, 0.40)
	_clips["breeze"] = _make_sweep(520.0, 1180.0, 0.16, "sine", 0.28, 0.12)
	_clips["suspense"] = _make_sweep(340.0, 880.0, 0.30, "triangle", 0.26, 0.04)
	for i in range(PENTATONIC.size()):
		var f: float = PENTATONIC[i]
		_clips["coin_%d" % i] = _make_sweep(f, f * 1.25, 0.065, "triangle", 0.26, 0.0)

func _bake_bgm_tracks() -> void:
	# 1. Cozy Sephiria Woodland Meadow Loop (108 BPM, 16 eighth-notes = 4.44s warm flute + harp bass)
	var hub_lead := [
		523.25, 659.25, 783.99, 659.25, 880.00, 783.99, 659.25, 587.33,
		523.25, 587.33, 659.25, 783.99, 1046.50, 880.00, 783.99, 659.25,
	]
	var hub_bass := [
		261.63, 0.0, 392.00, 0.0, 220.00, 0.0, 329.63, 0.0,
		174.61, 0.0, 261.63, 0.0, 196.00, 0.0, 293.66, 0.0,
	]
	_bgm_tracks["hub"] = _make_bgm_loop(hub_lead, hub_bass, 0.275, "sine", "triangle", 0.19, 0.13)

	# 2. Energetic Soul Knight Prequel Meadow Battle Loop (136 BPM, 16 eighth-notes = 3.53s!)
	var bat_lead := [
		523.25, 659.25, 783.99, 1046.50, 880.00, 783.99, 659.25, 783.99,
		587.33, 783.99, 880.00, 1174.66, 1046.50, 880.00, 783.99, 659.25,
	]
	var bat_bass := [
		130.81, 261.63, 196.00, 261.63, 146.83, 293.66, 220.00, 293.66,
		174.61, 349.23, 261.63, 349.23, 196.00, 392.00, 293.66, 246.94,
	]
	_bgm_tracks["battle"] = _make_bgm_loop(bat_lead, bat_bass, 0.215, "triangle", "square", 0.20, 0.09)

func _make_bgm_loop(lead: Array, bass: Array, step_dur: float, lead_wave: String, bass_wave: String, lead_amp: float, bass_amp: float) -> AudioStreamWAV:
	var steps := lead.size()
	var step_samples := int(SAMPLE_RATE * step_dur)
	var total := steps * step_samples
	var data := PackedByteArray()
	data.resize(total * 2)
	var ph_l := 0.0
	var ph_b := 0.0
	for s in range(steps):
		var fl := float(lead[s])
		var fb := float(bass[s])
		for i in range(step_samples):
			var t := float(i) / float(step_samples)
			var sample := 0.0
			if fl > 0.0:
				ph_l += TAU * fl / float(SAMPLE_RATE)
				var env_l := sin(minf(1.0, t * 10.0) * PI * 0.5) * pow(1.0 - t * 0.72, 1.3)
				sample += _osc(ph_l, lead_wave) * env_l * lead_amp
			if fb > 0.0:
				ph_b += TAU * fb / float(SAMPLE_RATE)
				var env_b := sin(minf(1.0, t * 14.0) * PI * 0.5) * pow(1.0 - t * 0.85, 1.6)
				sample += _osc(ph_b, bass_wave) * env_b * bass_amp
			var s16 := int(clampf(sample, -1.0, 1.0) * 32767.0)
			data.encode_s16((s * step_samples + i) * 2, s16)
	var wav := _wrap_wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	return wav

func play_bgm(track: String) -> void:
	if track == _current_bgm and _bgm_player.playing:
		return
	_current_bgm = track
	if not _bgm_tracks.has(track):
		_bgm_player.stop()
		return
	_bgm_player.stream = _bgm_tracks[track]
	_bgm_player.volume_db = -14.0 if track == "hub" else -13.0
	if bool(GameState.save_data.get("sound_enabled", true)):
		_bgm_player.play()
	else:
		_bgm_player.stop()

func _sync_bgm_mute() -> void:
	var enabled := bool(GameState.save_data.get("sound_enabled", true))
	if not enabled:
		if _bgm_player.playing:
			_bgm_player.stop()
	elif _current_bgm != "" and not _bgm_player.playing and _bgm_tracks.has(_current_bgm):
		_bgm_player.stream = _bgm_tracks[_current_bgm]
		_bgm_player.play()

func _play_clip(clip_name: String, vol_offset_db: float = 0.0, pitch: float = 1.0) -> void:
	if not bool(GameState.save_data.get("sound_enabled", true)):
		return
	if not _clips.has(clip_name):
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _clips[clip_name]
	p.pitch_scale = pitch
	p.volume_db = -8.0 + vol_offset_db
	p.play()

func play_slash() -> void: _play_clip("slash", -1.0)
func play_frost() -> void: _play_clip("frost", -2.0)
func play_lightning() -> void: _play_clip("lightning", -3.0)
func play_dagger() -> void: _play_clip("dagger", -2.0)
func play_meteor() -> void: _play_clip("meteor", 0.0)
func play_starbeam() -> void: _play_clip("starbeam", -1.0)
func play_talent() -> void: _play_clip("talent", 0.0)
func play_hit(is_crit: bool) -> void: _play_clip("crit" if is_crit else "hit", -2.0)
func play_kill() -> void: _play_clip("kill", -1.0)
func play_crystal() -> void: _play_clip("crystal", -1.0)
func play_mimic() -> void: _play_clip("mimic", 1.0)
func play_finish() -> void: _play_clip("finish", 0.0)
func play_click() -> void: _play_clip("click", -2.0)
func play_foil_rip(progress: float) -> void: _play_clip("foil_rip", 0.5, 0.85 + progress * 0.65)
func play_pack_burst() -> void: _play_clip("pack_burst", 1.0)
func play_card_flip(rarity: String) -> void: _play_clip("flip_" + rarity, 0.0)
func play_star_up() -> void: _play_clip("star_up", -1.0)
func play_boss_spawn() -> void: _play_clip("boss_spawn", 1.5)
func play_boss_slam() -> void: _play_clip("boss_slam", 2.0)
func play_breeze() -> void: _play_clip("breeze", -1.0)
func play_suspense() -> void: _play_clip("suspense", 0.0)

func _make_foil_crinkle(dur: float, amp: float) -> AudioStreamWAV:
	var count := maxi(256, int(SAMPLE_RATE * dur))
	var data := PackedByteArray()
	data.resize(count * 2)
	var prev := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var n := randf_range(-1.0, 1.0)
		var hp := n - prev * 0.82
		prev = n
		var burst := 1.0 if randf() > 0.32 else 0.18
		var env := sin(t * PI) * burst
		var s16 := int(clampf(hp * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)

func play_coin() -> void:
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_coin_ms > 420:
		_coin_step = 0
	else:
		_coin_step = mini(PENTATONIC.size() - 1, _coin_step + 1)
	_last_coin_ms = now_ms
	_play_clip("coin_%d" % _coin_step, -2.5)

func _make_sweep(f0: float, f1: float, dur: float, wave: String, amp: float, noise_amt: float) -> AudioStreamWAV:
	var count := maxi(128, int(SAMPLE_RATE * dur))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(minf(1.0, t * 14.0) * PI * 0.5) * pow(1.0 - t, 1.6)
		var sample := _osc(phase, wave)
		if noise_amt > 0.0:
			sample = lerpf(sample, randf_range(-1.0, 1.0), noise_amt)
		var s16 := int(clampf(sample * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)

func _make_arpeggio(freqs: Array, note_dur: float, wave: String, amp: float) -> AudioStreamWAV:
	var per_note := int(SAMPLE_RATE * note_dur)
	var total := per_note * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	var phase := 0.0
	for n in range(freqs.size()):
		var freq: float = freqs[n]
		for i in range(per_note):
			var t := float(i) / float(per_note)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := (1.0 - t * 0.65)
			var s16 := int(clampf(_osc(phase, wave) * env * amp, -1.0, 1.0) * 32767.0)
			data.encode_s16((n * per_note + i) * 2, s16)
	return _wrap_wav(data)

func _osc(phase: float, wave: String) -> float:
	match wave:
		"square":
			return 1.0 if sin(phase) >= 0.0 else -1.0
		"triangle":
			return 2.0 * absf(2.0 * fposmod(phase / TAU, 1.0) - 1.0) - 1.0
		_:
			return sin(phase)

func _wrap_wav(pcm16: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm16
	return wav
