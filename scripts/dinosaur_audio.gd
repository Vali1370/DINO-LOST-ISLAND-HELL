extends Node

var _streams: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
    _rng.randomize()

func play_dinosaur_sound(kind: String, world_position: Vector3) -> void:
    var stream := _get_stream(kind)
    if stream == null:
        return
    var player := AudioStreamPlayer3D.new()
    player.name = "Dinosaur_" + kind
    player.stream = stream
    player.volume_db = -4.0 if kind == "roar" else -8.0
    player.unit_size = 12.0
    player.max_distance = 55.0
    player.position = world_position
    var playback_parent: Node = get_tree().current_scene
    if not is_instance_valid(playback_parent):
        playback_parent = get_tree().root
    if not is_instance_valid(playback_parent):
        player.queue_free()
        return
    playback_parent.add_child(player)
    player.finished.connect(player.queue_free)
    player.play()

func _get_stream(kind: String) -> AudioStreamWAV:
    if _streams.has(kind):
        return _streams[kind] as AudioStreamWAV
    var base_frequency := 72.0
    var duration := 0.75
    match kind:
        "roar":
            base_frequency = 58.0
            duration = 1.15
        "attack":
            base_frequency = 92.0
            duration = 0.48
        "hurt":
            base_frequency = 145.0
            duration = 0.28
        "death":
            base_frequency = 48.0
            duration = 1.35
        "footstep":
            base_frequency = 64.0
            duration = 0.16
    var sample_rate := 22050
    var sample_count := int(sample_rate * duration)
    var bytes := PackedByteArray()
    bytes.resize(sample_count * 2)
    var phase := 0.0
    for i in range(sample_count):
        var t := float(i) / float(sample_rate)
        var envelope := pow(maxf(0.0, 1.0 - t / duration), 1.45)
        var sweep := base_frequency * (1.0 + 0.28 * sin(t * (8.0 if kind == "roar" else 13.0)))
        phase += TAU * sweep / float(sample_rate)
        var harmonic := sin(phase) * 0.58 + sin(phase * 1.51 + 0.7) * 0.22 + sin(phase * 2.17) * 0.12
        var growl_noise := sin(t * 173.0 + sin(t * 31.0) * 3.0) * 0.08
        var sample := clampf((harmonic + growl_noise) * envelope * 0.72, -1.0, 1.0)
        bytes.encode_s16(i * 2, int(sample * 32767.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = sample_rate
    wav.stereo = false
    wav.data = bytes
    _streams[kind] = wav
    return wav
