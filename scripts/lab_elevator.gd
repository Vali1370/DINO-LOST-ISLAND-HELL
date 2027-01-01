extends Node3D

const LIFT_TOP_Y := 0.18
const LIFT_BOTTOM_Y := -8.52
const LIFT_X := 5.4
const LIFT_Z := 0.0

var _platform: AnimatableBody3D
var _moving := false
var _door_pairs: Array = []
var _door_closed_x: Array[Vector2] = []

func _ready() -> void:
    _build_shaft()
    _build_platform()
    _build_landing_doors(0, LIFT_TOP_Y)
    _build_landing_doors(1, LIFT_BOTTOM_Y)
    _set_doors_open(0, true)

func _build_shaft() -> void:
    var steel := _material(Color(0.10, 0.15, 0.18), 0.78, 0.38)
    var trim := _material(Color(0.035, 0.48, 0.72), 0.32, 0.25, true)
    _solid_box("LiftShaftWestWall", Vector3(0.32, 8.8, 3.9), Vector3(LIFT_X - 1.95, -4.18, LIFT_Z), steel)
    _solid_box("LiftShaftEastWall", Vector3(0.32, 8.8, 3.9), Vector3(LIFT_X + 1.95, -4.18, LIFT_Z), steel)
    _solid_box("LiftShaftRearWall", Vector3(3.9, 8.8, 0.32), Vector3(LIFT_X, -4.18, LIFT_Z - 1.95), steel)
    for side in [-1.0, 1.0]:
        _visual_box("LiftGuideRail", Vector3(0.10, 8.1, 0.10), Vector3(LIFT_X + side * 1.58, -4.18, LIFT_Z - 1.55), trim)
    _visual_box("LiftTopHeader", Vector3(3.9, 0.35, 0.35), Vector3(LIFT_X, 0.15, LIFT_Z + 1.95), steel)
    _visual_box("LiftBottomHeader", Vector3(3.9, 0.35, 0.35), Vector3(LIFT_X, -8.48, LIFT_Z + 1.95), steel)
    _visual_box("LiftTopStatusLight", Vector3(0.55, 0.12, 0.08), Vector3(LIFT_X, 2.85, LIFT_Z + 1.80), trim)
    _visual_box("LiftBottomStatusLight", Vector3(0.55, 0.12, 0.08), Vector3(LIFT_X, -5.75, LIFT_Z + 1.80), trim)

func _build_platform() -> void:
    _platform = AnimatableBody3D.new()
    _platform.name = "ResearchLiftCabin"
    _platform.sync_to_physics = true
    _platform.collision_layer = 1
    _platform.collision_mask = 1
    _platform.position = Vector3(LIFT_X, LIFT_TOP_Y, LIFT_Z)
    add_child(_platform)
    _platform_box(_platform, "LiftCabinFloor", Vector3(3.25, 0.28, 3.25), Vector3.ZERO, _material(Color(0.24, 0.30, 0.33), 0.58, 0.5))
    _platform_box(_platform, "LiftCabinBackWall", Vector3(3.15, 2.65, 0.16), Vector3(0.0, 1.35, -1.55), _material(Color(0.12, 0.18, 0.21), 0.72, 0.38))
    for side in [-1.0, 1.0]:
        _platform_box(_platform, "LiftCabinSideWall", Vector3(0.16, 2.65, 3.0), Vector3(side * 1.55, 1.35, 0.0), _material(Color(0.14, 0.20, 0.23), 0.72, 0.38))
        _platform_box(_platform, "LiftCabinLightStrip", Vector3(0.06, 2.2, 0.08), Vector3(side * 1.43, 1.38, 0.0), _material(Color(0.02, 0.55, 0.82), 0.25, 0.25, true))
    _platform_box(_platform, "LiftCabinControlPanel", Vector3(0.12, 0.9, 0.48), Vector3(1.43, 1.25, -0.75), _material(Color(0.03, 0.42, 0.62), 0.28, 0.24, true))
    var cabin_area := _make_area("LiftCabinControlArea", Vector3(2.8, 2.7, 2.7), Vector3(0.0, 1.35, 0.0))
    _platform.add_child(cabin_area)
    cabin_area.body_entered.connect(_on_elevator_area_entered)
    cabin_area.body_exited.connect(_on_elevator_area_exited)

