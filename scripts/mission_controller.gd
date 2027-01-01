extends Node3D

var has_keycard: bool = false
@export_range(1, 6) var stage_number: int = 1
var hud: Node
var _underground_ambush_spawned: bool = false
var _research_building: Node3D
var _lab_hatch_cover: MeshInstance3D
var _lab_hatch_collision: CollisionShape3D

func _ready() -> void:
    # Keep the campaign singleton synchronized even when a level is launched directly.
    StageProgress.current_stage = clampi(stage_number, 1, StageProgress.LAST_STAGE)
    _expand_stage_play_area()
    call_deferred("_setup_mission")

func _expand_stage_play_area() -> void:
    var stage_scales := [3.75, 3.83, 3.79, 3.93, 3.89, 3.99]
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
    if stage_number == 3:
        _cut_ground_opening()
    _create_keycard()
    _create_exit_gate()
    _create_research_facility()
    _create_perimeter_fence()
    _spawn_player_vehicle()
    _spawn_companions()
    if is_instance_valid(hud) and hud.has_method("set_objective"):
        hud.show_stage_title(CampaignStory.title(stage_number))
        hud.set_objective(CampaignStory.objective(stage_number))
        hud.show_briefing(CampaignStory.title(stage_number), CampaignStory.intro(stage_number))


func _spawn_player_vehicle() -> void:
    var player := get_tree().get_first_node_in_group("player") as Node3D
    var packed := load("res://scenes/Vehicle4x4.tscn") as PackedScene
    if player == null or packed == null:
        push_warning("The 4x4 vehicle could not be spawned: player or scene is missing.")
        return
    var vehicle := packed.instantiate() as CharacterBody3D
    vehicle.name = "PlayerLightUtility4x4"
    vehicle.position = player.position + Vector3(7.0, 0.0, 8.0)
    add_child(vehicle)


func _spawn_companions() -> void:
    var player := get_tree().get_first_node_in_group("player") as Node3D
    var packed := load("res://scenes/Companion.tscn") as PackedScene
    if player == null or packed == null:
        push_warning("The companion squad could not be spawned: player or scene is missing.")
        return
    var squad: Array[Dictionary] = [
        {"name": "Squad_CombatEngineer", "model": "res://assets/third_party/soldiers/soldiers/combat-engineer.glb", "offset": Vector2(-3.2, 4.0), "position": Vector3(-3.0, 0.0, 4.0)},
        {"name": "Squad_FieldOfficer", "model": "res://assets/third_party/soldiers/soldiers/field-officer.glb", "offset": Vector2(3.2, 4.0), "position": Vector3(3.0, 0.0, 4.0)}
    ]
    for member in squad:
        var companion := packed.instantiate() as CharacterBody3D
        companion.name = String(member["name"])
        companion.set("model_path", String(member["model"]))
        companion.set("follow_offset", member["offset"])
        companion.position = player.position + member["position"]
        add_child(companion)
        if is_instance_valid(hud) and hud.has_method("register_companion"):
            hud.register_companion(companion)


func _stage_title() -> String:
    return CampaignStory.title(stage_number)

func _expand_island_dinosaur_roster(roster: Array[Dictionary]) -> void:
    if roster.is_empty():
        return
    # Add wildlife habitats around the outer island instead of clustering every
    # animal beside the opening objective. Reuse each stage's own species roster.
    # Scale wildlife population with the selected graphics preset so the
    # island feels populated without overwhelming mid-range Android devices.
    var quality := 2
    if is_instance_valid(GameSettings):
        quality = clampi(GameSettings.runtime_graphics_quality, 0, 2)
    var habitat_points := [
        Vector3(-92, 0, -88), Vector3(88, 0, -96),
        Vector3(-112, 0, 18), Vector3(106, 0, 24),
        Vector3(-78, 0, 112), Vector3(82, 0, 118),
        Vector3(-145, 0, -18), Vector3(142, 0, -28)
    ]
    var habitat_count: int = [2, 4, 8][quality]
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    for index in range(habitat_count):
        var source: Dictionary = roster[index % roster.size()].duplicate()
        var base: Vector3 = habitat_points[index]
        source["pos"] = base + Vector3(rng.randf_range(-12.0, 12.0), 0.0, rng.randf_range(-12.0, 12.0))
        source["scale"] = rng.randf_range(1.12, 1.32)
        source["height"] = float(source.get("height", 1.8)) * float(source["scale"])
        source["speed"] = float(source.get("speed", 3.0)) * 0.82
        roster.append(source)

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
    _expand_island_dinosaur_roster(roster)
    for entry in roster:
        var enemy := enemy_scene.instantiate() as CharacterBody3D
        enemy.name = "Stage%d_%s" % [stage_number, String(entry["path"]).get_file().get_basename()]
        enemy.position = entry["pos"]
        enemy.set("model_path", entry["path"])
        enemy.set("model_scale", float(entry.get("scale", 1.0)))
        enemy.set("target_height_meters", float(entry.get("height", 1.8)))
        enemy.set("move_speed", float(entry["speed"]))
        enemy.set("detection_range", 38.0)
        enemy.set("alert_distance", 11.0)
        enemy.set("max_health", 360.0 + float(stage_number) * 35.0)
        enemy.set("health", 360.0 + float(stage_number) * 35.0)
        enemy.set("attack_damage", 12.0 + float(stage_number) * 1.5)
        add_child(enemy)
    if stage_number in [2, 4, 5, 6]:
        _spawn_pteranodon_flyby()


