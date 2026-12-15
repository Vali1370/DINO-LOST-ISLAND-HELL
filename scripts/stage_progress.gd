extends Node

const SAVE_PATH := "user://dino_campaign.cfg"
const LAST_STAGE := 6
var current_stage: int = 1
var highest_unlocked_stage: int = 1

func _ready() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) == OK:
        highest_unlocked_stage = clampi(int(config.get_value("campaign", "highest_unlocked_stage", 1)), 1, LAST_STAGE)

func is_unlocked(stage: int) -> bool:
    return stage >= 1 and stage <= highest_unlocked_stage

func start_stage(stage: int) -> void:
    if not is_unlocked(stage):
        return
    current_stage = clampi(stage, 1, LAST_STAGE)
    var scene_path := "res://scenes/Level%02d.tscn" % current_stage
    var error := get_tree().change_scene_to_file(scene_path)
    if error != OK:
        push_error("Could not load campaign stage: " + scene_path)

func complete_current_stage() -> void:
    highest_unlocked_stage = maxi(highest_unlocked_stage, mini(current_stage + 1, LAST_STAGE))
    var config := ConfigFile.new()
    config.set_value("campaign", "highest_unlocked_stage", highest_unlocked_stage)
    var error := config.save(SAVE_PATH)
    if error != OK:
        push_warning("Campaign progress could not be saved.")

func return_to_menu() -> void:
    get_tree().change_scene_to_file("res://scenes/StageSelect.tscn")
