extends Node3D

@export_range(1, 6) var stage_number: int = 1

var _materials: Dictionary = {}

func _ready() -> void:
    match stage_number:
        1: _build_jungle_outpost()
        2: _build_herbivore_valley()
        3: _build_research_complex()
        4: _build_black_marsh()
        5: _build_quarry()
        6: _build_volcanic_basin()

func _material(key: String, color: Color, metallic: float = 0.0, roughness: float = 0.8, glow: bool = false) -> StandardMaterial3D:
    if _materials.has(key):
        return _materials[key] as StandardMaterial3D
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = roughness
    if glow:
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 1.8
    _materials[key] = material
    return material

func _box(label: String, size: Vector3, pos: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.position = pos
    node.rotation_degrees = rotation
    node.material_override = material
    add_child(node)
    return node

func _cylinder(label: String, radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 12
    node.mesh = mesh
    node.position = pos
    node.material_override = material
    add_child(node)
    return node

func _build_jungle_outpost() -> void:
    var rust := _material("rust", Color(0.20, 0.105, 0.055), 0.72, 0.7)
    var concrete := _material("concrete", Color(0.25, 0.29, 0.25), 0.15)
    var warning := _material("warning", Color(0.95, 0.42, 0.06), 0.35, 0.45, true)
    _box("OutpostFoundation", Vector3(15, 0.55, 11), Vector3(-23, 0.2, -37), concrete)
    _box("WatchtowerLegA", Vector3(0.55, 8, 0.55), Vector3(-29, 4, -40), rust)
    _box("WatchtowerLegB", Vector3(0.55, 8, 0.55), Vector3(-17, 4, -40), rust)
    _box("WatchtowerLegC", Vector3(0.55, 8, 0.55), Vector3(-29, 4, -34), rust)
    _box("WatchtowerLegD", Vector3(0.55, 8, 0.55), Vector3(-17, 4, -34), rust)
    _box("WatchtowerDeck", Vector3(13, 0.45, 7), Vector3(-23, 8, -37), rust)
    _box("WatchtowerRoof", Vector3(14, 0.4, 8), Vector3(-23, 10.6, -37), concrete)
    _box("CollapsedRadioMast", Vector3(0.22, 8, 0.22), Vector3(-31, 3.2, -29), rust, Vector3(0, 0, 28))
    _box("WreckedTransport", Vector3(5.5, 1.5, 3.2), Vector3(20, 0.85, -42), rust, Vector3(0, 18, -9))
    _box("WreckedTransportCab", Vector3(2.2, 1.8, 2.8), Vector3(21, 1.9, -42), concrete)
    _box("OutpostWarningPanel", Vector3(2.2, 1.2, 0.15), Vector3(-23, 6.5, -33.2), warning)
    _build_radio_relay_station()

func _build_radio_relay_station() -> void:
    var station := Node3D.new()
    station.name = "RadioRelayStation"
    station.position = Vector3(-23.0, 0.0, -37.0)
    add_child(station)

    var cabin := _material("radio_cabin", Color(0.19, 0.22, 0.21), 0.32, 0.82)
    var trim := _material("radio_trim", Color(0.07, 0.09, 0.10), 0.78, 0.36)
    var glass := _material("radio_glass", Color(0.025, 0.20, 0.32, 0.86), 0.75, 0.18, true)
    var amber := _material("radio_amber", Color(1.0, 0.43, 0.045), 0.38, 0.42, true)
    var screen := _material("radio_screen", Color(0.025, 0.72, 0.88), 0.25, 0.2, true)

    # Real cabin geometry with a walk-in front opening, floor and roof.
    _solid_box(station, "RadioCabinFloor", Vector3(8.0, 0.6, 6.0), Vector3(0.0, 0.18, 0.0), cabin)
    # A shallow physical ramp connects ground level to the raised cabin floor.
    _solid_box(station, "RadioEntranceRamp", Vector3(2.6, 0.12, 3.0), Vector3(0.0, 0.18, 4.5), cabin, Vector3(9.1, 0.0, 0.0))
    _solid_box(station, "RadioCabinBackWall", Vector3(8.0, 4.2, 0.32), Vector3(0.0, 2.1, -3.0), cabin)
    _solid_box(station, "RadioCabinWestWall", Vector3(0.32, 4.2, 6.0), Vector3(-4.0, 2.1, 0.0), cabin)
    _solid_box(station, "RadioCabinEastWall", Vector3(0.32, 4.2, 6.0), Vector3(4.0, 2.1, 0.0), cabin)
    _solid_box(station, "RadioFrontWallLeft", Vector3(2.7, 4.2, 0.32), Vector3(-2.65, 2.1, 3.0), cabin)
    _solid_box(station, "RadioFrontWallRight", Vector3(2.7, 4.2, 0.32), Vector3(2.65, 2.1, 3.0), cabin)
    _solid_box(station, "RadioDoorLintel", Vector3(2.6, 0.8, 0.32), Vector3(0.0, 3.8, 3.0), trim)
    _solid_box(station, "RadioCabinRoof", Vector3(8.5, 0.42, 6.5), Vector3(0.0, 4.4, 0.0), trim)

    _box_at(station, "RadioFrontWindowWest", Vector3(1.7, 1.2, 0.08), Vector3(-2.7, 2.55, 3.18), glass)
    _box_at(station, "RadioFrontWindowEast", Vector3(1.7, 1.2, 0.08), Vector3(2.7, 2.55, 3.18), glass)
    _box_at(station, "RadioSideWindowWest", Vector3(0.08, 1.35, 2.1), Vector3(-3.82, 2.45, -0.5), glass)
    _box_at(station, "RadioSideWindowEast", Vector3(0.08, 1.35, 2.1), Vector3(3.82, 2.45, -0.5), glass)

    # Interior desks, radio racks and active signal displays.
    _box_at(station, "RadioDispatchDesk", Vector3(4.3, 0.3, 1.1), Vector3(0.0, 1.05, -1.65), trim)
    for rack_index in range(2):
        var rack_x := -2.55 + float(rack_index) * 5.1
        _box_at(station, "RadioEquipmentRack", Vector3(1.15, 2.55, 0.92), Vector3(rack_x, 1.55, -2.25), trim)
        _box_at(station, "RadioRackDisplay", Vector3(0.82, 0.52, 0.08), Vector3(rack_x, 2.15, -1.76), screen)
        for led_index in range(3):
            _box_at(station, "RadioRackLED", Vector3(0.12, 0.12, 0.08), Vector3(rack_x - 0.25 + float(led_index) * 0.25, 1.55, -1.75), amber if led_index == 0 else screen)
    _box_at(station, "RadioWallMap", Vector3(2.5, 1.7, 0.08), Vector3(0.0, 2.45, -2.78), glass)
    _box_at(station, "RadioWallMapGlow", Vector3(1.9, 1.15, 0.04), Vector3(0.0, 2.48, -2.72), screen)

    var station_sign := Label3D.new()
    station_sign.text = "RANGER RADIO RELAY"
    station_sign.font_size = 30
    station_sign.pixel_size = 0.009
    station_sign.position = Vector3(0.0, 4.95, 3.28)
    station_sign.modulate = Color(0.88, 0.82, 0.62)
    station.add_child(station_sign)

    # A rooftop mast and a tilted dish make the relay silhouette recognizable.
    _cylinder_at(station, "RadioMastBase", 0.13, 1.4, Vector3(2.5, 5.25, -1.8), trim)
    _cylinder_at(station, "RadioAntennaPole", 0.055, 4.2, Vector3(2.5, 7.8, -1.8), amber)
    _cylinder_at(station, "RadioDishBacking", 0.95, 0.16, Vector3(-2.55, 5.65, -1.9), glass)
    _cylinder_at(station, "RadioDishSupport", 0.08, 1.4, Vector3(-2.55, 5.0, -1.9), trim)

    var signal_light := OmniLight3D.new()
    signal_light.name = "RadioSignalLight"
    signal_light.light_color = Color(0.08, 0.72, 1.0)
    signal_light.light_energy = 2.4
    signal_light.omni_range = 11.0
    signal_light.position = Vector3(0.0, 3.2, 1.2)
    station.add_child(signal_light)

    # Additional field hardware makes the relay read as a functioning,
    # weather-beaten communications outpost without blocking its entrance.
    var weathered_metal := _material("radio_weathered_metal", Color(0.25, 0.29, 0.28), 0.82, 0.48)
    var panel_blue := _material("radio_solar_blue", Color(0.035, 0.16, 0.25), 0.62, 0.24, true)
    var status_red := _material("radio_status_red", Color(0.92, 0.075, 0.035), 0.3, 0.28, true)
    _solid_box(station, "RadioBackupGenerator", Vector3(1.8, 1.45, 1.25), Vector3(5.15, 0.9, -1.25), weathered_metal)
    _box_at(station, "RadioGeneratorControlPanel", Vector3(0.9, 0.62, 0.08), Vector3(5.15, 1.05, -0.58), screen)
    _box_at(station, "RadioGeneratorWarningLamp", Vector3(0.18, 0.18, 0.18), Vector3(5.15, 1.48, -0.58), status_red)
    for panel_index in range(3):
        var panel_x := -2.6 + float(panel_index) * 2.6
        _box_at(station, "RadioRoofSolarPanel_%02d" % panel_index, Vector3(2.1, 0.12, 1.45), Vector3(panel_x, 4.72, -0.1), panel_blue, Vector3(-12.0, 0.0, 0.0))
        _box_at(station, "RadioSolarPanelFrame_%02d" % panel_index, Vector3(2.2, 0.08, 1.55), Vector3(panel_x, 4.64, -0.1), trim, Vector3(-12.0, 0.0, 0.0))
    for vent_x in [-3.0, 3.0]:
        _box_at(station, "RadioRoofVent", Vector3(0.85, 0.38, 0.72), Vector3(vent_x, 4.82, 1.55), weathered_metal)
    _box_at(station, "RadioExternalCableTray", Vector3(0.18, 0.18, 4.8), Vector3(4.18, 2.95, -0.1), trim)
    _box_at(station, "RadioDoorThreshold", Vector3(2.45, 0.12, 0.42), Vector3(0.0, 0.54, 3.18), amber)
    _box_at(station, "RadioDeskKeyboard", Vector3(1.35, 0.08, 0.42), Vector3(0.0, 1.25, -0.95), weathered_metal)
    _box_at(station, "RadioDeskMainDisplay", Vector3(1.45, 0.82, 0.12), Vector3(0.0, 1.85, -1.95), screen)
    _box_at(station, "RadioDeskSideDisplay", Vector3(0.72, 0.58, 0.1), Vector3(-1.45, 1.72, -1.92), glass)
    for lamp_x in [-3.45, 3.45]:
        var exterior_lamp := OmniLight3D.new()
        exterior_lamp.name = "RadioExteriorFloodlight"
        exterior_lamp.light_color = Color(1.0, 0.46, 0.16)
        exterior_lamp.light_energy = 0.72
        exterior_lamp.omni_range = 5.0
        exterior_lamp.position = Vector3(lamp_x, 3.9, 3.15)
        station.add_child(exterior_lamp)

    # Upgrade the relay cabin with real CC0 modular sci-fi hardware while
    # preserving its existing collision shell and walkable interior.
    var kit_root := "res://assets/third_party/quaternius/modular_scifi/Modular SciFi MegaKit[Standard]/FBX (Unity)/"
    _add_quaternius_station_module(station, kit_root + "Platforms/Door_Frame_SquareTall.fbx",
        "QuaterniusRadioDoorFrame", Vector3(0.0, 0.48, 3.05), 0.75)
    _add_quaternius_station_module(station, kit_root + "Props/Prop_Computer.fbx",
        "QuaterniusRadioConsole", Vector3(0.0, 1.25, -1.05), 0.58)
    _add_quaternius_station_module(station, kit_root + "Props/Prop_AccessPoint.fbx",
        "QuaterniusRadioAccessPoint", Vector3(2.8, 2.05, -2.1), 0.58)
    _add_quaternius_station_module(station, kit_root + "Props/Prop_Light_Wide.fbx",
        "QuaterniusRadioCeilingLight", Vector3(0.0, 4.02, 0.0), 0.72)
    _add_quaternius_station_module(station, kit_root + "Columns/Column_Pipes.fbx",
        "QuaterniusRadioServiceColumn", Vector3(3.35, 0.48, -2.0), 0.72)
    _add_quaternius_station_module(station, kit_root + "Props/Prop_Fan_Small.fbx",
        "QuaterniusRadioRoofFan", Vector3(2.8, 4.78, -1.8), 0.72)


func _add_quaternius_station_module(parent: Node3D, resource_path: String, node_name: String, local_position: Vector3, uniform_scale: float) -> Node3D:
    if not ResourceLoader.exists(resource_path):
        push_warning("Quaternius radio-station asset is missing: " + resource_path)
        return null
    var packed := load(resource_path) as PackedScene
    if packed == null:
        push_warning("Godot could not import Quaternius radio-station asset: " + resource_path)
        return null
    var instance := packed.instantiate() as Node3D
    if instance == null:
        push_warning("Quaternius radio-station asset root is not Node3D: " + resource_path)
        return null
    instance.name = node_name
    instance.position = local_position
    instance.scale = Vector3.ONE * uniform_scale
    parent.add_child(instance)
    if instance.find_children("*", "MeshInstance3D", true, false).is_empty():
        push_warning("Quaternius radio-station module has no imported mesh: " + resource_path)
    else:
        print("QUATERNIUS RADIO MODULE IMPORTED: %s" % node_name)
    return instance


func _solid_box(parent: Node3D, label: String, size: Vector3, pos: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var visual := MeshInstance3D.new()
    visual.name = label
    var mesh := BoxMesh.new()
    mesh.size = size
    visual.mesh = mesh
    visual.position = pos
    visual.rotation_degrees = rotation
    visual.material_override = material
    parent.add_child(visual)

    var body := StaticBody3D.new()
    body.name = label + "Collider"
    body.position = pos
    body.rotation_degrees = rotation
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size * 0.96
    collision.shape = shape
    body.add_child(collision)
    parent.add_child(body)
    return visual



func _box_at(parent: Node3D, label: String, size: Vector3, pos: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.position = pos
    node.rotation_degrees = rotation
    node.material_override = material
    parent.add_child(node)
    return node


func _cylinder_at(parent: Node3D, label: String, radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 12
    node.mesh = mesh
    node.position = pos
    node.material_override = material
    parent.add_child(node)
    return node


func _build_herbivore_valley() -> void:
    var stone := _material("valley_stone", Color(0.42, 0.37, 0.23), 0.05, 1.0)
    var pale := _material("pale_rock", Color(0.62, 0.54, 0.34), 0.0, 1.0)
    var metal := _material("valley_metal", Color(0.18, 0.22, 0.19), 0.65)
    for i in range(7):
        var x := -34.0 + float(i) * 11.0
        var height := 5.0 + float((i * 7) % 5) * 1.5
        _box("ValleyRockWall_%02d" % i, Vector3(7.5, height, 3.8), Vector3(x, height * 0.5, -51.0), pale if i % 2 == 0 else stone, Vector3(0, float(i * 13), float((i % 3) - 1) * 5.0))
    _box("FossilExcavationPlatform", Vector3(18, 0.5, 12), Vector3(27, 0.1, -35), metal)
    _box("ExcavationCanopy", Vector3(17, 0.25, 10), Vector3(27, 5.5, -35), metal)
    for x in [19.0, 35.0]:
        for z in [-39.0, -31.0]:
            _cylinder("ExcavationSupport", 0.22, 5.5, Vector3(x, 2.75, z), metal)
    _box("BrokenBridgeSpan", Vector3(22, 0.6, 3.2), Vector3(-25, 2.5, -19), metal, Vector3(0, 0, -12))
    _box("BrokenBridgeEnd", Vector3(7, 0.5, 3.2), Vector3(-37, 1.2, -19), metal, Vector3(0, 0, 18))

func _build_research_complex() -> void:
    # Preserve the campaign landmark contract used by stage selection and
    # save data. The walkable research campus itself is constructed by the
    # mission controller; this marker identifies its western wing.
    var west_wing_marker := Node3D.new()
    west_wing_marker.name = "ResearchWingWest"
    west_wing_marker.position = Vector3(-19.0, 0.0, -29.0)
    add_child(west_wing_marker)
    var marker_sign := Label3D.new()
    marker_sign.text = "WEST RESEARCH WING"
    marker_sign.font_size = 24
    marker_sign.pixel_size = 0.006
    marker_sign.position = Vector3(0.0, 5.2, 0.0)
    marker_sign.modulate = Color(0.34, 0.84, 0.94)
    west_wing_marker.add_child(marker_sign)

    var concrete := _material("lab_concrete", Color(0.28, 0.33, 0.34), 0.35, 0.72)
    var dark := _material("lab_dark", Color(0.055, 0.075, 0.085), 0.55, 0.45)
    var glass := _material("lab_glass", Color(0.035, 0.24, 0.29, 0.82), 0.82, 0.16, true)
    var cyan := _material("lab_cyan", Color(0.08, 0.72, 0.82), 0.25, 0.28, true)
    var hazard := _material("lab_hazard", Color(0.92, 0.48, 0.06), 0.4, 0.5, true)

    # The walkable multi-wing building and all room walls are now generated by
    # MissionController. This file adds only roof equipment and exterior detail;
    # the old solid wing blocks have been removed so they cannot seal the rooms.
    for side in [-1.0, 1.0]:
        var wing_x: float = side * 19.0
        for vent_index in range(3):
            var vent_z := -5.0 + float(vent_index) * 5.0
            _box("ResearchRoofVent", Vector3(2.4, 0.65, 1.6), Vector3(wing_x + float(side) * 4.8, 7.0, -29.0 + vent_z), dark)
            _box("ResearchVentGrille", Vector3(1.7, 0.10, 1.0), Vector3(wing_x + float(side) * 4.8, 7.38, -29.0 + vent_z), concrete)
        _box("ResearchRoofSolarArray", Vector3(8.0, 0.12, 3.4), Vector3(wing_x, 6.85, -30.0), glass, Vector3(-8.0, 0.0, 0.0))
        _box("ResearchRoofSafetyRail", Vector3(18.0, 0.18, 0.18), Vector3(wing_x, 6.95, -21.2), dark)
        for pipe_index in range(3):
            var pipe_z := -35.0 + float(pipe_index) * 5.2
            _cylinder("ExternalResearchServicePipe", 0.16, 5.8, Vector3(side * 28.5, 2.9, pipe_z), cyan)

    # Rear imaging wing roof plant and a large, illuminated observation window.
    _box("ResearchRearRoofPlant", Vector3(9.0, 2.0, 6.0), Vector3(0.0, 7.5, -47.0), dark)
    _box("ResearchRearObservationBand", Vector3(12.0, 2.8, 0.18), Vector3(0.0, 3.8, -57.25), glass)
    _box("ResearchRoofBridge", Vector3(28.0, 1.15, 2.8), Vector3(0.0, 10.1, -35.0), dark)
    _box("ResearchBridgeGlass", Vector3(21.0, 1.0, 0.16), Vector3(0.0, 10.0, -36.55), glass)

    # Exterior power and security equipment remains outside the main entrances.
    _box("CentralAirlockFrame", Vector3(8.0, 7.0, 1.4), Vector3(34.5, 3.5, -29.0), dark)
    _box("AirlockDoor", Vector3(4.0, 5.5, 0.2), Vector3(34.5, 2.75, -29.8), glass)
    _box("AirlockStatusStrip", Vector3(4.2, 0.18, 0.12), Vector3(34.5, 5.6, -29.65), cyan)
    _box("EastServiceWalkway", Vector3(8.0, 0.22, 3.4), Vector3(33.0, 0.14, -29.0), concrete)
    _box("DockHazardStripe", Vector3(7.0, 0.08, 0.18), Vector3(30.0, 0.3, -26.8), hazard)
    for x in [-10.0, 10.0]:
        _box("SecurityPylon", Vector3(0.9, 4.5, 0.9), Vector3(x, 2.25, -19.8), dark)
        _box("SecurityPylonLight", Vector3(0.42, 0.32, 0.2), Vector3(x, 3.8, -19.3), cyan)
    _box("LabSign", Vector3(14.0, 1.2, 0.22), Vector3(0.0, 8.0, -20.1), dark)
    var sign := Label3D.new()
    sign.text = "GENETIC RESEARCH / RESTRICTED SECTOR"
    sign.font_size = 34
    sign.pixel_size = 0.009
    sign.position = Vector3(0.0, 8.0, -20.25)
    sign.modulate = Color(0.55, 0.9, 0.95)
    add_child(sign)
    var beacon := OmniLight3D.new()
    beacon.light_color = Color(0.1, 0.72, 0.88)
    beacon.light_energy = 2.4
    beacon.omni_range = 20.0
    beacon.position = Vector3(0.0, 9.0, -23.0)
    add_child(beacon)


func _build_black_marsh() -> void:
    var water := _material("marsh_water", Color(0.025, 0.12, 0.105, 0.86), 0.22, 0.18)
    var mud := _material("marsh_mud", Color(0.12, 0.095, 0.055), 0.0, 1.0)
    var dead := _material("marsh_dead", Color(0.12, 0.09, 0.055), 0.0, 0.95)
    for i in range(5):
        var x := -30.0 + float(i) * 15.0
        var z := -28.0 - float(i % 2) * 13.0
        _box("SwampPool_%02d" % i, Vector3(13, 0.12, 9), Vector3(x, 0.03, z), water)
        _box("MudBank_%02d" % i, Vector3(14, 0.35, 2.2), Vector3(x, 0.16, z + 5.4), mud)
    for i in range(8):
        var x := -32.0 + float(i) * 9.0
        _cylinder("DeadCypressTrunk", 0.42, 8.0 + float(i % 3), Vector3(x, 4.0, -45.0), dead)
        _box("DeadCypressBranch", Vector3(4.5, 0.25, 0.25), Vector3(x + 1.6, 5.5, -45), dead, Vector3(0, 0, float((i % 3) - 1) * 18))
    _box("MarshPumpStation", Vector3(13, 5, 10), Vector3(27, 2.5, -35), mud)
    _cylinder("PumpStack", 1.1, 8.0, Vector3(30, 6.5, -35), dead)
    _box("PumpStationRoof", Vector3(15, 0.5, 12), Vector3(27, 5.2, -35), dead)

func _build_quarry() -> void:
    var rock := _material("quarry_rock", Color(0.28, 0.19, 0.13), 0.05, 1.0)
    var steel := _material("quarry_steel", Color(0.14, 0.17, 0.18), 0.8, 0.48)
    var amber := _material("quarry_amber", Color(0.95, 0.36, 0.025), 0.25, 0.45, true)
    for i in range(6):
        var x := -35.0 + float(i) * 14.0
        var h := 7.0 + float(i % 3) * 3.0
        _box("QuarryTerrace_%02d" % i, Vector3(10, h, 5), Vector3(x, h * 0.5, -52), rock, Vector3(0, float(i * 17), 0))
    _box("OreConveyor", Vector3(28, 0.55, 2.4), Vector3(20, 7.0, -32), steel, Vector3(0, 0, -14))
    for x in [8.0, 30.0]:
        _cylinder("ConveyorPillar", 0.38, 7.0, Vector3(x, 3.5, -32), steel)
    _box("ExcavatorBody", Vector3(7, 3, 4), Vector3(-25, 1.6, -29), amber)
    _box("ExcavatorBoom", Vector3(1.1, 10, 1.1), Vector3(-21, 6, -29), steel, Vector3(0, 0, -24))
    _box("OreContainerA", Vector3(8, 3.4, 4), Vector3(27, 1.7, -15), steel)
    _box("OreContainerB", Vector3(8, 3.4, 4), Vector3(36, 1.7, -19), amber)

func _build_volcanic_basin() -> void:
    var basalt := _material("basalt", Color(0.075, 0.065, 0.065), 0.12, 0.98)
    var lava := _material("lava", Color(0.95, 0.12, 0.018), 0.15, 0.3, true)
    var steel := _material("silo_steel", Color(0.18, 0.19, 0.2), 0.78, 0.42)
    for i in range(12):
        var angle := TAU * float(i) / 12.0
        var radius := 39.0
        var x := cos(angle) * radius
        var z := sin(angle) * radius - 36.0
        var height := 8.0 + float(i % 4) * 2.5
        _box("BasaltRim_%02d" % i, Vector3(8, height, 7), Vector3(x, height * 0.5, z), basalt, Vector3(0, -rad_to_deg(angle), float((i % 3) - 1) * 7))
    _box("CoolingChannel", Vector3(5, 0.18, 34), Vector3(-8, 0.2, -34), lava)
    _box("CoolingWalkway", Vector3(7, 0.45, 36), Vector3(-8, 1.0, -34), steel)
    _cylinder("EnergyContainmentSilo", 5.5, 18, Vector3(22, 9, -42), steel)
    _cylinder("SiloUpperRing", 6.4, 1.1, Vector3(22, 17.8, -42), lava)
    _box("ContainmentControlBlock", Vector3(15, 7, 12), Vector3(22, 3.5, -25), steel)
    _box("ContainmentWarning", Vector3(7, 1.0, 0.2), Vector3(22, 6.2, -18.85), lava)
