extends Node

const RATE := 22050
var engine: AudioStreamPlayer
var sounds := {}

func _ready():
	engine = player(make(0.5, func(t): return fmod(t * 60.0, 1.0) - 0.5 + randf_range(-0.15, 0.15), true), -18)
	engine.play()
	sounds.shot = player(make(0.12, func(t): return randf_range(-1, 1) * (1.0 - t / 0.12)), -10)
	sounds.enemy = player(make(0.15, func(t): return sign(sin(t * 900.0)) * (0.5 - t * 3.0)), -14)
	sounds.hit = player(make(0.2, func(t): return sin(t * 500.0) * (1.0 - t / 0.2)), -4)
	sounds.boom = player(make(0.9, func(t): return (randf_range(-0.6, 0.6) + sin(t * 250.0)) * pow(1.0 - t / 0.9, 2)), 0)
	sounds.pickup = player(make(0.25, func(t): return sin(t * (4000.0 if t < 0.1 else 6000.0)) * 0.6), -10)

func make(seconds: float, wave: Callable, loop := false) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var v: float = wave.call(float(i) / RATE)
		data.encode_s16(i * 2, int(clamp(v, -1.0, 1.0) * 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	return wav

func player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume
	p.max_polyphony = 4
	add_child(p)
	return p

func fx(id: String):
	sounds[id].play()
