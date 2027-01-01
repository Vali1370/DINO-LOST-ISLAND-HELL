extends CanvasLayer

var health_bar: ProgressBar
var health_label: Label
var heart_labels: Array[Label] = []
var ammo_label: Label
var weapon_label: Label
var crosshair: Label
var game_over_panel: ColorRect
var game_over_label: Label
var flash_layer: ColorRect
var objective_label: Label
var message_label: Label
var player: Node
var stage_label: Label
var next_stage_button: Button
var restart_button: Button
var menu_button: Button
var _victory_shown: bool = false
var briefing_overlay: ColorRect
var _briefing_player: Node
var _briefing_physics_enabled: bool = true
var _briefing_input_enabled: bool = true
var _briefing_unhandled_input_enabled: bool = true
var _briefing_controls: Node
var _briefing_controls_visible: bool = true
var _briefing_controls_process_enabled: bool = true
var _briefing_controls_input_enabled: bool = true
var _briefing_controls_unhandled_input_enabled: bool = true
var _briefing_original_canvas_layer: int = 1
var _briefing_original_root_mouse_filter: int = Control.MOUSE_FILTER_IGNORE
var _hud_content: Control
var squad_panel: PanelContainer
var squad_status_label: Label
var squad_select_buttons: Array[Button] = []
var selected_squad_member: int = 0
var squad_members: Array[Node] = []

func _ready() -> void:
    add_to_group("hud")
    _build_hud()
    get_viewport().size_changed.connect(apply_ui_scale)
    call_deferred("apply_ui_scale")
    call_deferred("_connect_player")

