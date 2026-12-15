extends Node

const SAVE_PATH := "user://dino_campaign.cfg"
const LAST_STAGE := 6
var current_stage: int = 1
var highest_unlocked_stage: int = 1
var _transition_in_progress: bool = false

func _ready() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) == OK:
        highest_unlocked_stage = clampi(int(config.get_value("campaign", "highest_unlocked_stage", 1)), 1, LAST_STAGE)

func is_unlocked(stage: int) -> bool:
    return stage >= 1 and stage <= highest_unlocked_stage

func start_stage(stage: int) -> void:
    if _transition_in_progress:
        return
    if not is_unlocked(stage):
        push_warning("Campaign stage is still locked: %d" % stage)
        return
    var requested_stage := clampi(stage, 1, LAST_STAGE)
    var scene_path := "res://scenes/Level%02d.tscn" % requested_stage
    if not ResourceLoader.exists(scene_path):
        push_error("Campaign stage scene is missing: " + scene_path)
        return
    _transition_in_progress = true
    current_stage = requested_stage
    var error := get_tree().change_scene_to_file(scene_path)
    if error != OK:
        _transition_in_progress = false
        push_error("Could not load campaign stage %d (error %d): %s" % [requested_stage, error, scene_path])
    else:
        # SceneTree in Godot 4.3 has no scene_changed signal; release the
        # input lock after the scheduled scene swap has had time to complete.
        get_tree().create_timer(0.8).timeout.connect(_release_transition_lock)

func _release_transition_lock() -> void:
    _transition_in_progress = false

func complete_current_stage() -> void:
    current_stage = clampi(current_stage, 1, LAST_STAGE)
    highest_unlocked_stage = maxi(highest_unlocked_stage, mini(current_stage + 1, LAST_STAGE))
    var config := ConfigFile.new()
    config.set_value("campaign", "highest_unlocked_stage", highest_unlocked_stage)
    var error := config.save(SAVE_PATH)
    if error != OK:
        push_warning("Campaign progress could not be saved.")

func return_to_menu() -> void:
    get_tree().change_scene_to_file("res://scenes/StageSelect.tscn")
