extends Node3D

var has_keycard: bool = false
var required_boss_defeated: bool = false
@export_range(1, 6) var stage_number: int = 1
var hud: Node

func _ready() -> void:
    # Keep the campaign singleton synchronized even when a level is launched directly.
    StageProgress.current_stage = clampi(stage_number, 1, StageProgress.LAST_STAGE)
    _expand_stage_play_area()
    call_deferred("_setup_mission")

func _expand_stage_play_area() -> void:
    var stage_scales := [1.35, 1.55, 1.45, 1.70, 1.65, 1.85]
    var factor: float = stage_scales[clampi(stage_number - 1, 0, 5)]
    var ground_mesh := get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
    var ground_collision := get_node_or_null("Ground/CollisionShape3D") as CollisionShape3D
    if ground_mesh != null:
        ground_mesh.scale = Vector3(factor, 1.0, factor)
    if ground_collision != null:
        ground_collision.scale = Vector3(factor, 1.0, factor)

func _setup_mission() -> void:
    hud = get_tree().get_first_node_in_group("hud")
    _spawn_stage_dinosaurs()
    _create_stage_landmarks()
    # The HUD's first deferred lookup can run before this controller creates the boss.
    # Retry after stage-specific enemies have been added so the boss health bar connects.
    if is_instance_valid(hud) and hud.has_method("_connect_crimson"):
        hud.call_deferred("_connect_crimson")
    _create_keycard()
    _create_exit_gate()
    _create_research_facility()
    _create_perimeter_fence()
    if is_instance_valid(hud) and hud.has_method("set_objective"):
        hud.show_stage_title(CampaignStory.title(stage_number))
        hud.set_objective(CampaignStory.objective(stage_number))
        hud.show_briefing(CampaignStory.title(stage_number), CampaignStory.intro(stage_number))


func _stage_title() -> String:
    return CampaignStory.title(stage_number)

func _spawn_stage_dinosaurs() -> void:
    var enemy_scene := load("res://scenes/DinosaurEnemy.tscn") as PackedScene
    if enemy_scene == null:
        push_error("DinosaurEnemy.tscn could not be loaded.")
        return
    var roster: Array[Dictionary] = []
    match stage_number:
        1:
            roster = [
                {"path": "res://assets/dinosaurs/velociraptor.glb", "pos": Vector3(-5, 0, -13), "scale": 1.0, "height": 1.8, "speed": 3.4},
                {"path": "res://assets/dinosaurs/expanded/compsognathus.glb", "pos": Vector3(6, 0, -25), "scale": 1.0, "height": 0.65, "speed": 3.6}
            ]
        2:
            roster = [
                {"path": "res://assets/dinosaurs/showcase/triceratops.glb", "pos": Vector3(-10, 0, -22), "scale": 1.0, "height": 2.91, "speed": 2.7},
                {"path": "res://assets/dinosaurs/showcase/stegosaurus.glb", "pos": Vector3(10, 0, -32), "scale": 1.0, "height": 3.37, "speed": 2.8},
                {"path": "res://assets/dinosaurs/showcase/brachiosaurus.glb", "pos": Vector3(0, 0, -45), "scale": 1.0, "height": 4.2, "speed": 2.5}
            ]
        3:
            roster = [
                {"path": "res://assets/dinosaurs/velociraptor.glb", "pos": Vector3(-5, 0, -17), "scale": 1.0, "height": 1.8, "speed": 3.8},
                {"path": "res://assets/dinosaurs/expanded/deinonychus.glb", "pos": Vector3(7, 0, -28), "scale": 1.0, "height": 1.5, "speed": 3.8}
            ]
        4:
            roster = [
                {"path": "res://assets/dinosaurs/expanded/spinosaurus.glb", "pos": Vector3(-9, 0, -36), "scale": 1.0, "height": 4.0, "speed": 2.3},
                {"path": "res://assets/dinosaurs/showcase/ankylosaurus.glb", "pos": Vector3(8, 0, -25), "scale": 1.0, "height": 2.4, "speed": 2.8},
                {"path": "res://assets/dinosaurs/expanded/compsognathus.glb", "pos": Vector3(2, 0, -47), "scale": 1.0, "height": 0.65, "speed": 3.5}
            ]
        5:
            roster = [
                {"path": "res://assets/dinosaurs/showcase/parasaurolophus.glb", "pos": Vector3(0, 0, -48), "scale": 1.0, "height": 3.4, "speed": 3.0},
                {"path": "res://assets/dinosaurs/expanded/carnotaurus.glb", "pos": Vector3(-7, 0, -20), "scale": 1.0, "height": 3.2, "speed": 3.7},
                {"path": "res://assets/dinosaurs/expanded/utahraptor.glb", "pos": Vector3(8, 0, -30), "scale": 1.0, "height": 1.8, "speed": 3.7}
            ]
        6:
            roster = [
                {"path": "res://assets/dinosaurs/showcase/tyrannosaurus-rex.glb", "pos": Vector3(0, 0, -48), "scale": 1.0, "height": 4.33, "speed": 3.2},
                {"path": "res://assets/dinosaurs/expanded/giganotosaurus.glb", "pos": Vector3(-8, 0, -22), "scale": 1.0, "height": 4.1, "speed": 3.8},
                {"path": "res://assets/dinosaurs/expanded/dilophosaurus.glb", "pos": Vector3(8, 0, -31), "scale": 1.0, "height": 2.0, "speed": 3.8}
            ]
    for entry in roster:
        var enemy := enemy_scene.instantiate() as CharacterBody3D
        enemy.name = "Stage%d_%s" % [stage_number, String(entry["path"]).get_file().get_basename()]
        enemy.position = entry["pos"]
        enemy.set("model_path", entry["path"])
        enemy.set("model_scale", float(entry.get("scale", 1.0)))
        enemy.set("target_height_meters", float(entry.get("height", 1.8)))
        enemy.set("move_speed", float(entry["speed"]))
        enemy.set("detection_range", 30.0)
        enemy.set("attack_damage", 10.0 + float(stage_number) * 1.5)
        add_child(enemy)
    if stage_number == 3 or stage_number == 6:
        var boss_scene := load("res://scenes/CrimsonBiofiend.tscn") as PackedScene
        if boss_scene != null:
            var boss := boss_scene.instantiate() as Node3D
            boss.name = "CrimsonBiofiend_Stage%d" % stage_number
            boss.position = Vector3(18 if stage_number == 3 else 0, 0, -30 if stage_number == 3 else -40)
            add_child(boss)
            if boss.has_signal("defeated"):
                boss.defeated.connect(_on_required_boss_defeated)


