extends Control

const STAGE_NAMES := [
    "THE FORBIDDEN JUNGLE",
    "HERBIVORE VALLEY",
    "THE ABANDONED LAB",
    "THE BLACK MARSH",
    "THE HUNTING GROUNDS",
    "HEART OF THE ISLAND"
]
const STAGE_DESCRIPTIONS := [
    "Find your way through the first infected forest.",
    "Survive the massive herbivores roaming the valley.",
    "Enter the abandoned genetics research facility.",
    "Cross the fog-covered marsh and its predators.",
    "Face the island's apex hunters.",
    "Reach the island core and survive the final nightmare."
]

func _ready() -> void:
    _build_menu()

func _build_menu() -> void:
    var background := ColorRect.new()
    background.color = Color(0.012, 0.022, 0.018, 1)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)

    var title := Label.new()
    title.text = "DINO: LOST ISLAND HELL"
    title.position = Vector2(32, 24)
    title.size = Vector2(700, 58)
    title.add_theme_font_size_override("font_size", 32)
    title.add_theme_color_override("font_color", Color(0.82, 0.88, 0.72))
    add_child(title)

    var subtitle := Label.new()
    subtitle.text = "CAMPAIGN SELECT  /  SURVIVE THE SIX SECTORS"
    subtitle.position = Vector2(34, 82)
    subtitle.size = Vector2(700, 34)
    subtitle.add_theme_font_size_override("font_size", 16)
    subtitle.add_theme_color_override("font_color", Color(0.55, 0.68, 0.53))
    add_child(subtitle)

    var list := VBoxContainer.new()
    list.position = Vector2(32, 142)
    list.size = Vector2(760, 540)
    list.add_theme_constant_override("separation", 10)
    add_child(list)

    for index in range(6):
        var stage := index + 1
        var button := Button.new()
        var unlocked := StageProgress.is_unlocked(stage)
        var status := "UNLOCKED" if unlocked else "LOCKED"
        button.text = " %02d   %s     —     %s" % [stage, STAGE_NAMES[index], status]
        button.custom_minimum_size = Vector2(720, 66)
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.disabled = not unlocked
        button.add_theme_font_size_override("font_size", 18)
        button.tooltip_text = STAGE_DESCRIPTIONS[index]
        button.pressed.connect(StageProgress.start_stage.bind(stage))
        list.add_child(button)

    var footer := Label.new()
    footer.text = "Complete each mission to unlock the next sector. Progress is saved on this device."
    footer.position = Vector2(34, 690)
    footer.size = Vector2(900, 28)
    footer.add_theme_font_size_override("font_size", 14)
    footer.add_theme_color_override("font_color", Color(0.56, 0.62, 0.53))
    add_child(footer)

    var credits := Label.new()
    credits.text = "3D assets: vinish.dev (CC BY 4.0)  |  Poly Haven + ambientCG (CC0)"
    credits.position = Vector2(34, 720)
    credits.size = Vector2(900, 24)
    credits.add_theme_font_size_override("font_size", 12)
    credits.add_theme_color_override("font_color", Color(0.42, 0.50, 0.43))
    add_child(credits)
