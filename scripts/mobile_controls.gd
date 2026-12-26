extends Control

var joystick_center := Vector2(112.0, 0.0)
var joystick_radius := 68.0
var joystick_vector := Vector2.ZERO
var joystick_touch := -1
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
    run_button = _make_button("RUN", Vector2.ZERO, Vector2(88, 66))
    jump_button = _make_button("JUMP", Vector2.ZERO, Vector2(88, 66))
    fire_button = _make_button("FIRE", Vector2.ZERO, Vector2(88, 66))
    reload_button = _make_button("RELOAD", Vector2.ZERO, Vector2(88, 66))
    switch_button = _make_button("WEAPON", Vector2.ZERO, Vector2(88, 54))
    interact_button = _make_button("DESCEND", Vector2.ZERO, Vector2(112, 60))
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
    button.add_theme_font_size_override("font_size", 16)
    button.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_stylebox_override("normal", _button_style(Color(0.055, 0.09, 0.07, 0.88)))
    button.add_theme_stylebox_override("pressed", _button_style(Color(0.55, 0.16, 0.08, 0.96)))
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.focus_mode = Control.FOCUS_NONE
    add_child(button)
    return button

func _button_style(color: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = Color(0.72, 0.78, 0.65, 0.75)
    style.set_border_width_all(2)
    style.set_corner_radius_all(12)
    return style

func _layout_buttons() -> void:
    var viewport_size := get_viewport_rect().size
    var ui_scale := GameSettings.ui_scale if is_instance_valid(GameSettings) else 1.0
    var device_scale := clampf(viewport_size.x / 430.0, 0.82, 1.18)
    var scale_factor := ui_scale * device_scale
    var button_width := (86.0 if viewport_size.x < 480.0 else 92.0) * scale_factor
    var button_height := (60.0 if viewport_size.x < 480.0 else 66.0) * scale_factor
    var gap := 9.0 * scale_factor
    var right_x := viewport_size.x - button_width - 12.0
    var left_x := right_x - button_width - gap
    var top_y := viewport_size.y - button_height * 2.0 - 20.0
    _place_button(run_button, left_x, top_y + button_height + gap, button_width, button_height)
    _place_button(jump_button, right_x, top_y + button_height + gap, button_width, button_height)
    _place_button(fire_button, left_x, top_y, button_width, button_height)
    _place_button(reload_button, right_x, top_y, button_width, button_height)
    _place_button(switch_button, right_x, maxf(10.0, top_y - button_height * 0.82), button_width, button_height * 0.72)
    _place_button(interact_button, viewport_size.x * 0.5 - button_width * 0.68, maxf(10.0, top_y - button_height * 0.92), button_width * 1.36, button_height * 0.86)
    interact_button.add_theme_font_size_override("font_size", roundi(clampf(16.0 * scale_factor, 13.0, 22.0)))
    for button in [run_button, jump_button, fire_button, reload_button, switch_button]:
        button.add_theme_font_size_override("font_size", roundi(clampf(16.0 * scale_factor, 13.0, 22.0)))
    joystick_center = Vector2((112.0 if viewport_size.x >= 480.0 else 88.0) * scale_factor, viewport_size.y - 112.0 * scale_factor)
    joystick_radius = (68.0 if viewport_size.x >= 480.0 else 56.0) * scale_factor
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
        elif not event.pressed and event.index == joystick_touch:
            joystick_touch = -1
            joystick_vector = Vector2.ZERO
            queue_redraw()
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and event.index == joystick_touch:
        _update_joystick(event.position)
        get_viewport().set_input_as_handled()

func _update_joystick(screen_position: Vector2) -> void:
    joystick_vector = (screen_position - joystick_center).limit_length(joystick_radius) / joystick_radius
    queue_redraw()

func get_move_vector() -> Vector2:
    return joystick_vector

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
        interact_button.text = "DESCEND"
    elif normalized.contains("CLIMB") or normalized.contains("UP"):
        interact_button.text = "CLIMB"
    elif normalized.contains("DRIVE"):
        interact_button.text = "DRIVE"
    elif normalized.contains("EXIT") or normalized.contains("LEAVE"):
        interact_button.text = "EXIT"
    elif not label.is_empty():
        interact_button.text = "USE"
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