func _create_stage_landmarks() -> void:
    var landmark_script := load("res://scripts/stage_landmarks.gd") as Script
    if landmark_script == null:
        push_error("Stage landmark generator could not be loaded.")
        return
    var landmarks := Node3D.new()
    landmarks.name = "StageLandmarks"
    landmarks.set_script(landmark_script)
    landmarks.set("stage_number", stage_number)
    add_child(landmarks)

func _make_material(color: Color, metallic_value: float = 0.0, roughness_value: float = 0.8, glow: bool = false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic_value
    material.roughness = roughness_value
    if glow:
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 1.4
    return material

func _add_box(parent: Node3D, node_name: String, dimensions: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    instance.mesh = mesh
    instance.position = position
    instance.material_override = material
    parent.add_child(instance)

    # Every solid architectural mesh gets a matching primitive collider.
    # Gate frame bodies are siblings of the Area3D so the trigger volume stays non-blocking.
    var collider_owner: Node3D = parent
    var collider_position := position
    if parent is Area3D:
        collider_owner = self
        collider_position = (parent as Area3D).position + position
    var solid_body := StaticBody3D.new()
    solid_body.name = node_name + "Collider"
    solid_body.position = collider_position
    var solid_shape := CollisionShape3D.new()
    var box_shape := BoxShape3D.new()
    box_shape.size = dimensions * 0.94
    solid_shape.shape = box_shape
    solid_body.add_child(solid_shape)
    collider_owner.add_child(solid_body)
    return instance

func _create_keycard() -> void:
    var pickup := Area3D.new()
    pickup.name = "MissionArtifact"
    var artifact_positions := [
        Vector3(20.0, 0.9, -42.0), Vector3(27.0, 0.9, -35.0),
        Vector3(0.0, 0.9, -20.0), Vector3(27.0, 0.9, -25.0),
        Vector3(27.0, 0.9, -15.0), Vector3(-18.0, 0.9, -46.0)
    ]
    pickup.position = artifact_positions[clampi(stage_number - 1, 0, 5)]
    pickup.collision_layer = 0
    pickup.collision_mask = 1
    var shape := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 1.25
    shape.shape = sphere
    pickup.add_child(shape)
    var card := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.42, 0.06, 0.28)
    card.mesh = mesh
    var artifact_colors := [
        Color(0.12, 0.72, 0.82), Color(0.22, 0.85, 0.35),
        Color(0.78, 0.24, 0.12), Color(0.15, 0.62, 0.78),
        Color(0.92, 0.55, 0.12), Color(0.82, 0.12, 0.28)
    ]
    card.material_override = _make_material(artifact_colors[clampi(stage_number - 1, 0, 5)], 0.55, 0.25, true)
    var artifact_label := Label3D.new()
    artifact_label.text = CampaignStory.artifact_name(stage_number)
    artifact_label.font_size = 24
    artifact_label.pixel_size = 0.004
    artifact_label.position = Vector3(0.0, 0.32, 0.0)
    card.add_child(artifact_label)
    card.rotation_degrees = Vector3(18, 0, 12)
    pickup.add_child(card)
    var beacon := OmniLight3D.new()
    beacon.light_color = Color(0.08, 0.8, 1.0)
    beacon.light_energy = 1.1
    beacon.omni_range = 4.5
    beacon.position.y = 0.4
    pickup.add_child(beacon)
    add_child(pickup)
    var hover := create_tween().set_loops()
    hover.tween_property(card, "position:y", 0.22, 0.75).set_trans(Tween.TRANS_SINE)
    hover.tween_property(card, "position:y", -0.05, 0.75).set_trans(Tween.TRANS_SINE)
    pickup.body_entered.connect(_on_keycard_body_entered)

func _create_exit_gate() -> void:
    var gate := Area3D.new()
    gate.name = "ResearchFacilityExit"
    var exit_positions := [
        Vector3(-23.0, 1.0, -30.0), Vector3(-25.0, 1.0, -19.0),
        Vector3(0.0, 1.0, -54.0), Vector3(-18.0, 1.0, -43.0),
        Vector3(20.0, 1.0, -52.0), Vector3(22.0, 1.0, -12.0)
    ]
    gate.position = exit_positions[clampi(stage_number - 1, 0, 5)]
    gate.collision_layer = 0
    gate.collision_mask = 1
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(4.0, 2.4, 1.5)
    shape.shape = box
    gate.add_child(shape)
    var frame_material := _make_material(Color(0.19, 0.23, 0.22), 0.72, 0.38)
    var warning_material := _make_material(Color(0.9, 0.12, 0.035), 0.25, 0.3, true)
    _add_box(gate, "LeftSteelPost", Vector3(0.38, 3.2, 0.55), Vector3(-2.0, 0.5, 0.0), frame_material)
    _add_box(gate, "RightSteelPost", Vector3(0.38, 3.2, 0.55), Vector3(2.0, 0.5, 0.0), frame_material)
    _add_box(gate, "TopSteelBeam", Vector3(4.55, 0.4, 0.65), Vector3(0.0, 2.0, 0.0), frame_material)
    _add_box(gate, "SecurityPanel", Vector3(0.65, 0.8, 0.12), Vector3(1.45, 1.0, -0.38), warning_material)
    var lamp := OmniLight3D.new()
    lamp.light_color = Color(1.0, 0.12, 0.035)
    lamp.light_energy = 1.6
    lamp.omni_range = 5.0
    lamp.position = Vector3(0.0, 2.25, 0.0)
    gate.add_child(lamp)
    var destination_sign := Label3D.new()
    destination_sign.text = CampaignStory.exit_objective(stage_number).to_upper()
    destination_sign.font_size = 22
    destination_sign.pixel_size = 0.006
    destination_sign.position = Vector3(0.0, 2.65, -0.42)
    destination_sign.modulate = Color(0.88, 0.78, 0.48)
    gate.add_child(destination_sign)
    add_child(gate)
    gate.body_entered.connect(_on_exit_body_entered)

func _create_research_facility() -> void:
    var building := Node3D.new()
    building.name = "AbandonedResearchFacility"
    building.position = Vector3(0.0, 0.0, -29.0)
    add_child(building)
    var concrete := _make_material(Color(0.22, 0.25, 0.23), 0.12, 0.92)
    var dark_concrete := _make_material(Color(0.075, 0.09, 0.085), 0.18, 0.8)
    var glass := _make_material(Color(0.035, 0.14, 0.16, 0.9), 0.72, 0.2, true)
    var hazard := _make_material(Color(0.82, 0.48, 0.08), 0.35, 0.55)
    _add_box(building, "MainLeftWall", Vector3(5.2, 5.4, 0.8), Vector3(-5.4, 2.7, 0.0), concrete)
    _add_box(building, "MainRightWall", Vector3(5.2, 5.4, 0.8), Vector3(5.4, 2.7, 0.0), concrete)
    _add_box(building, "EntranceLintel", Vector3(5.6, 1.1, 0.9), Vector3(0.0, 5.05, 0.0), concrete)
    _add_box(building, "Roof", Vector3(12.0, 0.55, 9.0), Vector3(0.0, 5.65, 3.8), dark_concrete)
    _add_box(building, "LeftSideWall", Vector3(0.8, 5.4, 8.0), Vector3(-11.4, 2.7, 3.6), dark_concrete)
    _add_box(building, "RightSideWall", Vector3(0.8, 5.4, 8.0), Vector3(11.4, 2.7, 3.6), dark_concrete)
    _add_box(building, "EntranceGlassLeft", Vector3(2.0, 2.8, 0.12), Vector3(-2.9, 2.5, -0.43), glass)
    _add_box(building, "EntranceGlassRight", Vector3(2.0, 2.8, 0.12), Vector3(2.9, 2.5, -0.43), glass)
    _add_box(building, "HazardStripe", Vector3(3.7, 0.18, 0.08), Vector3(0.0, 1.0, -0.5), hazard)
    _add_box(building, "FacilitySign", Vector3(4.0, 0.72, 0.12), Vector3(0.0, 4.35, -0.53), dark_concrete)
    var sign_label := Label3D.new()
    sign_label.text = "GENETICS RESEARCH  /  SECTOR 04"
    sign_label.font_size = 30
    sign_label.pixel_size = 0.008
    sign_label.position = Vector3(0.0, 4.35, -0.62)
    sign_label.modulate = Color(0.72, 0.84, 0.75)
    building.add_child(sign_label)
    var light := OmniLight3D.new()
    light.light_color = Color(0.38, 0.72, 0.65)
    light.light_energy = 2.0
    light.omni_range = 10.0
    light.position = Vector3(0.0, 4.5, -1.2)
    building.add_child(light)

func _create_perimeter_fence() -> void:
    var fence_material := _make_material(Color(0.12, 0.16, 0.15), 0.82, 0.42)
    for side in [-1.0, 1.0]:
        for index in range(9):
            var z := -5.0 - float(index) * 3.0
            var post := _add_box(self, "FencePost", Vector3(0.14, 2.1, 0.14), Vector3(side * 7.0, 1.05, z), fence_material)
            post.rotation.z = deg_to_rad(side * 3.0)
        _add_box(self, "FenceRail", Vector3(0.12, 0.12, 27.0), Vector3(side * 7.0, 1.6, -17.0), fence_material)
        _add_box(self, "FenceRailLow", Vector3(0.12, 0.12, 27.0), Vector3(side * 7.0, 0.55, -17.0), fence_material)

func _on_keycard_body_entered(body: Node3D) -> void:
    if not body.is_in_group("player") or has_keycard:
        return
    has_keycard = true
    var pickup := get_node_or_null("MissionArtifact")
    if is_instance_valid(pickup):
        pickup.queue_free()
    if is_instance_valid(hud) and hud.has_method("set_objective"):
        hud.set_objective(CampaignStory.exit_objective(stage_number))
        hud.show_message(CampaignStory.pickup_message(stage_number))

func _on_exit_body_entered(body: Node3D) -> void:
    if not body.is_in_group("player"):
        return
    if not has_keycard:
        if is_instance_valid(hud) and hud.has_method("show_message"):
            hud.show_message(GameSettings.localized("OBJECTIVE ITEM REQUIRED", "ابتدا وسیلهٔ مأموریت را پیدا کنید"))
        return
    if (stage_number == 3 or stage_number == 6) and not required_boss_defeated:
        if is_instance_valid(hud) and hud.has_method("show_message"):
            hud.show_message(GameSettings.localized("DEFEAT THE PROTOTYPE GUARDIAN FIRST", "ابتدا نگهبان آزمایشی را شکست دهید"))
        return
    if is_instance_valid(hud) and hud.has_method("show_victory"):
        hud.show_victory()
    elif has_node("/root/StageProgress"):
        StageProgress.complete_current_stage()
    body.set_physics_process(false)

func _on_required_boss_defeated() -> void:
    required_boss_defeated = true
    if is_instance_valid(hud) and hud.has_method("show_message"):
        hud.show_message(GameSettings.localized("PROTOTYPE GUARDIAN NEUTRALIZED - EXIT UNLOCKED", "نگهبان آزمایشی نابود شد؛ مسیر خروج باز است"))