func _spawn_pteranodon_flyby() -> void:
    var flying_scene := load("res://scenes/PteranodonFlyby.tscn") as PackedScene
    if flying_scene == null:
        push_error("Pteranodon flyby scene could not be loaded.")
        return
    # A small flock crosses the valley on offset patrol paths.
    for flyer_index in range(2):
        var flyer := flying_scene.instantiate() as Node3D
        flyer.name = "PteranodonFlyby_%02d" % flyer_index
        var side_offset := -8.0 if flyer_index == 0 else 8.0
        flyer.set("flight_center", Vector3(side_offset, 0.0, -30.0))
        flyer.set("flight_radius", 24.0 + float(flyer_index) * 4.0)
        flyer.set("flight_altitude", 14.0 + float(flyer_index) * 2.0 if stage_number == 2 else 16.0 + float(flyer_index) * 2.0)
        add_child(flyer)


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
    solid_body.collision_layer = 1
    solid_body.collision_mask = 1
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
        Vector3(-23.0, 1.0, -37.0), Vector3(27.0, 0.9, -35.0),
        Vector3(0.0, -7.0, -25.0), Vector3(27.0, 0.9, -25.0),
        Vector3(34.0, 0.9, -11.0), Vector3(-18.0, 0.9, -46.0)
    ]
    pickup.position = artifact_positions[clampi(stage_number - 1, 0, 5)]
    pickup.collision_layer = 0
    pickup.collision_mask = 1
    var shape := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 1.55 if stage_number == 1 else 1.25
    shape.shape = sphere
    pickup.add_child(shape)

    var visual := Node3D.new()
    visual.name = "ArtifactVisual"
    pickup.add_child(visual)
    var artifact_colors := [
        Color(0.12, 0.72, 0.92), Color(0.22, 0.85, 0.35),
        Color(0.78, 0.24, 0.12), Color(0.15, 0.62, 0.78),
        Color(0.92, 0.55, 0.12), Color(0.82, 0.12, 0.28)
    ]
    var artifact_material := _make_material(artifact_colors[clampi(stage_number - 1, 0, 5)], 0.55, 0.25, true)

    if stage_number == 1:
        # The field radio module is a readable 3D prop beside the wreck,
        # not a tiny card hidden inside the transport body.
        var radio_body := MeshInstance3D.new()
        radio_body.name = "FieldRadioModule"
        var radio_mesh := BoxMesh.new()
        radio_mesh.size = Vector3(0.82, 0.42, 0.58)
        radio_body.mesh = radio_mesh
        radio_body.material_override = _make_material(Color(0.075, 0.12, 0.14), 0.78, 0.28)
        visual.add_child(radio_body)

        var radio_top := MeshInstance3D.new()
        radio_top.name = "RadioDisplay"
        var display_mesh := BoxMesh.new()
        display_mesh.size = Vector3(0.48, 0.06, 0.32)
        radio_top.mesh = display_mesh
        radio_top.position = Vector3(0.0, 0.24, 0.0)
        radio_top.material_override = artifact_material
        visual.add_child(radio_top)

        var antenna := MeshInstance3D.new()
        antenna.name = "RadioAntenna"
        var antenna_mesh := CylinderMesh.new()
        antenna_mesh.top_radius = 0.025
        antenna_mesh.bottom_radius = 0.045
        antenna_mesh.height = 0.9
        antenna.mesh = antenna_mesh
        antenna.position = Vector3(0.29, 0.62, -0.18)
        antenna.rotation_degrees.z = -8.0
        antenna.material_override = _make_material(Color(0.64, 0.72, 0.74), 0.82, 0.25)
        visual.add_child(antenna)

        for led_index in range(3):
            var led := MeshInstance3D.new()
            var led_mesh := SphereMesh.new()
            led_mesh.radius = 0.055
            led_mesh.height = 0.11
            led.mesh = led_mesh
            led.position = Vector3(-0.2 + float(led_index) * 0.2, 0.27, 0.18)
            led.material_override = artifact_material
            visual.add_child(led)
    else:
        var card := MeshInstance3D.new()
        card.name = "MissionDataCard"
        var mesh := BoxMesh.new()
        mesh.size = Vector3(0.58, 0.09, 0.38)
        card.mesh = mesh
        card.material_override = artifact_material
        visual.add_child(card)

    var artifact_label := Label3D.new()
    artifact_label.text = CampaignStory.artifact_name(stage_number)
    artifact_label.font_size = 26 if stage_number == 1 else 24
    artifact_label.pixel_size = 0.005
    artifact_label.position = Vector3(0.0, 0.82 if stage_number == 1 else 0.42, 0.0)
    artifact_label.modulate = Color(0.9, 0.96, 1.0)
    visual.add_child(artifact_label)

    var beacon := OmniLight3D.new()
    beacon.light_color = Color(0.08, 0.78, 1.0)
    beacon.light_energy = 1.7 if stage_number == 1 else 1.1
    beacon.omni_range = 6.0 if stage_number == 1 else 4.5
    beacon.position.y = 0.55
    pickup.add_child(beacon)

    if stage_number == 1:
        # A tall, emissive signal mast makes the first mission pickup easy to
        # spot through the jungle canopy without changing its collision radius.
        var signal_material := _make_material(Color(0.035, 0.62, 0.92), 0.25, 0.22, true)
        var signal_beacon := MeshInstance3D.new()
        signal_beacon.name = "RadioSignalBeacon"
        var signal_mesh := CylinderMesh.new()
        signal_mesh.top_radius = 0.10
        signal_mesh.bottom_radius = 0.18
        signal_mesh.height = 5.4
        signal_mesh.radial_segments = 16
        signal_beacon.mesh = signal_mesh
        signal_beacon.position = Vector3(0.0, 3.05, 0.0)
        signal_beacon.material_override = signal_material
        signal_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        pickup.add_child(signal_beacon)

        var signal_halo := MeshInstance3D.new()
        signal_halo.name = "RadioSignalHalo"
        var halo_mesh := CylinderMesh.new()
        halo_mesh.top_radius = 1.18
        halo_mesh.bottom_radius = 1.18
        halo_mesh.height = 0.07
        halo_mesh.radial_segments = 32
        signal_halo.mesh = halo_mesh
        signal_halo.position.y = 0.08
        signal_halo.material_override = signal_material
        signal_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        pickup.add_child(signal_halo)

        var outer_halo := MeshInstance3D.new()
        outer_halo.name = "RadioSignalOuterHalo"
        var outer_halo_mesh := CylinderMesh.new()
        outer_halo_mesh.top_radius = 1.62
        outer_halo_mesh.bottom_radius = 1.62
        outer_halo_mesh.height = 0.035
        outer_halo_mesh.radial_segments = 40
        outer_halo.mesh = outer_halo_mesh
        outer_halo.position.y = 0.045
        outer_halo.material_override = _make_material(Color(0.025, 0.32, 0.72, 0.72), 0.18, 0.2, true)
        outer_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        pickup.add_child(outer_halo)

        var signal_label := Label3D.new()
        signal_label.name = "RadioSignalLabel"
        signal_label.text = "RADIO SIGNAL"
        signal_label.font_size = 34
        signal_label.pixel_size = 0.008
        signal_label.position = Vector3(0.0, 5.95, 0.0)
        signal_label.modulate = Color(0.42, 0.88, 1.0)
        pickup.add_child(signal_label)

        # Animated beacon pulse remains visible above foliage and gives the
        # player a clear visual landmark without adding physics or navigation cost.
        var beacon_pulse := pickup.create_tween().set_loops()
        beacon_pulse.tween_property(beacon, "light_energy", 2.4, 0.65).set_trans(Tween.TRANS_SINE)
        beacon_pulse.tween_property(beacon, "light_energy", 0.9, 0.65).set_trans(Tween.TRANS_SINE)
        var mast_pulse := signal_beacon.create_tween().set_loops()
        mast_pulse.tween_property(signal_beacon, "scale", Vector3(1.16, 1.0, 1.16), 0.8).set_trans(Tween.TRANS_SINE)
        mast_pulse.tween_property(signal_beacon, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_SINE)
        var halo_pulse := outer_halo.create_tween().set_loops()
        halo_pulse.tween_property(outer_halo, "scale", Vector3(1.16, 1.0, 1.16), 1.0).set_trans(Tween.TRANS_SINE)
        halo_pulse.tween_property(outer_halo, "scale", Vector3(0.88, 1.0, 0.88), 1.0).set_trans(Tween.TRANS_SINE)

        var supply_crate_material := _make_material(Color(0.13, 0.17, 0.16), 0.48, 0.82)
        _add_box(self, "FieldRadioSupplyCrate", Vector3(1.8, 0.75, 1.3), Vector3(14.0, 0.375, -44.0), supply_crate_material)

    add_child(pickup)

    var hover := create_tween().set_loops()
    hover.tween_property(visual, "position:y", 0.22, 0.75).set_trans(Tween.TRANS_SINE)
    hover.tween_property(visual, "position:y", -0.05, 0.75).set_trans(Tween.TRANS_SINE)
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
    # The abandoned genetics lab belongs only to Chapter 3. Spawning this
    # oversized structure in every chapter blocks the radio outpost and
    # distorts the intended layouts of Chapters 1, 2, 4, 5 and 6.
    if stage_number != 3:
        return
    var building := Node3D.new()
    building.name = "AbandonedResearchFacility"
    building.position = Vector3(0.0, 0.0, -29.0)
    add_child(building)
    _research_building = building

    var concrete := _make_material(Color(0.24, 0.28, 0.29), 0.18, 0.86)
    var dark_concrete := _make_material(Color(0.055, 0.075, 0.085), 0.32, 0.72)
    var glass := _make_material(Color(0.035, 0.22, 0.30, 0.88), 0.72, 0.18, true)
    var cyan := _make_material(Color(0.06, 0.68, 0.92), 0.3, 0.28, true)
    var hazard := _make_material(Color(0.95, 0.42, 0.055), 0.38, 0.46, true)

    # A complete, walk-in building: floor, four walls, roof and a clear doorway.
    if stage_number == 3:
        _add_box(building, "LabFloorWest", Vector3(7.2, 0.12, 16.0), Vector3(-5.4, -0.04, 0.0), concrete)
        # Leave a 3.2m square lift shaft through the east side of the main hall.
        _add_box(building, "LabFloorEastWestStrip", Vector3(2.0, 0.12, 16.0), Vector3(2.8, -0.04, 0.0), concrete)
        _add_box(building, "LabFloorEastEastStrip", Vector3(2.0, 0.12, 16.0), Vector3(8.0, -0.04, 0.0), concrete)
        _add_box(building, "LabFloorEastNorthStrip", Vector3(3.2, 0.12, 6.4), Vector3(5.4, -0.04, -4.8), concrete)
        _add_box(building, "LabFloorEastSouthStrip", Vector3(3.2, 0.12, 6.4), Vector3(5.4, -0.04, 4.8), concrete)
        _add_box(building, "LabFloorRear", Vector3(3.6, 0.12, 6.2), Vector3(0.0, -0.04, -4.9), concrete)
        _add_box(building, "LabFloorFront", Vector3(3.6, 0.12, 6.2), Vector3(0.0, -0.04, 4.9), concrete)
    else:
        _add_box(building, "LabFloor", Vector3(18.0, 0.12, 16.0), Vector3(0.0, -0.04, 0.0), concrete)

    # Leave proper passages from the central atrium into the three connected wings.
    _add_box(building, "LabRearWallWest", Vector3(5.8, 6.2, 0.7), Vector3(-6.1, 3.1, -8.0), concrete)
    _add_box(building, "LabRearWallEast", Vector3(5.8, 6.2, 0.7), Vector3(6.1, 3.1, -8.0), concrete)
    for side in [-1.0, 1.0]:
        _add_box(building, "LabSideWallNorth", Vector3(0.7, 6.2, 5.6), Vector3(side * 9.0, 3.1, -5.2), concrete)
        _add_box(building, "LabSideWallSouth", Vector3(0.7, 6.2, 5.6), Vector3(side * 9.0, 3.1, 5.2), concrete)
    _add_box(building, "LabFrontWallLeft", Vector3(5.5, 6.2, 0.7), Vector3(-6.25, 3.1, 8.0), concrete)
    _add_box(building, "LabFrontWallRight", Vector3(5.5, 6.2, 0.7), Vector3(6.25, 3.1, 8.0), concrete)
    _add_box(building, "LabEntranceLintel", Vector3(7.2, 0.9, 0.8), Vector3(0.0, 5.85, 8.0), dark_concrete)
    _add_box(building, "LabRoof", Vector3(18.6, 0.5, 16.6), Vector3(0.0, 6.45, 0.0), dark_concrete)

    # Two hinged security leaves keep the laboratory closed until the player approaches.
    var left_door := Node3D.new()
    left_door.name = "LabEntranceDoorLeft"
    left_door.position = Vector3(-3.5, 0.0, 8.0)
    building.add_child(left_door)
    _add_box(left_door, "LeftDoorLeaf", Vector3(3.5, 3.9, 0.24), Vector3(1.75, 1.95, 0.0), dark_concrete)
    _add_box(left_door, "LeftDoorWindow", Vector3(2.85, 1.65, 0.06), Vector3(1.75, 2.35, -0.15), glass)
    var right_door := Node3D.new()
    right_door.name = "LabEntranceDoorRight"
    right_door.position = Vector3(3.5, 0.0, 8.0)
    building.add_child(right_door)
    _add_box(right_door, "RightDoorLeaf", Vector3(3.5, 3.9, 0.24), Vector3(-1.75, 1.95, 0.0), dark_concrete)
    _add_box(right_door, "RightDoorWindow", Vector3(2.85, 1.65, 0.06), Vector3(-1.75, 2.35, -0.15), glass)
    var door_trigger := Area3D.new()
    door_trigger.name = "LabEntranceDoorTrigger"
    door_trigger.collision_layer = 0
    door_trigger.collision_mask = 1
    door_trigger.position = Vector3(0.0, 1.3, 10.3)
    var door_trigger_shape := CollisionShape3D.new()
    var door_trigger_box := BoxShape3D.new()
    door_trigger_box.size = Vector3(7.0, 3.0, 4.0)
    door_trigger_shape.shape = door_trigger_box
    door_trigger.add_child(door_trigger_shape)
    building.add_child(door_trigger)
    door_trigger.body_entered.connect(_on_lab_door_trigger.bind(left_door, right_door))
    _add_box(building, "WestWindow", Vector3(0.14, 2.35, 3.8), Vector3(-8.62, 4.1, -5.4), glass)
    _add_box(building, "EastWindow", Vector3(0.14, 2.35, 3.8), Vector3(8.62, 4.1, -5.4), glass)
    # Layered industrial facade: reinforced ribs, service conduits, vents and warning fixtures.
    var steel_trim := _make_material(Color(0.12, 0.17, 0.19), 0.82, 0.38)
    var panel_gray := _make_material(Color(0.34, 0.39, 0.4), 0.48, 0.66)
    for x in [-8.45, -4.2, 4.2, 8.45]:
        _add_visual_box(building, "FacadeReinforcedPillar", Vector3(0.24, 6.1, 0.28), Vector3(x, 3.1, 8.42), steel_trim)
        _add_visual_box(building, "FacadePanelInset", Vector3(3.55, 2.15, 0.08), Vector3(x * 0.76, 3.65, 8.39), panel_gray)
    for side in [-1.0, 1.0]:
        var side_x: float = float(side) * 9.42
        _add_visual_box(building, "ExternalServiceConduit", Vector3(0.16, 5.4, 0.16), Vector3(side_x, 3.0, -1.5), steel_trim)
        _add_visual_box(building, "ExternalConduitJunction", Vector3(0.42, 0.34, 0.34), Vector3(side_x, 1.1, -1.5), hazard)
        for vent_index in range(3):
            _add_visual_box(building, "SideWallVentLouver", Vector3(0.12, 0.13, 1.35), Vector3(side * 8.64, 3.2 + float(vent_index) * 0.32, -5.2), steel_trim)
    for vent_index in range(3):
        var vent_x := -4.0 + float(vent_index) * 4.0
        _add_visual_box(building, "RoofAirHandlingUnit", Vector3(2.2, 0.72, 1.8), Vector3(vent_x, 6.95, -4.9), steel_trim)
        _add_visual_box(building, "RoofVentGrille", Vector3(1.35, 0.12, 1.15), Vector3(vent_x, 7.36, -4.9), panel_gray)
    _add_visual_box(building, "FrontHazardStripeLeft", Vector3(2.8, 0.12, 0.08), Vector3(-3.1, 0.62, 8.45), hazard)
    _add_visual_box(building, "FrontHazardStripeRight", Vector3(2.8, 0.12, 0.08), Vector3(3.1, 0.62, 8.45), hazard)

    # Additional layered service architecture gives the exterior a heavier,
    # purpose-built research-facility silhouette without expensive new meshes.
    var service_gray := _make_material(Color(0.19, 0.24, 0.26), 0.78, 0.42)
    var light_strip := _make_material(Color(0.04, 0.52, 0.78), 0.22, 0.3, true)
    var warning_red := _make_material(Color(0.78, 0.08, 0.035), 0.35, 0.42, true)
    for panel_index in range(5):
        var panel_x := -7.0 + float(panel_index) * 3.5
        _add_visual_box(building, "FrontServicePanel_%02d" % panel_index, Vector3(2.65, 0.16, 0.10), Vector3(panel_x, 1.45, 8.46), service_gray)
        _add_visual_box(building, "FrontPanelStatusLight_%02d" % panel_index, Vector3(0.32, 0.10, 0.06), Vector3(panel_x, 1.78, 8.48), light_strip if panel_index % 2 == 0 else warning_red)
    for side in [-1.0, 1.0]:
        var side_x: float = float(side) * 9.48
        for pipe_index in range(3):
            var pipe_z := -5.8 + float(pipe_index) * 4.7
            _add_visual_box(building, "SideArmoredPanel", Vector3(0.12, 1.65, 3.7), Vector3(side_x, 3.0, pipe_z), service_gray)
        _add_visual_box(building, "SideHazardBand", Vector3(0.08, 0.22, 5.2), Vector3(side_x, 0.9, 0.0), hazard)
    # Roof duct trunks connect the three HVAC units into one visible system.
    _add_visual_box(building, "RoofMainVentDuct", Vector3(10.4, 0.38, 0.58), Vector3(0.0, 7.55, -4.9), service_gray)
    for vent_x in [-4.0, 0.0, 4.0]:
        _add_visual_box(building, "RoofVentNeck", Vector3(0.42, 0.58, 0.42), Vector3(vent_x, 7.86, -4.9), steel_trim)
    for lamp_x in [-7.4, 7.4]:
        _add_visual_box(building, "EntranceFloodlightHousing", Vector3(0.72, 0.32, 0.42), Vector3(lamp_x, 5.0, 8.92), steel_trim)
        var floodlight := OmniLight3D.new()
        floodlight.name = "EntranceFloodlight"
        floodlight.light_color = Color(0.16, 0.68, 0.92)
        floodlight.light_energy = 0.85
        floodlight.omni_range = 5.5
        floodlight.position = Vector3(lamp_x, 4.65, 9.0)
        building.add_child(floodlight)
    var entry_light := OmniLight3D.new()
    entry_light.name = "EntranceSecurityLight"
    entry_light.light_color = Color(0.08, 0.72, 0.95)
    entry_light.light_energy = 1.35
    entry_light.omni_range = 8.0
    entry_light.position = Vector3(0.0, 4.8, 9.1)
    building.add_child(entry_light)

    _add_box(building, "FacilitySign", Vector3(8.0, 0.72, 0.16), Vector3(0.0, 5.1, 8.42), dark_concrete)

    var sign_label := Label3D.new()
    sign_label.text = "ABANDONED GENETICS LAB  /  SECTOR 04"
    sign_label.font_size = 27
    sign_label.pixel_size = 0.008
    sign_label.position = Vector3(0.0, 5.1, 8.54)
    sign_label.modulate = Color(0.68, 0.9, 0.96)
    building.add_child(sign_label)

    # Use the imported modular science equipment instead of placeholder cube furniture.
    var kit_root := "res://assets/third_party/quaternius/modular_scifi/Modular SciFi MegaKit[Standard]/FBX (Unity)/"
    var computer_asset := kit_root + "Props/Prop_Computer.fbx"
    var access_asset := kit_root + "Props/Prop_AccessPoint.fbx"
    for side in [-1.0, 1.0]:
        var x: float = float(side) * 5.6
        _add_imported_lab_model(building, computer_asset, "CentralLabWorkstation_%s" % ("West" if side < 0.0 else "East"), Vector3(x, 0.0, -2.7), 1.15, true)
        _add_imported_lab_model(building, access_asset, "CentralLabAccessTerminal_%s" % ("West" if side < 0.0 else "East"), Vector3(x, 0.0, -5.3), 0.9, true)

    _add_imported_lab_model(building, computer_asset, "CentralResearchConsole", Vector3(0.0, 0.0, -4.2), 1.35, true)
    _add_imported_lab_model(building, access_asset, "SpecimenControlTerminalA", Vector3(-3.5, 0.0, 2.6), 1.0, true)
    _add_imported_lab_model(building, access_asset, "SpecimenControlTerminalB", Vector3(3.5, 0.0, 2.6), 1.0, true)

    var hazard_bar := _add_box(building, "EntranceHazardStripe", Vector3(5.6, 0.13, 0.12), Vector3(0.0, 0.52, 7.35), hazard)
    hazard_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    if stage_number == 3:
        # Mark the opening in the floor and build a visible ladder down to the
        # lower research chamber. The terrain is cut to the same footprint.
        var hatch_material := _make_material(Color(0.86, 0.47, 0.08), 0.72, 0.3, true)
        _add_box(building, "HatchFrameNorth", Vector3(3.9, 0.18, 0.18), Vector3(0.0, 0.48, -1.82), hatch_material)
        _add_box(building, "HatchFrameSouth", Vector3(3.9, 0.18, 0.18), Vector3(0.0, 0.48, 1.82), hatch_material)
        _add_box(building, "HatchFrameWest", Vector3(0.18, 0.18, 3.5), Vector3(-1.82, 0.48, 0.0), hatch_material)
        _add_box(building, "HatchFrameEast", Vector3(0.18, 0.18, 3.5), Vector3(1.82, 0.48, 0.0), hatch_material)
        # A solid hatch prevents accidental falls; the player opens it by
        # interacting with the ladder prompt, then traverses the actual shaft.
        _lab_hatch_cover = MeshInstance3D.new()
        _lab_hatch_cover.name = "LadderHatchCover"
        var hatch_cover_mesh := BoxMesh.new()
        hatch_cover_mesh.size = Vector3(3.42, 0.16, 3.42)
        _lab_hatch_cover.mesh = hatch_cover_mesh
        _lab_hatch_cover.position = Vector3(0.0, 0.32, 0.0)
        _lab_hatch_cover.material_override = dark_concrete
        building.add_child(_lab_hatch_cover)
        var hatch_body := StaticBody3D.new()
        hatch_body.name = "LadderHatchCoverBody"
        hatch_body.collision_layer = 1
        var hatch_shape := CollisionShape3D.new()
        hatch_shape.name = "LadderHatchCoverCollision"
        var hatch_box := BoxShape3D.new()
        hatch_box.size = Vector3(3.35, 0.18, 3.35)
        hatch_shape.shape = hatch_box
        hatch_shape.position = Vector3(0.0, 0.32, 0.0)
        hatch_body.add_child(hatch_shape)
        building.add_child(hatch_body)
        _lab_hatch_collision = hatch_shape
        var hatch_label := Label3D.new()
        hatch_label.text = "UNDERGROUND ACCESS  /  LADDER"
        hatch_label.font_size = 20
        hatch_label.pixel_size = 0.006
        hatch_label.position = Vector3(0.0, 0.7, 2.35)
        hatch_label.modulate = Color(1.0, 0.72, 0.32)
        building.add_child(hatch_label)
        _create_research_wings(building, concrete, dark_concrete, glass, cyan, hazard)
        _create_underground_lab(building, concrete, dark_concrete, glass, cyan, hazard)
        var elevator := Node3D.new()
        elevator.name = "FunctionalResearchElevator"
        elevator.set_script(load("res://scripts/lab_elevator.gd"))
        building.add_child(elevator)

    var light := OmniLight3D.new()
    light.light_color = Color(0.32, 0.72, 1.0)
    light.light_energy = 2.1
    light.omni_range = 16.0
    light.position = Vector3(0.0, 5.6, 0.0)
    building.add_child(light)


