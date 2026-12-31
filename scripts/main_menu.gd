extends Control

var _menu_panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _menu_buttons: Array[Button] = []
var _settings_overlay: PanelContainer

func _ready() -> void:
    add_to_group("main_menu")
    get_viewport().size_changed.connect(_layout_menu)
    _build()
    print("DINO_MAIN_MENU_READY: startup menu and five actions created")

func _build() -> void:
    var bg := ColorRect.new()
    bg.color = Color(0.012, 0.022, 0.018, 1)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    _menu_panel = PanelContainer.new()
    _menu_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
    add_child(_menu_panel)
    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 14)
    _menu_panel.add_child(layout)
    _title_label = Label.new()
    _title_label.text = GameSettings.text("title")
    _title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    layout.add_child(_title_label)
    _subtitle_label = Label.new()
    _subtitle_label.text = GameSettings.text("subtitle")
    _subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    layout.add_child(_subtitle_label)
    _add_button(layout, "start", func(): StageProgress.start_stage(1))
    _add_button(layout, "continue", func(): StageProgress.start_stage(StageProgress.highest_unlocked_stage))
    _add_button(layout, "stages", func(): get_tree().change_scene_to_file("res://scenes/StageSelect.tscn"))
    _add_button(layout, "settings", _show_settings)
    _add_button(layout, "exit", func(): get_tree().quit())
    _layout_menu()

func _layout_menu() -> void:
    if not is_instance_valid(_menu_panel):
        return
    var viewport_size := get_viewport_rect().size
    var scale_factor := GameSettings.ui_scale * clampf(viewport_size.x / 430.0, 0.82, 1.18)
    var panel_size := Vector2(minf(600.0, viewport_size.x * 0.94), minf(720.0, viewport_size.y * 0.92))
    _menu_panel.size = panel_size
    _menu_panel.position = (viewport_size - panel_size) * 0.5
    _title_label.add_theme_font_size_override("font_size", roundi(clampf(40.0 * scale_factor, 28.0, 48.0)))
    _subtitle_label.add_theme_font_size_override("font_size", roundi(clampf(23.0 * scale_factor, 17.0, 30.0)))
    for button in _menu_buttons:
        button.custom_minimum_size = Vector2(0.0, clampf(70.0 * GameSettings.ui_scale, 56.0, 92.0))
        button.add_theme_font_size_override("font_size", roundi(clampf(27.0 * scale_factor, 20.0, 36.0)))
    if is_instance_valid(_settings_overlay):
        _settings_overlay.size = Vector2(minf(560.0, viewport_size.x * 0.92), minf(700.0, viewport_size.y * 0.92))
        _settings_overlay.position = (viewport_size - _settings_overlay.size) * 0.5

func apply_ui_scale() -> void:
    _layout_menu()

func _add_button(parent: VBoxContainer, key: String, action: Callable) -> void:
    var button := Button.new()
    button.text = GameSettings.text(key)
    button.custom_minimum_size = Vector2(0, 68)
    button.add_theme_font_size_override("font_size", 27)
    button.pressed.connect(action)
    parent.add_child(button)
    _menu_buttons.append(button)

func _show_settings() -> void:
    if is_instance_valid(_settings_overlay):
        _settings_overlay.queue_free()
    _settings_overlay = PanelContainer.new()
    _settings_overlay.name = "SettingsOverlay"
    _settings_overlay.set_anchors_preset(Control.PRESET_TOP_LEFT)
    add_child(_settings_overlay)
    _layout_menu()
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 16)
    _settings_overlay.add_child(column)
    var heading := Label.new()
    heading.text = GameSettings.text("settings_title")
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_font_size_override("font_size", 24)
    column.add_child(heading)

    var quality_label := Label.new()
    quality_label.text = GameSettings.text("quality")
    column.add_child(quality_label)
    var quality := OptionButton.new()
    for key in ["low", "medium", "high"]:
        quality.add_item(GameSettings.text(key))
    quality.select(GameSettings.graphics_quality)
    quality.item_selected.connect(func(index: int): GameSettings.set_graphics_quality(index))
    column.add_child(quality)

    var language_label := Label.new()
    language_label.text = GameSettings.text("language")
    column.add_child(language_label)
    var language := OptionButton.new()
    language.add_item(GameSettings.text("english"), 0)
    language.add_item(GameSettings.text("persian"), 1)
    language.select(1 if GameSettings.language == "fa" else 0)
    language.item_selected.connect(func(index: int):
        GameSettings.set_language("fa" if index == 1 else "en")
        get_tree().reload_current_scene()
    )
    column.add_child(language)

    var volume_label := Label.new()
    volume_label.text = GameSettings.text("volume")
    column.add_child(volume_label)
    var volume := HSlider.new()
    volume.min_value = 0.0
    volume.max_value = 1.0
    volume.step = 0.05
    volume.value = GameSettings.master_volume
    volume.value_changed.connect(func(value: float): GameSettings.set_master_volume(value))
    column.add_child(volume)

    var ui_scale_label := Label.new()
    ui_scale_label.text = GameSettings.localized("UI SIZE", "اندازه رابط کاربری")
    column.add_child(ui_scale_label)
    var ui_scale_slider := HSlider.new()
    ui_scale_slider.min_value = 0.8
    ui_scale_slider.max_value = 1.5
    ui_scale_slider.step = 0.05
    ui_scale_slider.value = GameSettings.ui_scale
    ui_scale_slider.value_changed.connect(func(value: float): GameSettings.set_ui_scale(value))
    column.add_child(ui_scale_slider)

    var fov_label := Label.new()
    fov_label.text = GameSettings.localized("CAMERA FIELD OF VIEW", "میدان دید دوربین")
    column.add_child(fov_label)
    var fov_slider := HSlider.new()
    fov_slider.min_value = 55.0
    fov_slider.max_value = 90.0
    fov_slider.step = 1.0
    fov_slider.value = GameSettings.camera_fov
    fov_slider.value_changed.connect(func(value: float): GameSettings.set_camera_fov(value))
    column.add_child(fov_slider)

    var back := Button.new()
    back.text = GameSettings.text("back")
    back.custom_minimum_size.y = 52
    back.pressed.connect(func():
        _settings_overlay.queue_free()
        _settings_overlay = null
    )
    column.add_child(back)
