extends Node

## Zero-asset procedural 16-bit cozy fantasy AudioManager for Godot 4 (Instant-Boot Lazy Synth!).
## Synthesizes crisp PCM SFX & looping BGM lazily on demand at 11025 Hz so _ready() costs 0 ms!

const SAMPLE_RATE := 11025
const PENTATONIC := [587.3, 659.3, 784.0, 880.0, 1046.5, 1174.7, 1318.5, 1568.0]

var _pool: Array[AudioStreamPlayer] = []
var _pool_idx := 0
var _clips: Dictionary = {}
var _coin_step := 0
var _last_coin_ms := 0

var _bgm_player: AudioStreamPlayer
var _bgm_tracks: Dictionary = {}
var _current_bgm: String = ""
var _pending_bgm: String = ""
var _bgm_delay_frames: int = 0

func _ready() -> void:
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_pool.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -14.5
	add_child(_bgm_player)

	GameState.state_changed.connect(_sync_bgm_mute)

func _process(_delta: float) -> void:
	if _pending_bgm.is_empty():
		set_process(false)
		return
	if _bgm_delay_frames > 0:
		_bgm_delay_frames -= 1
		return
	var tr := _pending_bgm
	_pending_bgm = ""
	set_process(false)
	_ensure_bgm_baked(tr)
	if tr == _current_bgm and _bgm_tracks.has(tr) and bool(GameState.save_data.get("sound_enabled", true)):
		_bgm_player.stream = _bgm_tracks[tr]
		_bgm_player.volume_db = -14.0 if tr == "hub" else -13.0
		_bgm_player.play()

func _ensure_clip_baked(clip_name: String) -> void:
	if _clips.has(clip_name):
		return
	match clip_name:
		"slash": _clips[clip_name] = _make_sweep(420.0, 180.0, 0.08, "triangle", 0.35, 0.25)
		"hit": _clips[clip_name] = _make_sweep(260.0, 140.0, 0.05, "square", 0.22, 0.08)
		"crit": _clips[clip_name] = _make_sweep(460.0, 960.0, 0.09, "square", 0.32, 0.12)
		"kill": _clips[clip_name] = _make_sweep(280.0, 560.0, 0.08, "triangle", 0.28, 0.05)
		"crystal": _clips[clip_name] = _make_sweep(1046.0, 1760.0, 0.13, "sine", 0.30, 0.0)
		"mimic": _clips[clip_name] = _make_arpeggio([523.2, 659.3, 784.0, 1046.5], 0.065, "triangle", 0.32)
		"finish": _clips[clip_name] = _make_arpeggio([523.2, 659.3, 784.0, 1046.5], 0.09, "triangle", 0.35)
		"click": _clips[clip_name] = _make_sweep(560.0, 740.0, 0.05, "triangle", 0.25, 0.0)
		"foil_rip": _clips[clip_name] = _make_foil_crinkle(0.055, 0.34)
		"pack_burst": _clips[clip_name] = _make_arpeggio([392.0, 523.2, 659.3, 1046.5], 0.055, "triangle", 0.38)
		"flip_common": _clips[clip_name] = _make_sweep(460.0, 620.0, 0.09, "triangle", 0.26, 0.14)
		"flip_rare": _clips[clip_name] = _make_arpeggio([523.2, 659.3, 784.0], 0.06, "triangle", 0.30)
		"flip_epic": _clips[clip_name] = _make_arpeggio([587.3, 740.0, 880.0, 1174.7], 0.06, "triangle", 0.34)
		"flip_legendary": _clips[clip_name] = _make_arpeggio([523.2, 659.3, 784.0, 1046.5, 1318.5, 1568.0], 0.055, "sine", 0.38)
		"star_up": _clips[clip_name] = _make_arpeggio([587.3, 740.0, 880.0, 1174.7, 1480.0], 0.055, "square", 0.24)
		"frost": _clips[clip_name] = _make_sweep(940.0, 1520.0, 0.11, "triangle", 0.25, 0.20)
		"lightning": _clips[clip_name] = _make_sweep(1350.0, 380.0, 0.09, "square", 0.20, 0.12)
		"dagger": _clips[clip_name] = _make_sweep(920.0, 460.0, 0.055, "triangle", 0.22, 0.05)
		"meteor": _clips[clip_name] = _make_sweep(190.0, 52.0, 0.22, "square", 0.34, 0.35)
		"starbeam": _clips[clip_name] = _make_arpeggio([659.3, 987.8, 1318.5], 0.055, "sine", 0.30)
		"talent": _clips[clip_name] = _make_arpeggio([659.3, 987.8, 1318.5], 0.06, "triangle", 0.32)
		"boss_spawn": _clips[clip_name] = _make_arpeggio([220.0, 277.2, 329.6, 440.0, 329.6], 0.095, "square", 0.32)
		"boss_slam": _clips[clip_name] = _make_sweep(165.0, 38.0, 0.26, "square", 0.42, 0.40)
		"breeze": _clips[clip_name] = _make_sweep(520.0, 1180.0, 0.16, "sine", 0.28, 0.12)
		"suspense": _clips[clip_name] = _make_sweep(340.0, 880.0, 0.30, "triangle", 0.26, 0.04)
		_:
			if clip_name.begins_with("coin_"):
				var idx := clampi(int(clip_name.substr(5)), 0, PENTATONIC.size() - 1)
				var f: float = PENTATONIC[idx]
				_clips[clip_name] = _make_sweep(f, f * 1.25, 0.065, "triangle", 0.26, 0.0)