func _add_imported_lab_model(building: Node3D, resource_path: String, node_name: String, local_position: Vector3, uniform_scale: float, with_collision: bool = false) -> Node3D:
    if not ResourceLoader.exists(resource_path):
        push_warning("Laboratory interior asset is not present yet: " + resource_path)
        return null
    var packed := load(resource_path) as PackedScene
    if packed == null:
        push_warning("Godot could not import laboratory interior: " + resource_path)
        return null
    var instance := packed.instantiate() as Node3D
    if instance == null:
        push_warning("Laboratory interior root is not Node3D: " + resource_path)
        return null
    instance.name = node_name
    instance.position = local_position
    instance.scale = Vector3.ONE * uniform_scale
    building.add_child(instance)
    var mesh_nodes := instance.find_children("*", "MeshInstance3D", true, false)
    var valid_meshes := 0
    for mesh_node in mesh_nodes:
        if (mesh_node as MeshInstance3D).mesh != null:
            valid_meshes += 1
    if valid_meshes == 0:
        push_warning("Laboratory interior has no usable geometry: " + resource_path)
    else:
        print("LAB INTERIOR MODEL IMPORTED: %s | meshes=%d | scale=%.2f" % [resource_path, valid_meshes, uniform_scale])
        if with_collision:
            var combined_bounds := AABB()
            var has_bounds := false
            for mesh_node in mesh_nodes:
                var mesh_instance := mesh_node as MeshInstance3D
                if mesh_instance.mesh == null:
                    continue
                var world_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
                if has_bounds:
                    combined_bounds = combined_bounds.merge(world_bounds)
                else:
                    combined_bounds = world_bounds
                    has_bounds = true
            if has_bounds:
                var solid_body := StaticBody3D.new()
                solid_body.name = node_name + "Collider"
                solid_body.collision_layer = 1
                solid_body.collision_mask = 1
                var world_center := combined_bounds.position + combined_bounds.size * 0.5
                solid_body.position = building.global_transform.affine_inverse() * world_center
                var solid_shape := CollisionShape3D.new()
                var box_shape := BoxShape3D.new()
                box_shape.size = Vector3(maxf(combined_bounds.size.x, 0.35), maxf(combined_bounds.size.y, 0.35), maxf(combined_bounds.size.z, 0.35)) * 0.92
                solid_shape.shape = box_shape
                solid_body.add_child(solid_shape)
                building.add_child(solid_body)
    return instance


