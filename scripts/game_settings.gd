extends Node

const SAVE_PATH := "user://dino_settings.cfg"
var language: String = "en"
var graphics_quality: int = 1 # 0 low, 1 medium, 2 high
var master_volume: float = 0.8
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
    graphics_quality = clampi(int(_config.get_value("game", "graphics_quality", 1)), 0, 2)
    master_volume = clampf(float(_config.get_value("audio", "master_volume", 0.8)), 0.0, 1.0)
    _apply_volume()
    get_tree().node_added.connect(_on_node_added)
    call_deferred("apply_graphics")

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
    apply_graphics()
    _save()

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
    var shadows := graphics_quality >= 1
    var high_effects := graphics_quality >= 2
    for node in scene.find_children("*", "DirectionalLight3D", true, false):
        (node as DirectionalLight3D).shadow_enabled = shadows
    for node in scene.find_children("*", "WorldEnvironment", true, false):
        var world := node as WorldEnvironment
        if world.environment != null:
            world.environment.glow_enabled = high_effects
            world.environment.fog_enabled = graphics_quality >= 1
            world.environment.tonemap_exposure = 1.05 if graphics_quality == 0 else (1.12 if graphics_quality == 1 else 1.18)
    for forest in get_tree().get_nodes_in_group("forest_generator"):
        if is_instance_valid(forest):
            forest.set("tree_count", maxi(30, int(92.0 * [0.55, 0.8, 1.0][graphics_quality])))
            forest.set("undergrowth_count", maxi(20, int(52.0 * [0.55, 0.8, 1.0][graphics_quality])))

func _save() -> void:
    _config.set_value("game", "language", language)
    _config.set_value("game", "graphics_quality", graphics_quality)
    _config.set_value("audio", "master_volume", master_volume)
    _config.save(SAVE_PATH)