func _build_hud() -> void:
    var root := Control.new()
    root.name = "HUDRoot"
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    _hud_content = Control.new()
    _hud_content.name = "HUDContent"
    _hud_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _hud_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(_hud_content)

    # A restrained cinematic grade: subtle film grain and lens vignette, not a pixel filter.
    var cinematic_overlay := ColorRect.new()
    cinematic_overlay.name = "CinematicLensGrade"
    cinematic_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    cinematic_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    # A missing runtime-loaded shader must never turn this full-screen ColorRect
    # into an opaque white layer over the 3D world on Android.
    cinematic_overlay.color = Color(1.0, 1.0, 1.0, 0.0)
    var cinematic_shader := load("res://shaders/cinematic_lens.gdshader") as Shader
    if cinematic_shader != null:
        var cinematic_material := ShaderMaterial.new()
        cinematic_material.shader = cinematic_shader
        cinematic_overlay.material = cinematic_material
    else:
        cinematic_overlay.visible = false
        push_warning("Cinematic lens shader is unavailable; leaving the 3D view unobstructed.")
    root.add_child(cinematic_overlay)
    root.move_child(cinematic_overlay, 0)

    health_label = Label.new()
    health_label.text = GameSettings.text("health")
    health_label.position = Vector2(28, 18)
    health_label.add_theme_font_size_override("font_size", 16)
    health_label.add_theme_color_override("font_color", Color(0.9, 0.94, 0.86))
    _hud_content.add_child(health_label)

    var hearts_row := HBoxContainer.new()
    hearts_row.name = "HealthHearts"
    hearts_row.position = Vector2(26, 42)
    hearts_row.add_theme_constant_override("separation", 8)
    hearts_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hud_content.add_child(hearts_row)
    for i in range(2):
        var heart := Label.new()
        heart.name = "Heart_%d" % (i + 1)
        heart.text = "♥"
        heart.add_theme_font_size_override("font_size", 38)
        heart.add_theme_color_override("font_color", Color(0.92, 0.12, 0.16))
        heart.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.02, 0.9))
        heart.add_theme_constant_override("shadow_offset_x", 2)
        heart.add_theme_constant_override("shadow_offset_y", 2)
        hearts_row.add_child(heart)
        heart_labels.append(heart)

    weapon_label = Label.new()
    weapon_label.text = GameSettings.localized("ASSAULT RIFLE", "تفنگ تهاجمی")
    weapon_label.anchor_left = 1.0
    weapon_label.anchor_right = 1.0
    weapon_label.offset_left = -290
    weapon_label.offset_right = -28
    weapon_label.offset_top = 18
    weapon_label.offset_bottom = 42
    weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    weapon_label.add_theme_font_size_override("font_size", 15)
    weapon_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.68))
    _hud_content.add_child(weapon_label)

    ammo_label = Label.new()
    ammo_label.text = "AMMO  30 / 180"
    ammo_label.anchor_left = 1.0
    ammo_label.anchor_right = 1.0
    ammo_label.offset_left = -250
    ammo_label.offset_right = -28
    ammo_label.offset_top = 28
    ammo_label.offset_bottom = 68
    ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    ammo_label.add_theme_font_size_override("font_size", 24)
    ammo_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.8))
    _hud_content.add_child(ammo_label)

    stage_label = Label.new()
    stage_label.text = "DINO: LOST ISLAND"
    stage_label.anchor_left = 0.5
    stage_label.anchor_right = 0.5
    stage_label.offset_left = -260
    stage_label.offset_right = 260
    stage_label.offset_top = 24
    stage_label.offset_bottom = 54
    stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    stage_label.add_theme_font_size_override("font_size", 20)
    stage_label.add_theme_color_override("font_color", Color(0.9, 0.78, 0.48))
    _hud_content.add_child(stage_label)

    _build_squad_command_panel()

    objective_label = Label.new()
    objective_label.text = "OBJECTIVE: FIND THE SECURITY KEYCARD"
    objective_label.position = Vector2(28, 88)
    objective_label.add_theme_font_size_override("font_size", 17)
    objective_label.add_theme_color_override("font_color", Color(0.86, 0.9, 0.78))
    _hud_content.add_child(objective_label)

    message_label = Label.new()
    message_label.text = ""
    message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    message_label.position = Vector2(-260, -105)
    message_label.size = Vector2(520, 48)
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size", 22)
    message_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.42))
    _hud_content.add_child(message_label)

    crosshair = Label.new()
    crosshair.text = "+"
    crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    crosshair.position = Vector2(-12, -20)
    crosshair.add_theme_font_size_override("font_size", 34)
    crosshair.add_theme_color_override("font_color", Color(0.95, 0.96, 0.88, 0.9))
    _hud_content.add_child(crosshair)

    flash_layer = ColorRect.new()
    flash_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    flash_layer.color = Color(0.65, 0.02, 0.015, 0.0)
    flash_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hud_content.add_child(flash_layer)

    game_over_panel = ColorRect.new()
    game_over_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    game_over_panel.color = Color(0.015, 0.02, 0.018, 0.92)
    game_over_panel.visible = false
    game_over_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    _hud_content.add_child(game_over_panel)

    game_over_label = Label.new()
    game_over_label.text = "YOU DIED\n\nTHE ISLAND CLAIMED ANOTHER VICTIM"
    game_over_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    game_over_label.position = Vector2(-300, -90)
    game_over_label.size = Vector2(600, 180)
    game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    game_over_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    game_over_label.add_theme_font_size_override("font_size", 30)
    game_over_label.add_theme_color_override("font_color", Color(0.82, 0.12, 0.08))
    game_over_panel.add_child(game_over_label)

    next_stage_button = Button.new()
    next_stage_button.text = GameSettings.text("next")
    next_stage_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    next_stage_button.position = Vector2(-125, 105)
    next_stage_button.size = Vector2(250, 54)
    next_stage_button.add_theme_font_size_override("font_size", 20)
    next_stage_button.visible = false
    next_stage_button.pressed.connect(_on_next_stage_pressed)
    game_over_panel.add_child(next_stage_button)

    restart_button = Button.new()
    restart_button.name = "RestartMissionButton"
    restart_button.text = GameSettings.localized("START FROM CHAPTER 01", "شروع از فصل اول")
    restart_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    restart_button.position = Vector2(-125, 105)
    restart_button.size = Vector2(250, 54)
    restart_button.add_theme_font_size_override("font_size", 20)
    restart_button.visible = false
    restart_button.pressed.connect(_on_restart_pressed)
    game_over_panel.add_child(restart_button)

    menu_button = Button.new()
    menu_button.text = GameSettings.text("menu")
    menu_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    menu_button.position = Vector2(-125, 170)
    menu_button.size = Vector2(250, 48)
    menu_button.add_theme_font_size_override("font_size", 18)
    menu_button.visible = false
    menu_button.pressed.connect(_on_return_menu_pressed)
    game_over_panel.add_child(menu_button)

