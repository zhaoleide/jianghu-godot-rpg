extends Node

## Polyphonic martial-arts SFX synthesizer (6-voice pool, safe on headless / Dummy audio).
## Synthesizes crisp steel blade whoosh + metallic ring harmonics, sub-bass heavy impacts,
## thunder cracks, bow twangs, and resonant Chinese pentatonic level-up chimes.

const SAMPLE_RATE: float = 22050.0
const POOL_SIZE: int = 6

var _players: Array[AudioStreamPlayer] = []
var _voice_idx: int = 0
var _enabled: bool = true


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		_enabled = false
		return
	for i: int in range(POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "SFXVoice_%d" % i
		p.volume_db = -6.5
		add_child(p)
		_players.append(p)


func _next_player() -> AudioStreamPlayer:
	if not _enabled or _players.is_empty():
		return null
	var p: AudioStreamPlayer = _players[_voice_idx]
	_voice_idx = (_voice_idx + 1) % _players.size()
	return p


func _play_pcm(pcm: PackedByteArray) -> void:
	var p: AudioStreamPlayer = _next_player()
	if p == null:
		return
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SAMPLE_RATE)
	wav.data = pcm
	p.stream = wav
	p.play()


func _synth_layers(
	duration: float,
	f0: float,
	f1: float,
	amp: float,
	noise_mix: float,
	fm_ratio: float = 2.73,
	fm_depth: float = 0.0,
	sub_bass: float = 0.0
) -> void:
	if not _enabled:
		return
	var samples: int = maxi(1, int(SAMPLE_RATE * duration))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(samples * 2)
	var ph1: float = 0.0
	var ph_mod: float = 0.0
	var ph_sub: float = 0.0
	var lp_noise: float = 0.0
	for i: int in range(samples):
		var t: float = float(i) / float(samples)
		var freq: float = lerpf(f0, f1, pow(t, 0.72))
		ph1 += (TAU * freq) / SAMPLE_RATE
		ph_mod += (TAU * freq * fm_ratio) / SAMPLE_RATE
		ph_sub += (TAU * lerpf(115.0, 42.0, t)) / SAMPLE_RATE
		var attack: float = minf(1.0, t * 48.0)
		var decay: float = pow(1.0 - t, 1.45)
		var env: float = attack * decay
		var raw_n: float = randf() * 2.0 - 1.0
		lp_noise = lerpf(lp_noise, raw_n, clampf(0.18 + (1.0 - t) * 0.45, 0.05, 0.85))
		var carrier: float = sin(ph1 + sin(ph_mod) * fm_depth * (1.0 - t))
		var sig: float = carrier * (1.0 - noise_mix) + lp_noise * noise_mix + sin(ph_sub) * sub_bass * pow(1.0 - t, 2.2)
		var sample_i: int = clampi(int(sig * env * amp * 32767.0), -32767, 32767)
		pcm.encode_s16(i * 2, sample_i)
	_play_pcm(pcm)


func play_slash() -> void:
	# Crisp wuxia steel blade slice + air cut whoosh
	_synth_layers(0.18, 1280.0, 310.0, 0.34, 0.52, 3.14, 1.8, 0.18)


func play_steel_clash() -> void:
	# Metallic sword ring + impact thud on hit!
	_synth_layers(0.24, 1950.0, 1420.0, 0.28, 0.25, 2.76, 3.4, 0.48)


func play_heavy_hit() -> void:
	# Visceral sub-bass slam + metallic crunch
	_synth_layers(0.30, 360.0, 62.0, 0.42, 0.38, 1.92, 2.2, 0.65)


func play_bow() -> void:
	_synth_layers(0.16, 1180.0, 360.0, 0.28, 0.32, 2.0, 0.8, 0.12)


func play_talisman() -> void:
	_synth_layers(0.32, 587.0, 1174.0, 0.28, 0.16, 2.5, 1.4, 0.20)


func play_enhance_success() -> void:
	_synth_layers(0.46, 523.25, 1046.5, 0.32, 0.04, 2.0, 0.6, 0.12)


func play_enhance_fail() -> void:
	_synth_layers(0.32, 210.0, 92.0, 0.28, 0.28, 1.41, 1.5, 0.25)


func play_level_up() -> void:
	_synth_layers(0.58, 440.0, 880.0, 0.32, 0.05, 1.5, 0.5, 0.16)


func play_potion() -> void:
	_synth_layers(0.22, 660.0, 990.0, 0.20, 0.02, 2.0, 0.2, 0.0)


func play_ui_click() -> void:
	_synth_layers(0.06, 820.0, 620.0, 0.14, 0.0, 1.0, 0.0, 0.0)
