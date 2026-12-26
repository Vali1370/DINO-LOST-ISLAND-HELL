extends Node

const SAVE_PATH := "user://dino_settings.cfg"
var language: String = "en"
var graphics_quality: int = 2 # Default to high quality; adaptive scaling protects mobile performance.
var runtime_graphics_quality: int = 2 # Automatically adapts below the selected ceiling
var master_volume: float = 0.8
var ui_scale: float = 1.0
var camera_fov: float = 70.0
var _low_fps_seconds: float = 0.0
var _high_fps_seconds: float = 0.0
var _config := ConfigFile.new()

const TEXT := {
    "en": {
        "title":"DINO: LOST ISLAND HELL", "subtitle":"SURVIVE THE LOST ISLAND",
        "start":"NEW GAME", "continue":"CONTINUE", "stages":"CAMPAIGN SELECT",
        "settings":"SETTINGS", "exit":"EXIT", "back":"BACK",
        "quality":"GRAPHICS QUALITY", "low":"LOW", "medium":"MEDIUM", "high":"HIGH",
        "language":"LANGUAGE", "english":"ENGLISH", "persian":"فارسی",
        "volume":"MASTER VOLUME", "apply":"APPLY", "settings_title":"GAME SETTINGS",
        "health":"HEALTH", "ammo":"AMMO", "objective":"OBJECTIVE: ",
        "next":"NEXT STAGE", "menu":"CAMPAIGN MENU", "victory":"MISSION COMPLETE",
        "locked":"LOCKED", "unlocked":"UNLOCKED", "campaign":"CAMPAIGN SELECT / SIX SECTORS"
    },
    "fa": {
        "title":"داینو: جزیره گمشده - جهنم", "subtitle":"برای بقا در جزیره گمشده بجنگید",
        "start":"شروع بازی جدید", "continue":"ادامه بازی", "stages":"انتخاب مراحل",
        "settings":"تنظیمات", "exit":"خروج", "back":"بازگشت",
        "quality":"کیفیت گرافیک", "low":"پایین", "medium":"متوسط", "high":"بالا",
        "language":"زبان", "english":"English", "persian":"فارسی",
        "volume":"صدای اصلی", "apply":"اعمال", "settings_title":"تنظیمات بازی",
        "health":"سلامتی", "ammo":"مهمات", "objective":"هدف: ",
        "next":"مرحله بعد", "menu":"منوی مراحل", "victory":"ماموریت کامل شد",
        "locked":"قفل", "unlocked":"باز", "campaign":"انتخاب مراحل / شش منطقه"
    }
}

func _ready() -> void:
    _config.load(SAVE_PATH)
    language = String(_config.get_value("game", "language", "en"))
    graphics_quality = clampi(int(_config.get_value("game", "graphics_quality", 2)), 0, 2)
    runtime_graphics_quality = graphics_quality
    master_volume = clampf(float(_config.get_value("audio", "master_volume", 0.8)), 0.0, 1.0)
    ui_scale = clampf(float(_config.get_value("display", "ui_scale", 1.0)), 0.8, 1.35)
    camera_fov = clampf(float(_config.get_value("display", "camera_fov", 70.0)), 55.0, 90.0)
    _apply_volume()
    get_tree().node_added.connect(_on_node_added)
    call_deferred("apply_graphics")
    call_deferred("apply_camera_fov")

func localized(english: String, persian: String) -> String:
    return persian if language == "fa" else english

func text(key: String) -> String:
    var dictionary: Dictionary = TEXT.get(language, TEXT["en"])
    return String(dictionary.get(key, TEXT["en"].get(key, key)))

func set_language(value: String) -> void:
    language = "fa" if value == "fa" else "en"
    _save()

func set_graphics_quality(value: int) -> void:
    graphics_quality = clampi(value, 0, 2)
    runtime_graphics_quality = graphics_quality
    apply_graphics()
    _save()