func _ensure_bgm_baked(track: String) -> void:
	if _bgm_tracks.has(track):
		return
	if track == "hub":
		var hub_lead := [
			523.25, 659.25, 783.99, 659.25, 880.00, 783.99, 659.25, 587.33,
			523.25, 587.33, 659.25, 783.99, 1046.50, 880.00, 783.99, 659.25,
		]
		var hub_bass := [
			261.63, 0.0, 392.00, 0.0, 220.00, 0.0, 329.63, 0.0,
			174.61, 0.0, 261.63, 0.0, 196.00, 0.0, 293.66, 0.0,
		]
		_bgm_tracks["hub"] = _make_bgm_loop(hub_lead, hub_bass, 0.275, "sine", "triangle", 0.19, 0.13)
	elif track == "battle":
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
	var inv_sr := TAU / float(SAMPLE_RATE)
	var inv_step := 1.0 / float(step_samples)
	for s in range(steps):
		var fl := float(lead[s])
		var fb := float(bass[s])
		var dl := fl * inv_sr
		var db := fb * inv_sr
		var base_idx := s * step_samples
		for i in range(step_samples):
			var t := float(i) * inv_step
			var sample := 0.0
			if fl > 0.0:
				ph_l += dl
				var env_l := minf(1.0, t * 8.0) * (1.0 - t * 0.68)
				sample += _osc(ph_l, lead_wave) * env_l * lead_amp
			if fb > 0.0:
				ph_b += db
				var env_b := minf(1.0, t * 10.0) * (1.0 - t * 0.80)
				sample += _osc(ph_b, bass_wave) * env_b * bass_amp
			var s16 := int(clampf(sample, -1.0, 1.0) * 32767.0)
			data.encode_s16((base_idx + i) * 2, s16)
	var wav := _wrap_wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	return wav

func play_bgm(track: String) -> void:
	if track == _current_bgm and _bgm_player.playing:
		return
	_current_bgm = track
	if not bool(GameState.save_data.get("sound_enabled", true)):
		_bgm_player.stop()
		return
	if _bgm_tracks.has(track):
		_bgm_player.stream = _bgm_tracks[track]
		_bgm_player.volume_db = -14.0 if track == "hub" else -13.0
		_bgm_player.play()
	else:
		# Defer baking BGM by a few frames so scene transitions & initial boot NEVER hitch!
		_pending_bgm = track
		_bgm_delay_frames = 6
		set_process(true)

func _sync_bgm_mute() -> void:
	var enabled := bool(GameState.save_data.get("sound_enabled", true))
	if not enabled:
		if _bgm_player.playing:
			_bgm_player.stop()
	elif _current_bgm != "" and not _bgm_player.playing:
		play_bgm(_current_bgm)

func _play_clip(clip_name: String, vol_offset_db: float = 0.0, pitch: float = 1.0) -> void:
	if not bool(GameState.save_data.get("sound_enabled", true)):
		return
	_ensure_clip_baked(clip_name)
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
	var count := maxi(256, int(SAMPLE_RATE * dur))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var inv_sr := TAU / float(SAMPLE_RATE)
	var inv_cnt := 1.0 / float(count)
	for i in range(count):
		var t := float(i) * inv_cnt
		var freq := lerpf(f0, f1, t)
		phase += freq * inv_sr
		var env := (1.0 - t) * (1.0 - t * 0.4)
		var s := _osc(phase, wave)
		if noise_amt > 0.0:
			s = lerpf(s, randf_range(-1.0, 1.0), noise_amt)
		var s16 := int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)

func _make_arpeggio(freqs: Array, note_dur: float, wave: String, amp: float) -> AudioStreamWAV:
	var per_note := maxi(256, int(SAMPLE_RATE * note_dur))
	var total := per_note * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	var phase := 0.0
	var inv_sr := TAU / float(SAMPLE_RATE)
	var inv_pn := 1.0 / float(per_note)
	for n_idx in range(freqs.size()):
		var freq := float(freqs[n_idx])
		var df := freq * inv_sr
		var base := n_idx * per_note
		for i in range(per_note):
			var t := float(i) * inv_pn
			phase += df
			var env := sin(minf(1.0, t * 8.0) * PI * 0.5) * (1.0 - t * 0.85)
			var s16 := int(clampf(_osc(phase, wave) * env * amp, -1.0, 1.0) * 32767.0)
			data.encode_s16((base + i) * 2, s16)
	return _wrap_wav(data)

func _osc(phase: float, wave: String) -> float:
	match wave:
		"square":
			return 1.0 if sin(phase) >= 0.0 else -1.0
		"triangle":
			var p := fposmod(phase / TAU, 1.0)
			return 4.0 * absf(p - 0.5) - 1.0
		_:
			return sin(phase)

func _wrap_wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
