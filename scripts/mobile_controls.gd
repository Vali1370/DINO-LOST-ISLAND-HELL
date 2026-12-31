extends Control

var joystick_center := Vector2(112.0, 0.0)
var joystick_radius := 68.0
var joystick_vector := Vector2.ZERO
var joystick_touch := -1
var look_center := Vector2.ZERO
var look_radius := 48.0
var look_vector := Vector2.ZERO
var look_touch := -1
var run_pressed := false
var jump_requested := false
var fire_pressed := false
var reload_requested := false
var run_button: Button
var jump_button: Button
var fire_button: Button
var reload_button: Button
var switch_button: Button
var switch_requested: bool = false
var interact_requested: bool = false
var interact_button: Button
var weapon_label: String = "RIFLE"

func _ready() -> void:
    add_to_group("mobile_controls")
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_PASS
    visible = OS.has_feature("mobile")
    # GameCube-inspired face cluster: A/B/X/Y with the classic color language.
    run_button = _make_button("R", Vector2.ZERO, Vector2(70, 42))
    jump_button = _make_button("A", Vector2.ZERO, Vector2(68, 68))
    fire_button = _make_button("B", Vector2.ZERO, Vector2(58, 58))
    reload_button = _make_button("X", Vector2.ZERO, Vector2(54, 54))
    switch_button = _make_button("Y", Vector2.ZERO, Vector2(54, 54))
    interact_button = _make_button("Z", Vector2.ZERO, Vector2(58, 42))
    interact_button.visible = false
    run_button.button_down.connect(func(): run_pressed = true)
    run_button.button_up.connect(func(): run_pressed = false)
    jump_button.button_down.connect(func(): jump_requested = true)
    fire_button.button_down.connect(func(): fire_pressed = true)
    fire_button.button_up.connect(func(): fire_pressed = false)
    reload_button.button_down.connect(func(): reload_requested = true)
    switch_button.button_down.connect(func(): switch_requested = true)
    interact_button.button_down.connect(func(): interact_requested = true)
    get_viewport().size_changed.connect(_layout_buttons)
    _layout_buttons()

func _make_button(label_text: String, offset: Vector2, button_size: Vector2) -> Button:
    var button := Button.new()
    button.text = label_text
    button.custom_minimum_size = button_size
    button.size = button_size
    button.anchor_left = 0.0
    button.anchor_right = 0.0
    button.anchor_top = 0.0
    button.anchor_bottom = 0.0
    button.add_theme_font_size_override("font_size", 19 if label_text.length() == 1 else 14)
    button.add_theme_color_override("font_color", Color(0.98, 0.97, 0.91))
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    var face_color := Color(0.055, 0.09, 0.07, 0.88)
    match label_text:
        "A": face_color = Color(0.12, 0.56, 0.22, 0.94)
        "B": face_color = Color(0.72, 0.12, 0.10, 0.94)
        "X": face_color = Color(0.20, 0.37, 0.72, 0.94)
        "Y": face_color = Color(0.82, 0.57, 0.10, 0.95)
        "R": face_color = Color(0.12, 0.15, 0.18, 0.92)
        "Z": face_color = Color(0.38, 0.20, 0.58, 0.95)
    button.add_theme_stylebox_override("normal", _button_style(face_color, true))
    button.add_theme_stylebox_override("hover", _button_style(face_color.lightened(0.12), true))
    button.add_theme_stylebox_override("pressed", _button_style(face_color.darkened(0.22), true))
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.focus_mode = Control.FOCUS_NONE
    add_child(button)
    return button

func _button_style(color: Color, circular: bool = false) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = Color(0.88, 0.89, 0.82, 0.92)
    style.set_border_width_all(2)
    style.set_corner_radius_all(999 if circular else 12)
    style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
    style.shadow_size = 5
    style.content_margin_left = 4
    style.content_margin_right = 4
    style.content_margin_top = 4
    style.content_margin_bottom = 4
    return style

func _layout_buttons() -> void:
    var viewport_size := get_viewport_rect().size
    var ui_scale := GameSettings.ui_scale if is_instance_valid(GameSettings) else 1.0
    var device_scale := clampf(viewport_size.x / 430.0, 0.82, 1.18)
    var scale_factor := ui_scale * device_scale
    var face := 62.0 * scale_factor
    var gap := 8.0 * scale_factor
    var right_x := viewport_size.x - face - 18.0 * scale_factor
    var cluster_y := viewport_size.y - face * 2.0 - 26.0 * scale_factor
    # A is the large primary button; B sits left, X above B, and Y above A.
    _place_button(jump_button, right_x, cluster_y + face + gap, face, face)
    _place_button(fire_button, right_x - face * 0.82, cluster_y + face * 0.52, face * 0.82, face * 0.82)
    _place_button(reload_button, right_x - face * 0.82, cluster_y - face * 0.10, face * 0.76, face * 0.76)
    _place_button(switch_button, right_x + face * 0.10, cluster_y - face * 0.58, face * 0.76, face * 0.76)
    _place_button(run_button, 18.0 * scale_factor, 18.0 * scale_factor, 70.0 * scale_factor, 42.0 * scale_factor)
    _place_button(interact_button, right_x - face * 1.62, cluster_y + face * 1.20, face * 0.86, face * 0.62)
    for button in [run_button, jump_button, fire_button, reload_button, switch_button, interact_button]:
        button.add_theme_font_size_override("font_size", roundi(clampf(18.0 * scale_factor, 14.0, 23.0)))
    joystick_center = Vector2((112.0 if viewport_size.x >= 480.0 else 88.0) * scale_factor, viewport_size.y - 112.0 * scale_factor)
    joystick_radius = (68.0 if viewport_size.x >= 480.0 else 56.0) * scale_factor
    look_center = Vector2(viewport_size.x - 112.0 * scale_factor, viewport_size.y * 0.27)
    look_radius = 48.0 * scale_factor
    queue_redraw()