func _process(delta: float) -> void:
    # Adaptive quality uses long hysteresis windows to avoid visual oscillation.
    if not OS.has_feature("mobile") or graphics_quality == 0:
        return
    var fps := Engine.get_frames_per_second()
    if fps > 0 and fps < 28:
        _low_fps_seconds += delta
        _high_fps_seconds = 0.0
        if _low_fps_seconds >= 3.0 and runtime_graphics_quality > 0:
            runtime_graphics_quality -= 1
            _low_fps_seconds = 0.0
            apply_graphics()
            print("ADAPTIVE GRAPHICS: reduced runtime quality to ", runtime_graphics_quality, " after sustained low FPS")
    elif fps >= 52:
        _high_fps_seconds += delta
        _low_fps_seconds = 0.0
        if _high_fps_seconds >= 12.0 and runtime_graphics_quality < graphics_quality:
            runtime_graphics_quality += 1
            _high_fps_seconds = 0.0
            apply_graphics()
            print("ADAPTIVE GRAPHICS: raised runtime quality to ", runtime_graphics_quality, " after sustained headroom")
    else:
        _low_fps_seconds = 0.0
        _high_fps_seconds = 0.0

func set_ui_scale(value: float) -> void:
    ui_scale = clampf(value, 0.8, 1.35)
    for node in get_tree().get_nodes_in_group("hud"):
        if node.has_method("apply_ui_scale"):
            node.call("apply_ui_scale")
    for node in get_tree().get_nodes_in_group("main_menu"):
        if node.has_method("apply_ui_scale"):
            node.call("apply_ui_scale")
    for node in get_tree().get_nodes_in_group("mobile_controls"):
        if node.has_method("apply_ui_scale"):
            node.call("apply_ui_scale")
    _save()

func set_camera_fov(value: float) -> void:
    camera_fov = clampf(value, 55.0, 90.0)
    apply_camera_fov()
    _save()

func apply_camera_fov() -> void:
    for player in get_tree().get_nodes_in_group("player"):
        var camera := player.get_node_or_null("Head/Camera3D") as Camera3D
        if camera != null:
            camera.fov = camera_fov

func set_master_volume(value: float) -> void:
    master_volume = clampf(value, 0.0, 1.0)
    _apply_volume()
    _save()

func _apply_volume() -> void:
    var bus := AudioServer.get_bus_index("Master")
    if bus >= 0:
        AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
        AudioServer.set_bus_mute(bus, master_volume <= 0.001)

func _on_node_added(node: Node) -> void:
    if node is WorldEnvironment or node is DirectionalLight3D:
        call_deferred("apply_graphics")

func apply_graphics() -> void:
    var scene := get_tree().current_scene
    if not is_instance_valid(scene):
        return
    var quality := clampi(runtime_graphics_quality, 0, graphics_quality)
    var shadows := quality >= 1
    var high_effects := quality >= 2
    get_viewport().mesh_lod_threshold = [2.4, 1.5, 1.0][quality]
    for node in scene.find_children("*", "DirectionalLight3D", true, false):
        (node as DirectionalLight3D).shadow_enabled = shadows
    for node in scene.find_children("*", "WorldEnvironment", true, false):
        var world := node as WorldEnvironment
        if world.environment != null:
            world.environment.glow_enabled = high_effects
            world.environment.fog_enabled = quality >= 1
            # Keep scene-authored exposure stable. Adaptive quality may toggle
            # expensive effects, but must never darken or brighten the sky later.
    for forest in get_tree().get_nodes_in_group("forest_generator"):
        if is_instance_valid(forest):
            forest.set("tree_count", maxi(30, int(92.0 * [0.55, 0.8, 1.0][quality])))
            forest.set("undergrowth_count", maxi(20, int(52.0 * [0.55, 0.8, 1.0][quality])))

func _save() -> void:
    _config.set_value("game", "language", language)
    _config.set_value("game", "graphics_quality", graphics_quality)
    _config.set_value("audio", "master_volume", master_volume)
    _config.set_value("display", "ui_scale", ui_scale)
    _config.set_value("display", "camera_fov", camera_fov)
    _config.save(SAVE_PATH)