func _create_research_wings(building: Node3D, concrete: Material, dark_concrete: Material, glass: Material, cyan: Material, hazard: Material) -> void:
    var steel := _make_material(Color(0.12, 0.17, 0.20), 0.82, 0.32)
    var white := _make_material(Color(0.56, 0.66, 0.69), 0.28, 0.52)
    var floor_material := _make_material(Color(0.31, 0.36, 0.37), 0.22, 0.82)
    var glass_blue := _make_material(Color(0.025, 0.22, 0.34, 0.72), 0.78, 0.18, true)

    # West and east wings extend the facility from a single room to a joined
    # research campus. Every wing has its own floor, exterior shell and roof.
    for side in [-1.0, 1.0]:
        var center_x: float = side * 19.0
        var outer_x: float = side * 29.0
        var side_name := "West" if side < 0.0 else "East"
        _add_box(building, side_name + "WingFloor", Vector3(20.0, 0.16, 16.0), Vector3(center_x, -0.05, 0.0), floor_material)
        _add_box(building, side_name + "WingOuterWall", Vector3(0.55, 6.2, 16.0), Vector3(outer_x, 3.1, 0.0), concrete)
        _add_box(building, side_name + "WingFrontWall", Vector3(20.0, 6.2, 0.55), Vector3(center_x, 3.1, 8.0), concrete)
        _add_box(building, side_name + "WingRearWall", Vector3(20.0, 6.2, 0.55), Vector3(center_x, 3.1, -8.0), concrete)
        _add_box(building, side_name + "WingRoof", Vector3(20.6, 0.46, 16.6), Vector3(center_x, 6.42, 0.0), dark_concrete)

        # Two real, collidable partitions divide each side wing into three
        # walk-in rooms while retaining a four-metre doorway in every wall.
        for partition_index in range(2):
            var partition_z := -3.35 if partition_index == 0 else 3.35
            _add_box(building, side_name + "RoomPartition_%02d_Left" % partition_index,
                Vector3(8.0, 5.4, 0.38), Vector3(center_x - 6.0, 2.7, partition_z), concrete)
            _add_box(building, side_name + "RoomPartition_%02d_Right" % partition_index,
                Vector3(8.0, 5.4, 0.38), Vector3(center_x + 6.0, 2.7, partition_z), concrete)
            _add_box(building, side_name + "RoomDoorLintel_%02d" % partition_index,
                Vector3(4.0, 0.52, 0.44), Vector3(center_x, 5.16, partition_z), dark_concrete)
            for door_side in [-1.0, 1.0]:
                _add_visual_box(building, side_name + "RoomDoorFrame_%02d_%s" % [partition_index, "Left" if door_side < 0.0 else "Right"],
                    Vector3(0.16, 5.3, 0.52), Vector3(center_x + door_side * 2.0, 2.65, partition_z), steel)

        # The imported interior kits provide equipment and furniture inside
        # the newly separated, physically walkable research rooms.
        if side < 0.0:
            _add_imported_lab_model(building, "res://assets/environment/lab/lab_cleanroom.glb", "ModularCleanroomCC0", Vector3(center_x, 0.02, 0.0), 0.90)
        else:
            _add_imported_lab_model(building, "res://assets/environment/lab/science_lab_interior.glb", "ScienceLabInteriorCC0", Vector3(center_x, 0.04, 0.0), 4.45)

        for window_z in [-5.0, 5.0]:
            _add_box(building, side_name + "PanoramicWindow", Vector3(0.12, 2.4, 3.4), Vector3(outer_x - side * 0.34, 3.8, window_z), glass)
        for column_z in [-6.4, -2.2, 2.2, 6.4]:
            _add_visual_box(building, side_name + "WingFacadeColumn", Vector3(0.26, 6.1, 0.32), Vector3(outer_x - side * 0.42, 3.05, column_z), steel)
        _add_visual_box(building, side_name + "WingRoofLightStrip", Vector3(16.0, 0.10, 0.16), Vector3(center_x, 6.15, 7.3), cyan)
        _add_visual_box(building, side_name + "WingHazardStripe", Vector3(0.12, 0.22, 5.0), Vector3(outer_x - side * 0.30, 0.72, 0.0), hazard)

        # Each room uses different equipment so the player can recognize the function at a glance.
        if side < 0.0:
            # The cleanroom kit includes its own specimen prep benches,
            # fume cupboards, medical fridges and wash stations.
            # Keep security lockers in the rear armory zone.
            for rack_index in range(3):
                var rack_x := -26.0 + float(rack_index) * 5.3
                _add_box(building, "ArmoryLocker_%02d" % rack_index, Vector3(1.25, 2.6, 0.72), Vector3(rack_x, 1.3, -7.2), dark_concrete)
                _add_box(building, "ArmoryLockerDisplay_%02d" % rack_index, Vector3(0.82, 0.48, 0.08), Vector3(rack_x, 1.95, -6.79), cyan)
            _add_box(building, "SecurityDesk", Vector3(3.6, 0.88, 1.15), Vector3(-18.0, 0.65, -6.45), steel)
            _add_box(building, "SecurityWallScreen", Vector3(5.6, 2.2, 0.12), Vector3(-19.0, 3.1, -7.55), glass_blue)
        else:
            # A dedicated equipment lab and containment showcase occupy this wing.
            _add_box(building, "SpecimenObservationDesk", Vector3(4.4, 0.82, 1.2), Vector3(20.0, 0.62, 6.0), steel)
            _add_box(building, "PowerDistributionPanel", Vector3(0.32, 3.8, 5.2), Vector3(28.55, 2.2, -1.0), steel)

    # A rear imaging and command wing connects to the central atrium through
    # the split rear wall and contains two more rooms plus a cross-corridor.
    _add_box(building, "NorthWingFloor", Vector3(18.0, 0.16, 20.0), Vector3(0.0, -0.05, -18.0), floor_material)
    _add_box(building, "NorthWingRearWall", Vector3(18.0, 6.2, 0.55), Vector3(0.0, 3.1, -28.0), concrete)
    _add_box(building, "NorthWingWestWall", Vector3(0.55, 6.2, 20.0), Vector3(-9.0, 3.1, -18.0), concrete)
    _add_box(building, "NorthWingEastWall", Vector3(0.55, 6.2, 20.0), Vector3(9.0, 3.1, -18.0), concrete)
    _add_box(building, "NorthWingRoof", Vector3(18.6, 0.46, 20.6), Vector3(0.0, 6.42, -18.0), dark_concrete)
    # A wide central doorway connects the north wing to the main atrium.
    _add_box(building, "NorthWingPartitionWest", Vector3(7.2, 5.4, 0.38), Vector3(-5.4, 2.7, -18.0), concrete)
    _add_box(building, "NorthWingPartitionEast", Vector3(7.2, 5.4, 0.38), Vector3(5.4, 2.7, -18.0), concrete)
    _add_box(building, "NorthWingDoorLintel", Vector3(3.6, 0.52, 0.44), Vector3(0.0, 5.16, -18.0), dark_concrete)
    # Two internal dividers create independent imaging and command rooms.
    for divider_side in [-1.0, 1.0]:
        var divider_x: float = float(divider_side) * 4.5
        _add_box(building, "NorthWingRoomDivider_%s_A" % ("West" if divider_side < 0.0 else "East"),
            Vector3(0.38, 5.4, 3.5), Vector3(divider_x, 2.7, -25.6), concrete)
        _add_box(building, "NorthWingRoomDivider_%s_B" % ("West" if divider_side < 0.0 else "East"),
            Vector3(0.38, 5.4, 3.5), Vector3(divider_x, 2.7, -20.4), concrete)
    # Imported sci-fi lab room combines realistic equipment, specimen tank,
    # robotic workcell and consoles as a real glTF asset, not primitive boxes.
    _add_imported_lab_model(building, "res://assets/environment/lab/scifi_lab_room.glb", "SciFiLaboratoryRoomCC0", Vector3(0.0, 0.04, -18.0), 4.45)

    for wing_index in range(3):
        var wing_x: float = [-19.0, 19.0, 0.0][wing_index]
        var wing_z: float = [0.0, 0.0, -18.0][wing_index]
        var wing_light := OmniLight3D.new()
        wing_light.name = "ResearchWingCeilingLight_%02d" % wing_index
        wing_light.light_color = Color(0.16, 0.68, 0.95)
        wing_light.light_energy = 1.25
        wing_light.omni_range = 14.0
        wing_light.position = Vector3(wing_x, 5.8, wing_z)
        building.add_child(wing_light)

    # Clearly marked departments make the upper research campus readable.
    var room_labels := [
        ["MEDICAL / CLEANROOM", Vector3(-23.0, 4.3, 5.4)],
        ["BIOHAZARD DECONTAMINATION", Vector3(-23.0, 4.3, -5.4)],
        ["SECURITY / ARMORY", Vector3(-15.0, 4.3, -5.4)],
        ["SPECIMEN PREPARATION", Vector3(23.0, 4.3, 5.4)],
        ["POWER / SERVER", Vector3(23.0, 4.3, -5.4)],
        ["CRYOGENIC STORAGE", Vector3(0.0, 4.3, -25.2)],
        ["ADVANCED IMAGING", Vector3(-6.3, 4.3, -21.0)],
        ["OPERATIONS CENTER", Vector3(6.3, 4.3, -21.0)],
        ["GENETICS / ANALYSIS", Vector3(0.0, 4.3, -13.0)],
        ["SAMPLE ARCHIVE", Vector3(0.0, 4.3, -4.8)]
    ]
    for room_index in range(room_labels.size()):
        var entry: Array = room_labels[room_index]
        var room_sign := Label3D.new()
        room_sign.name = "RoomSign_%02d" % room_index
        room_sign.text = String(entry[0])
        room_sign.font_size = 24
        room_sign.pixel_size = 0.0065
        room_sign.position = entry[1]
        room_sign.modulate = Color(0.36, 0.86, 0.98)
        building.add_child(room_sign)

    _add_quaternius_research_modules(building)


