extends Control

const NAMES_EN := ["THE FORBIDDEN JUNGLE", "HERBIVORE VALLEY", "THE ABANDONED LAB", "THE BLACK MARSH", "THE HUNTING GROUNDS", "HEART OF THE ISLAND"]
const NAMES_FA := ["جنگل ممنوعه", "دره گیاه‌خواران", "آزمایشگاه متروکه", "مرداب سیاه", "محدوده شکار", "قلب جزیره"]
const DESCRIPTIONS_EN := ["Explore the first jungle sector.", "Survive the giant herbivores.", "Enter the restricted genetics complex.", "Cross the predator-filled marsh.", "Face the island apex hunters.", "Reach the island core."]
const DESCRIPTIONS_FA := ["در نخستین منطقه جنگلی کاوش کنید.", "از دایناسورهای عظیم گیاه‌خوار جان سالم به در ببرید.", "وارد مجتمع ژنتیک محرمانه شوید.", "از مرداب پر از شکارچی عبور کنید.", "با شکارچیان رأس هرم غذایی روبه‌رو شوید.", "به هسته جزیره برسید."]

func _ready() -> void:
    _build_menu()

func _build_menu() -> void:
    var bg := ColorRect.new()
    bg.color = Color(0.012, 0.022, 0.018, 1)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var title := Label.new()
    title.text = GameSettings.text("stages")
    title.position = Vector2(32, 24)
    title.size = Vector2(700, 58)
    title.add_theme_font_size_override("font_size", 32)
    add_child(title)
    var subtitle := Label.new()
    subtitle.text = GameSettings.text("campaign")
    subtitle.position = Vector2(34, 82)
    subtitle.size = Vector2(700, 34)
    add_child(subtitle)
    var list := VBoxContainer.new()
    list.position = Vector2(32, 142)
    list.size = Vector2(760, 510)
    list.add_theme_constant_override("separation", 9)
    add_child(list)
    var names: Array = NAMES_FA if GameSettings.language == "fa" else NAMES_EN
    var descriptions: Array = DESCRIPTIONS_FA if GameSettings.language == "fa" else DESCRIPTIONS_EN
    for index in range(6):
        var stage := index + 1
        var button := Button.new()
        var unlocked := StageProgress.is_unlocked(stage)
        var status := GameSettings.text("unlocked") if unlocked else GameSettings.text("locked")
        button.text = "%02d   %s   —   %s" % [stage, names[index], status]
        button.custom_minimum_size = Vector2(720, 64)
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.disabled = not unlocked
        button.add_theme_font_size_override("font_size", 18)
        button.tooltip_text = descriptions[index]
        button.pressed.connect(StageProgress.start_stage.bind(stage))
        list.add_child(button)
    var back := Button.new()
    back.text = GameSettings.text("back")
    back.position = Vector2(32, 665)
    back.size = Vector2(220, 54)
    back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
    add_child(back)
