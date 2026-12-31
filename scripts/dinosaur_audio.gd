extends Node

var _streams: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _music_player: AudioStreamPlayer
var music_enabled: bool = true

func _ready() -> void:
    _rng.randomize()
    call_deferred("_start_island_score")

var _music_start_pending: bool = false

func _start_island_score() -> void:
    if not music_enabled or _music_start_pending:
        return
    # Do not synthesize audio while Android is presenting its first scene.
    # The 14-second score is generated on the main thread, so defer it until
    # the menu has had time to render and accept input.
    _music_start_pending = true
    await get_tree().create_timer(2.5).timeout
    _music_start_pending = false
    if not music_enabled or not is_inside_tree():
        return
    if is_instance_valid(_music_player):
        if not _music_player.playing:
            _music_player.play()
        return
    _music_player = AudioStreamPlayer.new()
    _music_player.name = "IslandAtmosphere"
    _music_player.stream = _build_ambient_score()
    _music_player.volume_db = -15.0
    add_child(_music_player)
    _music_player.play()

func set_music_enabled(enabled: bool) -> void:
    music_enabled = enabled
    if not enabled:
        if is_instance_valid(_music_player):
            _music_player.stop()
    else:
        _start_island_score()

func set_music_volume(value: float) -> void:
    if is_instance_valid(_music_player):
        _music_player.volume_db = clampf(value, -35.0, 0.0)

func play_dinosaur_sound(kind: String, world_position: Vector3) -> void:
    var stream := _get_stream(kind)
    if stream == null:
        return
    var player := AudioStreamPlayer3D.new()
    player.name = "Creature_" + kind
    player.stream = stream
    player.volume_db = -3.0 if kind.begins_with("roar") or kind == "pteranodon_call" else -9.0
    player.unit_size = 12.0
    player.max_distance = 68.0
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

func _build_ambient_score() -> AudioStreamWAV:
    var sample_rate := 22050
    var duration := 14.0
    var count := int(sample_rate * duration)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)
    var melody := [146.83, 174.61, 196.0, 220.0, 261.63, 220.0, 174.61]
    for i in range(count):
        var t := float(i) / float(sample_rate)
        var swell := 0.62 + 0.22 * sin(TAU * t / duration) + 0.1 * sin(TAU * t / 5.7)
        var drone := sin(TAU * 43.0 * t) * 0.34 + sin(TAU * 57.4 * t + 0.7) * 0.19
        var distant_tone := sin(TAU * (82.0 + 2.5 * sin(t * 0.31)) * t) * 0.08
        var wind := (sin(t * 17.1 + sin(t * 2.3) * 3.2) + sin(t * 29.7) * 0.35) * 0.07
        var chord := sin(TAU * 110.0 * t) * 0.075 + sin(TAU * 130.81 * t + 0.5) * 0.045 + sin(TAU * 164.81 * t) * 0.035
        var melody_time := fposmod(t, 2.0)
        var melody_index := mini(int(floor(t / 2.0)), melody.size() - 1)
        var melody_envelope := sin(PI * melody_time / 2.0) * exp(-melody_time * 1.15)
        var melody_note := sin(TAU * melody[melody_index] * melody_time) * melody_envelope * 0.055
        var pulse := 0.82 + 0.18 * sin(TAU * t * 0.22)
        var sample := clampf((drone + distant_tone + wind + chord + melody_note) * swell * pulse * 0.42, -0.85, 0.85)
        bytes.encode_s16(i * 2, int(sample * 32767.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = sample_rate
    wav.stereo = false
    wav.data = bytes
    wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
    wav.loop_begin = 0
    wav.loop_end = count
    return wav

func _get_stream(kind: String) -> AudioStreamWAV:
    if _streams.has(kind):
        return _streams[kind] as AudioStreamWAV
    var base_frequency := 72.0
    var duration := 0.65
    var sweep_amount := 0.24
    match kind:
        "roar", "roar_trex":
            base_frequency = 46.0 if kind == "roar_trex" else 58.0
            duration = 1.65
            sweep_amount = 0.42
        "roar_raptor":
            base_frequency = 118.0
            duration = 0.82
            sweep_amount = 0.58
        "roar_herbivore":
            base_frequency = 67.0
            duration = 1.25
            sweep_amount = 0.2
        "pteranodon_call":
            base_frequency = 510.0
            duration = 0.72
            sweep_amount = 0.62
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
            base_frequency = 42.0
            duration = 0.13
    var sample_rate := 22050
    var sample_count := int(sample_rate * duration)
    var bytes := PackedByteArray()
    bytes.resize(sample_count * 2)
    var phase := 0.0
    var phase_two := 0.0
    for i in range(sample_count):
        var t := float(i) / float(sample_rate)
        var progress := t / duration
        var envelope := pow(maxf(0.0, 1.0 - progress), 1.1)
        var modulation := 1.0 + sweep_amount * sin(TAU * (1.2 if kind == "pteranodon_call" else 3.1) * t)
        var frequency := base_frequency * modulation
        phase += TAU * frequency / float(sample_rate)
        phase_two += TAU * frequency * (1.47 if kind == "pteranodon_call" else 2.08) / float(sample_rate)
        var fundamental := sin(phase)
        var harmonic := sin(phase_two + 0.4) * (0.28 if kind == "pteranodon_call" else 0.42)
        var rasp := sin(t * 191.0 + sin(t * 37.0) * 4.0) * (0.2 if kind.begins_with("roar") else 0.1)
        var transient := sin(TAU * 31.0 * t) * exp(-progress * 12.0) * 0.12
        var sample := clampf((fundamental * 0.52 + harmonic + rasp + transient) * envelope * 0.76, -1.0, 1.0)
        bytes.encode_s16(i * 2, int(sample * 32767.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = sample_rate
    wav.stereo = false
    wav.data = bytes
    _streams[kind] = wav
    return wav