func _build_landing_doors(level: int, floor_y: float) -> void:
    var left := _make_door("LiftLandingDoorLeft", floor_y + 1.28, -0.78, level)
    var right := _make_door("LiftLandingDoorRight", floor_y + 1.28, 0.78, level)
    _door_pairs.append([left, right])
    _door_closed_x.append(Vector2(-0.78, 0.78))
    var landing := _make_area("LiftLandingCallArea", Vector3(4.0, 2.8, 2.5), Vector3(LIFT_X, floor_y + 1.35, LIFT_Z + 3.0))
    add_child(landing)
    landing.body_entered.connect(_on_elevator_area_entered)
    landing.body_exited.connect(_on_elevator_area_exited)

func _make_door(node_name: String, y: float, x: float, level: int) -> AnimatableBody3D:
    var door := AnimatableBody3D.new()
    door.name = node_name + ("Top" if level == 0 else "Bottom")
    door.sync_to_physics = true
    door.collision_layer = 1
    door.collision_mask = 1
    door.position = Vector3(LIFT_X + x, y, LIFT_Z + 1.86)
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(1.52, 2.56, 0.16)
    mesh_instance.mesh = mesh
    mesh_instance.material_override = _material(Color(0.22, 0.29, 0.32), 0.4, 0.5)
    door.add_child(mesh_instance)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = mesh.size
    collision.shape = shape
    door.add_child(collision)
    add_child(door)
    return door

func _on_elevator_area_entered(body: Node3D) -> void:
    if not body.is_in_group("player") or not body.has_method("set_interaction_prompt"):
        return
    body.call("set_interaction_prompt", GameSettings.localized("USE RESEARCH ELEVATOR", "استفاده از آسانسور آزمایشگاه"), Callable(self, "_interact_elevator"))

func _on_elevator_area_exited(body: Node3D) -> void:
    if body.is_in_group("player") and body.has_method("clear_interaction_prompt"):
        body.call("clear_interaction_prompt", Callable(self, "_interact_elevator"))

func _interact_elevator(body: Node3D) -> void:
    if _moving or not is_instance_valid(_platform):
        return
    var player_on_cabin := body.global_position.distance_to(_platform.global_position + Vector3(0.0, 1.0, 0.0)) < 3.0
    var current_level := 0 if _platform.position.y > -4.0 else 1
    var target_y := (LIFT_BOTTOM_Y if current_level == 0 else LIFT_TOP_Y) if player_on_cabin else (LIFT_TOP_Y if body.global_position.y > -4.0 else LIFT_BOTTOM_Y)
    var target_level := 0 if target_y > -4.0 else 1
    if current_level == target_level:
        _set_doors_open(current_level, true)
        return
    _move_lift(target_y, current_level, target_level)

func _move_lift(target_y: float, from_level: int, to_level: int) -> void:
    _moving = true
    _set_doors_open(from_level, false)
    await get_tree().create_timer(0.35).timeout
    var tween := create_tween()
    tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
    tween.tween_property(_platform, "position:y", target_y, 3.4)
    await tween.finished
    _moving = false
    _set_doors_open(to_level, true)

func _set_doors_open(level: int, open: bool) -> void:
    if level < 0 or level >= _door_pairs.size():
        return
    var pair: Array = _door_pairs[level]
    var closed: Vector2 = _door_closed_x[level]
    for i in range(2):
        var door := pair[i] as AnimatableBody3D
        var direction := -1.0 if i == 0 else 1.0
        var target_x := closed[i] + (direction * 1.7 if open else 0.0)
        var tween := create_tween()
        tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        tween.tween_property(door, "position:x", LIFT_X + target_x, 0.48)

func _make_area(node_name: String, dimensions: Vector3, local_position: Vector3) -> Area3D:
    var area := Area3D.new()
    area.name = node_name
    area.collision_layer = 0
    area.collision_mask = 1
    area.position = local_position
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collision.shape = shape
    area.add_child(collision)
    return area

func _solid_box(node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> void:
    var body := StaticBody3D.new()
    body.name = node_name
    body.collision_layer = 1
    body.collision_mask = 1
    body.position = local_position
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    mesh_instance.mesh = mesh
    mesh_instance.material_override = material
    body.add_child(mesh_instance)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collision.shape = shape
    body.add_child(collision)
    add_child(body)

func _visual_box(node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    mesh_instance.mesh = mesh
    mesh_instance.position = local_position
    mesh_instance.material_override = material
    add_child(mesh_instance)

func _platform_box(parent: AnimatableBody3D, node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    mesh_instance.mesh = mesh
    mesh_instance.position = local_position
    mesh_instance.material_override = material
    parent.add_child(mesh_instance)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collision.shape = shape
    collision.position = local_position
    parent.add_child(collision)

func _material(color: Color, roughness: float, metallic: float, emissive: bool = false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.metallic = metallic
    if emissive:
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 1.25
    return material
