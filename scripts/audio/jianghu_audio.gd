extends Node

## Lightweight procedural wuxia SFX player (safe on headless / Dummy audio drivers).

const SAMPLE_RATE: float = 22050.0

var _player: AudioStreamPlayer = null
var _enabled: bool = true


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		_enabled = false
		return
	_player = AudioStreamPlayer.new()
	_player.volume_db = -8.0
	add_child(_player)


func _play_tone(freq_start: float, freq_end: float, duration: float, amp: float = 0.25, noise_mix: float = 0.0) -> void:
	if not _enabled or _player == null:
		return
	var samples: int = maxi(1, int(SAMPLE_RATE * duration))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(samples * 2)
	var phase: float = 0.0
	for i: int in range(samples):
		var t: float = float(i) / float(samples)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += (TAU * freq) / SAMPLE_RATE
		var env: float = (1.0 - t) * minf(1.0, t * 24.0)
		var sig: float = sin(phase) * (1.0 - noise_mix) + (randf() * 2.0 - 1.0) * noise_mix
		var sample_i: int = clampi(int(sig * env * amp * 32767.0), -32767, 32767)
		pcm.encode_s16(i * 2, sample_i)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SAMPLE_RATE)
	wav.data = pcm
	_player.stream = wav
	_player.play()


func play_slash() -> void:
	_play_tone(640.0, 190.0, 0.14, 0.24, 0.45)


func play_heavy_hit() -> void:
	_play_tone(210.0, 58.0, 0.22, 0.34, 0.35)


func play_bow() -> void:
	_play_tone(920.0, 340.0, 0.12, 0.22, 0.25)


func play_talisman() -> void:
	_play_tone(520.0, 980.0, 0.26, 0.24, 0.12)


func play_enhance_success() -> void:
	_play_tone(523.25, 1046.5, 0.42, 0.28, 0.04)


func play_enhance_fail() -> void:
	_play_tone(220.0, 110.0, 0.32, 0.25, 0.25)


func play_level_up() -> void:
	_play_tone(440.0, 880.0, 0.55, 0.28, 0.05)


func play_potion() -> void:
	_play_tone(660.0, 990.0, 0.20, 0.18, 0.0)


func play_ui_click() -> void:
	_play_tone(780.0, 620.0, 0.06, 0.12, 0.0)