func _build_squad_command_panel() -> void:
    squad_panel = PanelContainer.new()
    squad_panel.name = "SquadCommandPanel"
    squad_panel.anchor_left = 1.0
    squad_panel.anchor_right = 1.0
    squad_panel.offset_left = -282
    squad_panel.offset_right = -18
    squad_panel.offset_top = 82
    squad_panel.offset_bottom = 222
    squad_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.025, 0.055, 0.045, 0.82)
    style.border_color = Color(0.45, 0.62, 0.48, 0.8)
    style.set_border_width_all(1)
    style.set_corner_radius_all(10)
    style.content_margin_left = 8
    style.content_margin_right = 8
    style.content_margin_top = 6
    style.content_margin_bottom = 6
    squad_panel.add_theme_stylebox_override("panel", style)
    _hud_content.add_child(squad_panel)
    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 4)
    squad_panel.add_child(layout)
    squad_status_label = Label.new()
    squad_status_label.text = GameSettings.localized("SQUAD COMMAND", "فرماندهی گروه")
    squad_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    squad_status_label.add_theme_font_size_override("font_size", 13)
    squad_status_label.add_theme_color_override("font_color", Color(0.9, 0.83, 0.55))
    layout.add_child(squad_status_label)
    var select_row := HBoxContainer.new()
    select_row.add_theme_constant_override("separation", 5)
    layout.add_child(select_row)
    for i in range(2):
        var select_button := Button.new()
        select_button.text = GameSettings.localized("SOLDIER %d" % (i + 1), "سرباز %d" % (i + 1))
        select_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        select_button.add_theme_font_size_override("font_size", 11)
        select_button.pressed.connect(_on_squad_select.bind(i))
        select_row.add_child(select_button)
        squad_select_buttons.append(select_button)
    var command_grid := GridContainer.new()
    command_grid.columns = 3
    command_grid.add_theme_constant_override("h_separation", 4)
    command_grid.add_theme_constant_override("v_separation", 3)
    layout.add_child(command_grid)
    var commands := [
        ["FOLLOW", "FOLLOW", "دنبال"],
        ["HOLD", "HOLD", "بایست"],
        ["ADVANCE", "ADVANCE", "جلو"],
        ["RETREAT", "BACK", "عقب"],
        ["FIRE", "FIRE", "شلیک"]
    ]
    for item in commands:
        var command_button := Button.new()
        command_button.text = String(item[2] if GameSettings.language == "fa" else item[1])
        command_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        command_button.add_theme_font_size_override("font_size", 11)
        command_button.pressed.connect(_on_squad_command.bind(String(item[0])))
        command_grid.add_child(command_button)
    squad_panel.visible = false

func register_companion(companion: Node) -> void:
    if not is_instance_valid(companion) or squad_members.has(companion):
        return
    squad_members.append(companion)
    squad_panel.visible = not squad_members.is_empty()
    _refresh_squad_selection()

func _on_squad_select(index: int) -> void:
    if index < 0 or index >= squad_members.size():
        return
    selected_squad_member = index
    _refresh_squad_selection()

func _refresh_squad_selection() -> void:
    for i in range(squad_members.size()):
        var member := squad_members[i]
        if is_instance_valid(member) and member.has_method("set_squad_selected"):
            member.call("set_squad_selected", i == selected_squad_member, i)
        if i < squad_select_buttons.size():
            squad_select_buttons[i].disabled = i == selected_squad_member
            squad_select_buttons[i].text = ("● " if i == selected_squad_member else "") + GameSettings.localized("SOLDIER %d" % (i + 1), "سرباز %d" % (i + 1))

func _on_squad_command(command: String) -> void:
    if selected_squad_member < 0 or selected_squad_member >= squad_members.size():
        return
    var member := squad_members[selected_squad_member]
    if is_instance_valid(member) and member.has_method("issue_command"):
        member.call("issue_command", command)
        var labels := {"FOLLOW": ["Following", "دنبال می‌کند"], "HOLD": ["Holding position", "در موضع می‌ماند"], "ADVANCE": ["Advance", "به جلو حرکت می‌کند"], "RETREAT": ["Fall back", "عقب‌نشینی می‌کند"], "FIRE": ["Engage target", "به دشمن شلیک می‌کند"]}
        var pair: Array = labels.get(command, ["Command sent", "دستور صادر شد"])
        show_message(String(pair[1] if GameSettings.language == "fa" else pair[0]))