func _add_quaternius_research_modules(building: Node3D) -> void:
    # Official Quaternius Modular Sci-Fi MegaKit, free standard edition, CC0.
    var kit_root := "res://assets/third_party/quaternius/modular_scifi/Modular SciFi MegaKit[Standard]/FBX (Unity)/"
    var frame_path := kit_root + "Platforms/Door_Frame_SquareTall.fbx"
    var computer_path := kit_root + "Props/Prop_Computer.fbx"
    var light_path := kit_root + "Props/Prop_Light_Wide.fbx"
    var access_path := kit_root + "Props/Prop_AccessPoint.fbx"
    var pipe_column_path := kit_root + "Columns/Column_Pipes.fbx"
    var fan_path := kit_root + "Props/Prop_Fan_Small.fbx"

    # Frame the main airlock and each internal room doorway with a real modular model.
    var frame_positions := [
        ["QuaterniusMainAirlockFrame", Vector3(0.0, 0.0, 8.42), 1.45],
        ["QuaterniusWestRoomFrameA", Vector3(-19.0, 0.0, -3.35), 1.12],
        ["QuaterniusWestRoomFrameB", Vector3(-19.0, 0.0, 3.35), 1.12],
        ["QuaterniusEastRoomFrameA", Vector3(19.0, 0.0, -3.35), 1.12],
        ["QuaterniusEastRoomFrameB", Vector3(19.0, 0.0, 3.35), 1.12],
        ["QuaterniusNorthWingFrame", Vector3(0.0, 0.0, -18.0), 1.12]
    ]
    for entry in frame_positions:
        _add_imported_lab_model(building, frame_path, String(entry[0]), entry[1], float(entry[2]))

    # Detailed consoles, access hardware, pipe columns and ceiling fixtures
    # replace the appearance of empty primitive-only research rooms.
    _add_imported_lab_model(building, computer_path, "QuaterniusSecurityComputer", Vector3(-22.2, 0.0, -5.7), 0.9)
    _add_imported_lab_model(building, computer_path, "QuaterniusOperationsComputer", Vector3(5.5, 0.0, -22.5), 0.9)
    _add_imported_lab_model(building, computer_path, "QuaterniusPowerComputer", Vector3(24.0, 0.0, -5.5), 0.9)
    _add_imported_lab_model(building, access_path, "QuaterniusServerAccessPoint", Vector3(27.2, 2.0, -5.7), 0.9)
    _add_imported_lab_model(building, light_path, "QuaterniusWestCeilingLight", Vector3(-19.0, 5.45, 0.0), 1.1)
    _add_imported_lab_model(building, light_path, "QuaterniusEastCeilingLight", Vector3(19.0, 5.45, 0.0), 1.1)
    _add_imported_lab_model(building, light_path, "QuaterniusNorthCeilingLight", Vector3(0.0, 5.45, -18.0), 1.1)
    _add_imported_lab_model(building, pipe_column_path, "QuaterniusWestServiceColumn", Vector3(-27.7, 0.0, -6.0), 0.85)
    _add_imported_lab_model(building, pipe_column_path, "QuaterniusEastServiceColumn", Vector3(27.7, 0.0, -6.0), 0.85)
    _add_imported_lab_model(building, fan_path, "QuaterniusRoofFanWest", Vector3(-23.0, 6.75, -18.0), 0.95)
    _add_imported_lab_model(building, fan_path, "QuaterniusRoofFanEast", Vector3(23.0, 6.75, -18.0), 0.95)


