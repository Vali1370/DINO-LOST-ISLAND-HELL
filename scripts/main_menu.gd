extends Control

func _ready() -> void:
    _build()

func _build() -> void:
    var bg := ColorRect.new()
    bg.color = Color(0.012, 0.022, 0.018, 1)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.position = Vector2(-270, -290)
    panel.size = Vector2(540, 580)
    add_child(panel)
    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 14)
    panel.add_child(layout)
    var title := Label.new()
    title.text = GameSettings.text("title")
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 28)
    layout.add_child(title)
    var subtitle := Label.new()
    subtitle.text = GameSettings.text("subtitle")
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    layout.add_child(subtitle)
    _add_button(layout, "start", func(): StageProgress.start_stage(1))
    _add_button(layout, "continue", func(): StageProgress.start_stage(StageProgress.highest_unlocked_stage))
    _add_button(layout, "stages", func(): get_tree().change_scene_to_file("res://scenes/StageSelect.tscn"))
    _add_button(layout, "settings", _show_settings)
    _add_button(layout, "exit", func(): get_tree().quit())

func _add_button(parent: VBoxContainer, key: String, action: Callable) -> void:
    var button := Button.new()
    button.text = GameSettings.text(key)
    button.custom_minimum_size = Vector2(0, 58)
    button.add_theme_font_size_override("font_size", 19)
    button.pressed.connect(action)
    parent.add_child(button)

func _show_settings() -> void:
    var overlay := PanelContainer.new()
    overlay.name = "SettingsOverlay"
    overlay.set_anchors_preset(Control.PRESET_CENTER)
    overlay.position = Vector2(-255, -235)
    overlay.size = Vector2(510, 470)
    add_child(overlay)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 16)
    overlay.add_child(column)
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

    var back := Button.new()
    back.text = GameSettings.text("back")
    back.custom_minimum_size.y = 52
    back.pressed.connect(overlay.queue_free)
    column.add_child(back)