func apply_ui_scale() -> void:
    if not is_instance_valid(_hud_content):
        return
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    var device_scale := clampf(viewport_size.x / 430.0, 0.82, 1.18)
    var combined_scale := GameSettings.ui_scale * device_scale
    _hud_content.pivot_offset = viewport_size * 0.5
    _hud_content.scale = Vector2.ONE * combined_scale


func _connect_player() -> void:
    var found := get_tree().get_first_node_in_group("player")
    if not is_instance_valid(found):
        return
    player = found
    if player.has_signal("health_changed"):
        player.health_changed.connect(_on_health_changed)
    if player.has_signal("ammo_changed"):
        player.ammo_changed.connect(_on_ammo_changed)
    if player.has_signal("weapon_changed"):
        player.weapon_changed.connect(_on_weapon_changed)
    if player.has_signal("died"):
        player.died.connect(_on_player_died)
    if player.has_signal("aim_target_changed"):
        player.aim_target_changed.connect(_on_aim_target_changed)
        _on_aim_target_changed(bool(player.get("aim_locked")))
    var current_health: Variant = player.get("health")
    var maximum_health: Variant = player.get("max_health")
    var current_magazine: Variant = player.get("magazine_ammo")
    var current_reserve: Variant = player.get("reserve_ammo")
    if current_health != null and maximum_health != null:
        _on_health_changed(float(current_health), float(maximum_health))
    if current_magazine != null and current_reserve != null:
        _on_ammo_changed(int(current_magazine), int(current_reserve))
    if player.has_method("current_weapon_id"):
        _on_weapon_changed(String(player.call("current_weapon_id")), int(player.get("current_weapon_index")) )

func _on_health_changed(current: float, maximum: float) -> void:
    health_label.text = GameSettings.text("health")
    var heart_unit := maximum / 2.0
    for i in range(heart_labels.size()):
        var heart_health := clampf(current - float(i) * heart_unit, 0.0, heart_unit)
        var ratio := heart_health / maxf(heart_unit, 0.001)
        var heart := heart_labels[i]
        heart.text = "♥" if ratio >= 0.98 else ("♡" if ratio <= 0.02 else "♥")
        heart.add_theme_color_override("font_color", Color(0.92, 0.12, 0.16, 1.0) if ratio >= 0.98 else (Color(0.55, 0.12, 0.15, 0.9) if ratio > 0.02 else Color(0.45, 0.48, 0.45, 0.85)))
        heart.modulate.a = 0.45 + ratio * 0.55
    if current < maximum:
        flash_layer.color = Color(0.65, 0.015, 0.01, 0.22)
        var tween := create_tween()
        tween.tween_property(flash_layer, "color:a", 0.0, 0.35)

func _on_ammo_changed(magazine: int, reserve: int) -> void:
    ammo_label.text = "%s  %d / %d" % [GameSettings.text("ammo"), magazine, reserve]

func _on_weapon_changed(weapon_id: String, weapon_index: int) -> void:
    var names := {
        "rifle": ["ASSAULT RIFLE", "تفنگ تهاجمی"],
        "shotgun": ["SHOTGUN", "شاتگان"],
        "smg": ["SUBMACHINE GUN", "مسلسل"],
        "bazooka": ["ROCKET LAUNCHER", "بازوکا"]
    }
    var pair: Array = names.get(weapon_id, names["rifle"])
    weapon_label.text = String(pair[1] if GameSettings.language == "fa" else pair[0])
    var controls := get_tree().get_first_node_in_group("mobile_controls")
    if is_instance_valid(controls) and controls.has_method("set_weapon_name"):
        controls.set_weapon_name(weapon_label.text)

func show_stage_title(value: String) -> void:
    if is_instance_valid(stage_label):
        stage_label.text = GameSettings.localized("CHAPTER %02d  /  %s" % [StageProgress.current_stage, value], "فصل %02d  /  %s" % [StageProgress.current_stage, value])