func _create_underground_lab(building: Node3D, concrete: Material, dark_concrete: Material, glass: Material, cyan: Material, hazard: Material) -> void:
    var lab := Node3D.new()
    lab.name = "UndergroundLab"
    lab.position = Vector3(0.0, -8.0, 0.0)
    building.add_child(lab)

    # Match the lift opening above so the cabin reaches the lower chamber without clipping.
    _add_box(lab, "UndergroundFloorWest", Vector3(12.8, 0.35, 18.0), Vector3(-2.6, -0.82, 0.0), dark_concrete)
    _add_box(lab, "UndergroundFloorEast", Vector3(2.0, 0.35, 18.0), Vector3(8.0, -0.82, 0.0), dark_concrete)
    _add_box(lab, "UndergroundFloorNorth", Vector3(3.2, 0.35, 7.4), Vector3(5.4, -0.82, -5.3), dark_concrete)
    _add_box(lab, "UndergroundFloorSouth", Vector3(3.2, 0.35, 7.4), Vector3(5.4, -0.82, 5.3), dark_concrete)
    _add_box(lab, "UndergroundWestWall", Vector3(0.55, 8.5, 18.0), Vector3(-9.0, 3.45, 0.0), concrete)
    _add_box(lab, "UndergroundEastWall", Vector3(0.55, 8.5, 18.0), Vector3(9.0, 3.45, 0.0), concrete)
    _add_box(lab, "UndergroundRearWall", Vector3(18.0, 8.5, 0.55), Vector3(0.0, 3.45, -9.0), concrete)
    _add_box(lab, "UndergroundFrontWall", Vector3(18.0, 8.5, 0.55), Vector3(0.0, 3.45, 9.0), concrete)

    # Full-width ladder is fixed against the near edge of the hatch, not floating in its centre.
    var ladder_z := 1.28
    _add_visual_box(building, "LadderRailLeft", Vector3(0.16, 8.9, 0.18), Vector3(-0.72, -4.2, ladder_z), hazard)
    _add_visual_box(building, "LadderRailRight", Vector3(0.16, 8.9, 0.18), Vector3(0.72, -4.2, ladder_z), hazard)
    _add_visual_box(building, "LadderTopHandrailLeft", Vector3(0.16, 1.25, 0.18), Vector3(-0.72, 0.62, ladder_z), hazard)
    _add_visual_box(building, "LadderTopHandrailRight", Vector3(0.16, 1.25, 0.18), Vector3(0.72, 0.62, ladder_z), hazard)
    for rung_index in range(16):
        var rung_y := -0.12 - float(rung_index) * 0.55
        _add_visual_box(building, "LadderRung_%02d" % rung_index, Vector3(1.3, 0.13, 0.18), Vector3(0.0, rung_y, ladder_z), hazard)
    _add_visual_box(building, "LadderBottomLanding", Vector3(2.0, 0.18, 1.1), Vector3(0.0, -8.5, ladder_z - 0.42), dark_concrete)

    # Replace the lower-room cube props with imported science consoles and access hardware.
    var kit_root := "res://assets/third_party/quaternius/modular_scifi/Modular SciFi MegaKit[Standard]/FBX (Unity)/"
    var computer_asset := kit_root + "Props/Prop_Computer.fbx"
    var access_asset := kit_root + "Props/Prop_AccessPoint.fbx"
    for side in [-1.0, 1.0]:
        var x: float = float(side) * 6.3
        _add_imported_lab_model(lab, computer_asset, "UndergroundServerConsole_%s" % ("West" if side < 0.0 else "East"), Vector3(x, 0.0, -5.8), 1.25, true)
        _add_imported_lab_model(lab, access_asset, "UndergroundSpecimenTerminal_%s" % ("West" if side < 0.0 else "East"), Vector3(x, 0.0, 5.4), 1.0, true)
    _add_imported_lab_model(lab, computer_asset, "UndergroundResearchWorkstation", Vector3(0.0, 0.0, -4.8), 1.5, true)
    _add_box(lab, "HazardWarningPanel", Vector3(4.6, 0.72, 0.16), Vector3(0.0, 4.0, -8.68), hazard)

    # Give the underground chamber a stronger research-facility identity:
    # framed specimen pods, wall consoles, overhead utilities and a medical station.
    var pod_frame := _make_material(Color(0.28, 0.36, 0.39), 0.82, 0.28)
    var medical_white := _make_material(Color(0.62, 0.70, 0.72), 0.28, 0.52)
    var screen_blue := _make_material(Color(0.025, 0.34, 0.52), 0.35, 0.22, true)
    for side in [-1.0, 1.0]:
        var pod_x: float = float(side) * 4.4
        var pod_suffix := "A" if side < 0.0 else "B"
        _add_visual_box(lab, "UndergroundContainmentFrame%sTop" % pod_suffix, Vector3(1.9, 0.16, 1.9), Vector3(pod_x, 3.05, 5.4), pod_frame)
        _add_visual_box(lab, "UndergroundContainmentFrame%sBase" % pod_suffix, Vector3(1.9, 0.18, 1.9), Vector3(pod_x, -0.9, 5.4), pod_frame)
        _add_visual_box(lab, "UndergroundContainmentStatus%s" % pod_suffix, Vector3(0.78, 0.48, 0.09), Vector3(pod_x, 2.0, 4.58), screen_blue)
        _add_visual_box(lab, "UndergroundWallMonitor%s" % pod_suffix, Vector3(1.65, 1.05, 0.12), Vector3(float(side) * 8.58, 2.5, -0.6), screen_blue)
        _add_visual_box(lab, "UndergroundWallConsole%s" % pod_suffix, Vector3(1.65, 0.82, 0.62), Vector3(float(side) * 8.45, 1.15, -0.6), dark_concrete)
        _add_visual_box(lab, "UndergroundUtilityPipe%s" % pod_suffix, Vector3(0.18, 0.18, 13.5), Vector3(float(side) * 8.25, 5.65, -0.2), pod_frame)

    _add_visual_box(lab, "UndergroundMedicalTable", Vector3(2.5, 0.22, 1.15), Vector3(0.0, 0.42, -1.7), medical_white)
    _add_visual_box(lab, "UndergroundMedicalBase", Vector3(1.5, 0.72, 0.72), Vector3(0.0, -0.02, -1.7), dark_concrete)
    _add_visual_box(lab, "UndergroundCeilingBeamA", Vector3(16.8, 0.24, 0.32), Vector3(0.0, 7.1, -3.0), pod_frame)
    _add_visual_box(lab, "UndergroundCeilingBeamB", Vector3(16.8, 0.24, 0.32), Vector3(0.0, 7.1, 3.0), pod_frame)
    _add_visual_box(lab, "UndergroundCeilingLightWest", Vector3(0.22, 0.12, 6.2), Vector3(-2.8, 7.18, 0.0), cyan)
    _add_visual_box(lab, "UndergroundCeilingLightEast", Vector3(0.22, 0.12, 6.2), Vector3(2.8, 7.18, 0.0), cyan)
    _add_visual_box(lab, "UndergroundFloorHazardLine", Vector3(0.12, 0.025, 12.0), Vector3(-7.8, -0.63, 0.0), hazard)

    var room_light := OmniLight3D.new()
    room_light.light_color = Color(0.12, 0.64, 1.0)
    room_light.light_energy = 2.7
    room_light.omni_range = 18.0
    room_light.position = Vector3(0.0, 4.4, 0.0)
    lab.add_child(room_light)

    var top_area := Area3D.new()
    top_area.name = "UndergroundHatchEntry"
    top_area.collision_layer = 0
    top_area.collision_mask = 1
    top_area.position = Vector3(0.0, 0.4, 0.0)
    var top_shape := CollisionShape3D.new()
    var top_box := BoxShape3D.new()
    top_box.size = Vector3(4.0, 2.6, 4.0)
    top_shape.shape = top_box
    top_area.add_child(top_shape)
    building.add_child(top_area)
    top_area.body_entered.connect(_on_lab_hatch_body_entered)
    top_area.body_exited.connect(_on_lab_hatch_body_exited)

    var bottom_area := Area3D.new()
    bottom_area.name = "UndergroundLadderExit"
    bottom_area.collision_layer = 0
    bottom_area.collision_mask = 1
    bottom_area.position = Vector3(0.0, -7.75, 1.28)
    var bottom_shape := CollisionShape3D.new()
    var bottom_box := BoxShape3D.new()
    bottom_box.size = Vector3(4.0, 2.6, 4.0)
    bottom_shape.shape = bottom_box
    bottom_area.add_child(bottom_shape)
    building.add_child(bottom_area)
    bottom_area.body_entered.connect(_on_lab_ladder_exit_body_entered)
    bottom_area.body_exited.connect(_on_lab_ladder_exit_body_exited)


