extends Node
## Autoload "Sfx": small sounds made from numbers when the game starts, so there are no audio files.
## Each entry: start pitch, end pitch, seconds, share of noise, volume.

const SOUNDS := {
	"swing": [420.0, 180.0, 0.09, 0.8, 0.22],
	"hit": [220.0, 70.0, 0.11, 0.5, 0.45],
	"heavy": [150.0, 40.0, 0.22, 0.5, 0.6],
	"hurt": [300.0, 90.0, 0.25, 0.3, 0.5],
	"roll": [160.0, 320.0, 0.12, 0.7, 0.2],
	"fire": [180.0, 520.0, 0.2, 0.6, 0.35],
	"spark": [1400.0, 300.0, 0.16, 0.35, 0.35],
	"gale": [200.0, 700.0, 0.3, 0.9, 0.35],
	"frost": [1200.0, 1900.0, 0.28, 0.15, 0.3],
	"ward": [330.0, 660.0, 0.3, 0.0, 0.3],
	"break": [900.0, 200.0, 0.25, 0.5, 0.4],
	"refuse": [140.0, 110.0, 0.12, 0.0, 0.35],
	"move": [520.0, 520.0, 0.04, 0.0, 0.2],
	"confirm": [520.0, 1040.0, 0.12, 0.0, 0.3],
	"talk": [360.0, 380.0, 0.03, 0.0, 0.15],
	"heal": [500.0, 1000.0, 0.3, 0.0, 0.3],
	"gain": [440.0, 1320.0, 0.5, 0.0, 0.35],
	"fall": [260.0, 60.0, 0.2, 0.4, 0.35],
	"roar": [90.0, 45.0, 0.7, 0.5, 0.6],
}
const RATE := 22050
const VOICES := 10

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for id: String in SOUNDS:
		_streams[id] = _make(SOUNDS[id])
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func play(id: String) -> void:
	if not Run.sound_on or DisplayServer.get_name() == "headless":
		return
	var player := _players[_next]
	_next = (_next + 1) % VOICES
	player.stream = _streams[id]
	player.pitch_scale = randf_range(0.94, 1.06)  # Repeats should not sound stamped.
	player.play()


func _make(sound: Array) -> AudioStreamWAV:
	var count := int(sound[2] * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var noise := RandomNumberGenerator.new()
	noise.seed = 7
	for i in count:
		var way := float(i) / count
		phase += lerpf(sound[0], sound[1], way) / RATE
		var tone := 0.6 if fmod(phase, 1.0) < 0.5 else -0.6
		var value := lerpf(tone, noise.randf_range(-1.0, 1.0), sound[3])
		# A quick start without a click, then a smooth fade.
		var loud: float = sound[4] * minf(way * 20.0, 1.0) * (1.0 - way) * (1.0 - way)
		data.encode_s16(i * 2, int(value * loud * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