func set_objective(value: String) -> void:
    if is_instance_valid(objective_label):
        objective_label.text = GameSettings.text("objective") + value

func show_message(value: String) -> void:
    if is_instance_valid(message_label):
        message_label.text = value

func show_briefing(chapter_title: String, story_text: String) -> void:
    if is_instance_valid(briefing_overlay):
        briefing_overlay.queue_free()
    var root := get_node_or_null("HUDRoot") as Control
    if root == null:
        return
    briefing_overlay = ColorRect.new()
    briefing_overlay.name = "ChapterBriefing"
    briefing_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    briefing_overlay.color = Color(0.008, 0.015, 0.012, 0.24)
    briefing_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    briefing_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    # Put the briefing above the mobile-control CanvasLayer and make the
    # full-screen root capture taps while the modal is open.
    _briefing_original_canvas_layer = layer
    layer = 20
    _briefing_original_root_mouse_filter = root.mouse_filter
    root.mouse_filter = Control.MOUSE_FILTER_STOP
    root.add_child(briefing_overlay)

    # Mobile controls use CanvasLayer 10, so hide and suspend them while the
    # modal is visible; otherwise they can compete with the briefing touch UI.
    _briefing_controls = get_tree().get_first_node_in_group("mobile_controls")
    if is_instance_valid(_briefing_controls):
        _briefing_controls_visible = _briefing_controls.visible
        _briefing_controls_process_enabled = _briefing_controls.is_processing()
        _briefing_controls_input_enabled = _briefing_controls.is_processing_input()
        _briefing_controls_unhandled_input_enabled = _briefing_controls.is_processing_unhandled_input()
        _briefing_controls.visible = false
        _briefing_controls.set_process(false)
        _briefing_controls.set_process_input(false)
        _briefing_controls.set_process_unhandled_input(false)

    _briefing_player = get_tree().get_first_node_in_group("player")
    if is_instance_valid(_briefing_player):
        _briefing_physics_enabled = _briefing_player.is_physics_processing()
        _briefing_input_enabled = _briefing_player.is_processing_input()
        _briefing_unhandled_input_enabled = _briefing_player.is_processing_unhandled_input()
        _briefing_player.set_physics_process(false)
        _briefing_player.set_process_input(false)
        _briefing_player.set_process_unhandled_input(false)
    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-330, -205)
    panel.size = Vector2(660, 410)
    briefing_overlay.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 20)
    panel.add_child(column)
    var eyebrow := Label.new()
    eyebrow.text = GameSettings.localized("CAMPAIGN CHAPTER %02d" % StageProgress.current_stage, "فصل داستانی %02d" % StageProgress.current_stage)
    eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    eyebrow.add_theme_font_size_override("font_size", 17)
    column.add_child(eyebrow)
    var title := Label.new()
    title.text = chapter_title
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    title.add_theme_font_size_override("font_size", 27)
    column.add_child(title)
    var body := Label.new()
    body.text = story_text
    body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    body.custom_minimum_size = Vector2(590, 190)
    body.add_theme_font_size_override("font_size", 19)
    body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    column.add_child(body)
    var proceed := Button.new()
    proceed.text = GameSettings.localized("BEGIN MISSION", "شروع مأموریت")
    proceed.custom_minimum_size.y = 54
    proceed.focus_mode = Control.FOCUS_NONE
    proceed.mouse_filter = Control.MOUSE_FILTER_STOP
    proceed.pressed.connect(_close_briefing)
    column.add_child(proceed)
    crosshair.visible = false

func _close_briefing() -> void:
    if is_instance_valid(briefing_overlay):
        briefing_overlay.queue_free()
    briefing_overlay = null

    if is_instance_valid(_briefing_player):
        _briefing_player.set_physics_process(_briefing_physics_enabled)
        _briefing_player.set_process_input(_briefing_input_enabled)
        _briefing_player.set_process_unhandled_input(_briefing_unhandled_input_enabled)
    _briefing_player = null

    if is_instance_valid(_briefing_controls):
        _briefing_controls.visible = _briefing_controls_visible
        _briefing_controls.set_process(_briefing_controls_process_enabled)
        _briefing_controls.set_process_input(_briefing_controls_input_enabled)
        _briefing_controls.set_process_unhandled_input(_briefing_controls_unhandled_input_enabled)
    _briefing_controls = null

    var root := get_node_or_null("HUDRoot") as Control
    if root != null:
        root.mouse_filter = _briefing_original_root_mouse_filter
    layer = _briefing_original_canvas_layer
    if is_instance_valid(crosshair):
        crosshair.visible = true