func _add_visual_box(parent: Node3D, node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    instance.mesh = mesh
    instance.position = local_position
    instance.material_override = material
    parent.add_child(instance)
    return instance


func _on_lab_door_trigger(body: Node3D, left_door: Node3D, right_door: Node3D) -> void:
    if not body.is_in_group("player"):
        return
    if left_door.has_meta("opened"):
        return
    left_door.set_meta("opened", true)
    var left_tween := left_door.create_tween()
    left_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    left_tween.tween_property(left_door, "rotation:y", deg_to_rad(-86.0), 0.85)
    var right_tween := right_door.create_tween()
    right_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    right_tween.tween_property(right_door, "rotation:y", deg_to_rad(86.0), 0.85)
    if is_instance_valid(hud) and hud.has_method("show_message"):
        hud.show_message(GameSettings.localized("SECURITY DOOR OPENING", "درِ امنیتی آزمایشگاه باز می‌شود"))


func _on_lab_hatch_body_entered(body: Node3D) -> void:
    if not body.is_in_group("player") or not body.has_method("begin_ladder_traversal"):
        return
    if bool(body.get("_ladder_traversing")):
        return
    # The hatch is an actual ladder entrance: entering its marked approach
    # starts a smooth descent automatically, so mobile users never have to
    # jump into the shaft or hunt for a tiny interaction button.
    body.call("set_interaction_prompt",
        GameSettings.localized("DESCENDING LADDER", "پایین رفتن از نردبان"),
        Callable(self, "_descend_lab_ladder"))
    _descend_lab_ladder(body)


func _on_lab_hatch_body_exited(body: Node3D) -> void:
    if body.is_in_group("player") and body.has_method("clear_interaction_prompt"):
        body.call("clear_interaction_prompt", Callable(self, "_descend_lab_ladder"))


func _descend_lab_ladder(body: Node3D) -> void:
    if not is_instance_valid(body) or not is_instance_valid(_research_building):
        return
    if is_instance_valid(_lab_hatch_cover):
        _lab_hatch_cover.visible = false
    if is_instance_valid(_lab_hatch_collision):
        _lab_hatch_collision.set_deferred("disabled", true)
    var ladder_top := _research_building.to_global(Vector3(0.0, 0.42, 1.28))
    var ladder_bottom := _research_building.to_global(Vector3(0.0, -8.52, 1.28))
    body.call("begin_ladder_traversal", ladder_top, ladder_bottom, 2.45, Callable(self, "_on_ladder_descent_complete"))


func _on_ladder_descent_complete() -> void:
    _spawn_underground_ambush()
    if is_instance_valid(hud) and hud.has_method("show_message"):
        hud.show_message(GameSettings.localized(
            "YOU REACHED THE LOWER LAB. RETURN TO THE LADDER AND INTERACT TO CLIMB.",
            "به آزمایشگاه زیرزمینی رسیدید؛ برای بازگشت کنار نردبان بایستید و تعامل را بزنید."))


func _spawn_underground_ambush() -> void:
    if stage_number != 3 or _underground_ambush_spawned:
        return
    _underground_ambush_spawned = true
    var enemy_scene := load("res://scenes/DinosaurEnemy.tscn") as PackedScene
    if enemy_scene == null:
        push_error("Underground ambush could not load DinosaurEnemy.tscn.")
        return
    var ambush_roster: Array[Dictionary] = [
        # Spawn both enemies clearly inside the underground chamber, close enough
        # to be seen immediately after the ladder descent but not on top of the player.
        {"name": "Underground_Raptor_A", "path": "res://assets/dinosaurs/velociraptor.glb", "pos": Vector3(-3.2, -8.65, -32.5), "height": 1.8, "speed": 4.25},
        {"name": "Underground_Deinonychus_B", "path": "res://assets/dinosaurs/expanded/deinonychus.glb", "pos": Vector3(3.2, -8.65, -32.5), "height": 1.5, "speed": 4.0}
    ]
    for entry in ambush_roster:
        var enemy := enemy_scene.instantiate() as CharacterBody3D
        enemy.name = String(entry["name"])
        enemy.position = entry["pos"]
        enemy.set("model_path", String(entry["path"]))
        enemy.set("model_scale", 1.0)
        enemy.set("target_height_meters", float(entry["height"]))
        enemy.set("move_speed", float(entry["speed"]))
        enemy.set("detection_range", 34.0)
        enemy.set("attack_damage", 18.0)
        add_child(enemy)
    if is_instance_valid(hud) and hud.has_method("show_message"):
        hud.show_message(GameSettings.localized("MOVEMENT DETECTED BELOW! RAPTORS IN THE LAB!", "حرکت مشکوک در زیرزمین! رپتورها وارد آزمایشگاه شدند!"))

func _on_lab_ladder_exit_body_entered(body: Node3D) -> void:
    if not body.is_in_group("player") or not body.has_method("set_interaction_prompt"):
        return
    # Keep the lower landing interactive: the player can choose when to climb
    # back up, rather than being pulled away from the underground objective.
    body.call("set_interaction_prompt",
        GameSettings.localized("CLIMB UP", "بالا رفتن از نردبان"),
        Callable(self, "_climb_lab_ladder"))


func _on_lab_ladder_exit_body_exited(body: Node3D) -> void:
    if body.is_in_group("player") and body.has_method("clear_interaction_prompt"):
        body.call("clear_interaction_prompt", Callable(self, "_climb_lab_ladder"))


func _climb_lab_ladder(body: Node3D) -> void:
    if not is_instance_valid(body) or not is_instance_valid(_research_building):
        return
    var ladder_bottom := _research_building.to_global(Vector3(0.0, -8.52, 1.28))
    var exit_position := _research_building.to_global(Vector3(2.25, 0.0, 1.28))
    body.call("begin_ladder_traversal", ladder_bottom, exit_position, 2.45, Callable(self, "_on_ladder_climb_complete"))


func _on_ladder_climb_complete() -> void:
    # The character finishes on solid floor beside the hatch before it closes.
    if is_instance_valid(_lab_hatch_cover):
        _lab_hatch_cover.visible = true
    if is_instance_valid(_lab_hatch_collision):
        _lab_hatch_collision.set_deferred("disabled", false)
    if is_instance_valid(hud) and hud.has_method("show_message"):
        hud.show_message(GameSettings.localized("YOU CLIMBED BACK INTO THE MAIN LAB.", "با نردبان به آزمایشگاه اصلی بازگشتید."))


func _add_ground_section(parent: Node3D, node_name: String, size: Vector2, center: Vector2, factor: float, surface_material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = node_name
    var plane := PlaneMesh.new()
    plane.size = Vector2(size.x / factor, size.y / factor)
    mesh_instance.mesh = plane
    mesh_instance.position = Vector3(center.x, -0.1, center.y)
    mesh_instance.scale = Vector3(factor, 1.0, factor)
    mesh_instance.material_override = surface_material
    parent.add_child(mesh_instance)

    var body := StaticBody3D.new()
    body.name = node_name + "Collider"
    body.position = Vector3(center.x, -0.1, center.y)
    var collision := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(size.x, 0.2, size.y)
    collision.shape = box
    body.add_child(collision)
    parent.add_child(body)


func _cut_ground_opening() -> void:
    var ground_mesh := get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
    var ground_collision := get_node_or_null("Ground/CollisionShape3D") as CollisionShape3D
    if not is_instance_valid(ground_mesh) or not is_instance_valid(ground_collision):
        push_error("The laboratory hatch could not cut the terrain: ground mesh/collider missing.")
        return
    var factor := maxf(ground_mesh.scale.x, 0.01)
    var half_extent := 60.0 * factor
    var half_opening := 1.8
    var opening_center_z := -29.0
    var surface_material: Material = ground_mesh.material_override
    if surface_material == null:
        surface_material = ground_mesh.get_active_material(0)
    ground_mesh.visible = false
    ground_collision.disabled = true

    var sections := Node3D.new()
    sections.name = "GroundAroundUndergroundHatch"
    add_child(sections)
    var side_width := half_extent - half_opening
    _add_ground_section(sections, "GroundWestOfHatch", Vector2(side_width, half_extent * 2.0), Vector2(-(half_extent + half_opening) * 0.5, 0.0), factor, surface_material)
    _add_ground_section(sections, "GroundEastOfHatch", Vector2(side_width, half_extent * 2.0), Vector2((half_extent + half_opening) * 0.5, 0.0), factor, surface_material)
    var rear_depth := half_extent + opening_center_z - half_opening
    var front_depth := half_extent - opening_center_z - half_opening
    _add_ground_section(sections, "GroundNorthOfHatch", Vector2(half_opening * 2.0, rear_depth), Vector2(0.0, (-half_extent + opening_center_z - half_opening) * 0.5), factor, surface_material)
    _add_ground_section(sections, "GroundSouthOfHatch", Vector2(half_opening * 2.0, front_depth), Vector2(0.0, (opening_center_z + half_opening + half_extent) * 0.5), factor, surface_material)

func _create_perimeter_fence() -> void:
    # Chapter 3 is an enclosed multi-wing laboratory. The generic outdoor
    # fence used by the other chapters must never spawn through its rooms.
    if stage_number == 3:
        return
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
    if is_instance_valid(hud) and hud.has_method("show_victory"):
        hud.show_victory()
    elif has_node("/root/StageProgress"):
        StageProgress.complete_current_stage()
    body.set_physics_process(false)