func apply_ui_scale() -> void:
    _layout_buttons()

func _place_button(button: Button, left: float, top: float, button_width: float, button_height: float) -> void:
    if is_instance_valid(button):
        button.position = Vector2(left, top)
        button.size = Vector2(button_width, button_height)
        button.custom_minimum_size = Vector2(button_width, button_height)

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed and joystick_touch == -1 and event.position.x < get_viewport_rect().size.x * 0.43 and event.position.y > get_viewport_rect().size.y * 0.48:
            joystick_touch = event.index
            _update_joystick(event.position)
            get_viewport().set_input_as_handled()
        elif event.pressed and look_touch == -1 and event.position.x > get_viewport_rect().size.x * 0.62 and event.position.y > get_viewport_rect().size.y * 0.18 and event.position.y < get_viewport_rect().size.y * 0.58:
            look_touch = event.index
            _update_look(event.position)
            get_viewport().set_input_as_handled()
        elif not event.pressed and event.index == joystick_touch:
            joystick_touch = -1
            joystick_vector = Vector2.ZERO
            queue_redraw()
            get_viewport().set_input_as_handled()
        elif not event.pressed and event.index == look_touch:
            look_touch = -1
            look_vector = Vector2.ZERO
            queue_redraw()
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and event.index == joystick_touch:
        _update_joystick(event.position)
        get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and event.index == look_touch:
        _update_look(event.position)
        get_viewport().set_input_as_handled()

func _update_joystick(screen_position: Vector2) -> void:
    joystick_vector = (screen_position - joystick_center).limit_length(joystick_radius) / joystick_radius
    queue_redraw()

func _update_look(screen_position: Vector2) -> void:
    look_vector = (screen_position - look_center).limit_length(look_radius) / look_radius
    queue_redraw()

func get_move_vector() -> Vector2:
    return joystick_vector

func get_look_vector() -> Vector2:
    return look_vector

func is_running() -> bool:
    return run_pressed

func consume_jump() -> bool:
    var requested := jump_requested
    jump_requested = false
    return requested

func consume_fire() -> bool:
    return fire_pressed

func consume_reload() -> bool:
    var requested := reload_requested
    reload_requested = false
    return requested

func consume_weapon_switch() -> bool:
    var requested := switch_requested
    switch_requested = false
    return requested

func consume_interact() -> bool:
    var requested := interact_requested
    interact_requested = false
    return requested

func set_interaction_available(available: bool, label: String = "") -> void:
    if not is_instance_valid(interact_button):
        return
    interact_button.visible = available and OS.has_feature("mobile")
    var normalized := label.to_upper()
    if normalized.contains("DESCEND") or normalized.contains("DOWN"):
        interact_button.text = "Z"
    elif normalized.contains("CLIMB") or normalized.contains("UP"):
        interact_button.text = "Z"
    elif normalized.contains("DRIVE"):
        interact_button.text = "Z"
    elif normalized.contains("EXIT") or normalized.contains("LEAVE"):
        interact_button.text = "Z"
    elif not label.is_empty():
        interact_button.text = "Z"
    else:
        interact_button.text = "USE"

func set_weapon_name(value: String) -> void:
    weapon_label = value
    if is_instance_valid(switch_button):
        switch_button.text = "WEAPON" if value.is_empty() else value

func _draw() -> void:
    if OS.has_feature("mobile"):
        draw_circle(joystick_center, joystick_radius, Color(0.035, 0.055, 0.045, 0.42))
        draw_arc(joystick_center, joystick_radius, 0.0, TAU, 56, Color(0.78, 0.83, 0.7, 0.72), 3.0)
        draw_circle(joystick_center + joystick_vector * joystick_radius, 27.0, Color(0.76, 0.82, 0.68, 0.68))
        # C-stick zone: the right thumb controls camera look, like Dolphin's overlay.
        draw_circle(look_center, look_radius, Color(0.035, 0.055, 0.045, 0.32))
        draw_arc(look_center, look_radius, 0.0, TAU, 48, Color(0.82, 0.76, 0.48, 0.62), 2.5)
        draw_circle(look_center + look_vector * look_radius, 18.0, Color(0.78, 0.68, 0.40, 0.62))