func _raise_game_over_ui() -> void:
    # MobileControls is rendered on CanvasLayer 10. Keep the end-of-mission
    # panel above it so Android touch input reaches NEXT STAGE and MENU.
    layer = 20
    var controls := get_tree().get_first_node_in_group("mobile_controls")
    if is_instance_valid(controls):
        controls.visible = false
        controls.set_process(false)
        controls.set_process_input(false)
        controls.set_process_unhandled_input(false)
    if is_instance_valid(game_over_panel):
        game_over_panel.mouse_filter = Control.MOUSE_FILTER_STOP
        game_over_panel.move_to_front()

func show_victory() -> void:
    if _victory_shown:
        return
    _victory_shown = true
    StageProgress.complete_current_stage()
    game_over_panel.visible = true
    if StageProgress.current_stage < StageProgress.LAST_STAGE:
        game_over_label.text = "%s\n\n%s" % [GameSettings.localized("MISSION COMPLETE", "مأموریت کامل شد"), CampaignStory.debrief(StageProgress.current_stage)]
        next_stage_button.text = GameSettings.text("next")
    else:
        game_over_label.text = "%s\n\n%s" % [GameSettings.localized("CAMPAIGN COMPLETE", "پایان کمپین"), CampaignStory.debrief(StageProgress.current_stage)]
        next_stage_button.text = GameSettings.localized("PLAY AGAIN", "شروع دوباره")
    game_over_label.add_theme_color_override("font_color", Color(0.65, 0.88, 0.55))
    next_stage_button.disabled = false
    next_stage_button.visible = true
    restart_button.visible = false
    menu_button.visible = true
    crosshair.visible = false
    _raise_game_over_ui()

func _on_restart_pressed() -> void:
    if not is_instance_valid(restart_button) or restart_button.disabled:
        return
    restart_button.disabled = true
    # A death resets the campaign flow to Chapter 01 without erasing unlock data.
    StageProgress.start_stage(1)


func _on_next_stage_pressed() -> void:
    if not _victory_shown or not is_instance_valid(next_stage_button) or next_stage_button.disabled:
        return
    var next_stage := StageProgress.current_stage + 1
    if StageProgress.current_stage >= StageProgress.LAST_STAGE:
        next_stage = 1
    # Prevent rapid double taps from requesting overlapping scene changes.
    next_stage_button.disabled = true
    StageProgress.start_stage(next_stage)

func _on_return_menu_pressed() -> void:
    if not is_instance_valid(menu_button) or menu_button.disabled:
        return
    menu_button.disabled = true
    StageProgress.return_to_menu()

func _on_player_died() -> void:
    if _victory_shown:
        return
    game_over_label.text = GameSettings.localized(
        "YOU DIED\n\nThe island claimed another victim. Start again from Chapter One.",
        "شما کشته شدید\n\nجزیره قربانی دیگری گرفت. دوباره از فصل اول شروع کنید."
    )
    game_over_label.add_theme_color_override("font_color", Color(0.92, 0.16, 0.10))
    next_stage_button.visible = false
    restart_button.text = GameSettings.localized("START AGAIN FROM THE BEGINNING", "شروع دوباره از ابتدا")
    restart_button.disabled = false
    restart_button.visible = true
    menu_button.visible = true
    game_over_panel.visible = true
    crosshair.visible = false
    _raise_game_over_ui()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_aim_target_changed(targeted: bool) -> void:
    if not is_instance_valid(crosshair):
        return
    crosshair.text = "●" if targeted else "+"
    var reticle_color := Color(1.0, 0.28, 0.12, 1.0) if targeted else Color(0.95, 0.96, 0.88, 0.9)
    crosshair.add_theme_color_override("font_color", reticle_color)
