extends Node

const CHAPTERS := [
    {
        "title_en":"THE FORBIDDEN JUNGLE", "title_fa":"جنگل ممنوعه",
        "intro_en":"A rescue team lands after the island's emergency beacon goes silent. The extraction aircraft is damaged. Find the field radio module and reach the old ranger relay before nightfall.",
        "intro_fa":"پس از خاموش‌شدن چراغ اضطراری جزیره، گروه نجات وارد منطقه می‌شود. هواپیمای خروج آسیب دیده است. ماژول رادیویی را پیدا کنید و پیش از تاریکی به ایستگاه مخابراتی برسید.",
        "objective_en":"Recover the field radio module", "objective_fa":"ماژول رادیویی گروه را پیدا کنید",
        "artifact_en":"FIELD RADIO MODULE", "artifact_fa":"ماژول رادیویی",
        "pickup_en":"Radio module recovered. The ranger relay has a weak signal.", "pickup_fa":"ماژول رادیویی پیدا شد؛ ایستگاه جنگلبانی هنوز سیگنال ضعیفی دارد.",
        "exit_en":"Reach the ranger relay", "exit_fa":"به ایستگاه مخابراتی جنگلبانی برسید",
        "debrief_en":"The relay reveals a surviving research convoy moving inland.", "debrief_fa":"پیام ایستگاه از یک کاروان تحقیقاتی زنده در عمق جزیره خبر می‌دهد."
    },
    {
        "title_en":"HERBIVORE VALLEY", "title_fa":"درهٔ گیاه‌خواران",
        "intro_en":"The convoy's last coordinates lead into a wide valley. Herds are stampeding away from the research complex. Recover the convoy's route recorder and cross the ravine bridge.",
        "intro_fa":"آخرین مختصات کاروان به دره‌ای وسیع می‌رسد. گله‌ها از مرکز تحقیقاتی فرار می‌کنند. ثبت‌کنندهٔ مسیر کاروان را پیدا کنید و از پل دره عبور کنید.",
        "objective_en":"Find the convoy route recorder", "objective_fa":"ثبت‌کنندهٔ مسیر کاروان را پیدا کنید",
        "artifact_en":"ROUTE RECORDER", "artifact_fa":"ثبت‌کنندهٔ مسیر",
        "pickup_en":"The recorder contains a distress call from the genetics wing.", "pickup_fa":"ثبت‌کننده پیام اضطراری بخش ژنتیک را در خود دارد.",
        "exit_en":"Reach the ravine crossing", "exit_fa":"به گذرگاه پل دره برسید",
        "debrief_en":"The distress call names a sealed genetics wing and a missing scientist.", "debrief_fa":"پیام اضطراری از بخش ژنتیک مهروموم‌شده و دانشمند ناپدیدشده‌ای نام می‌برد."
    },
    {
        "title_en":"THE ABANDONED LAB", "title_fa":"آزمایشگاه متروکه",
        "intro_en":"You reach the genetics complex. Emergency power is failing and containment doors are open. Retrieve the black-box research archive and escape through the underground service route.",
        "intro_fa":"به مجتمع ژنتیک می‌رسید. برق اضطراری رو به خاموشی است و درهای مهار باز مانده‌اند. آرشیو جعبه‌سیاه تحقیقات را بازیابی کنید و از مسیر خدمات زیرزمینی خارج شوید.",
        "objective_en":"Recover the black-box archive", "objective_fa":"آرشیو جعبه‌سیاه را بازیابی کنید",
        "artifact_en":"BLACK-BOX ARCHIVE", "artifact_fa":"آرشیو جعبه‌سیاه",
        "pickup_en":"Archive recovered. The experiments were designed to control migration.", "pickup_fa":"آرشیو بازیابی شد؛ آزمایش‌ها برای کنترل مهاجرت دایناسورها طراحی شده بودند.",
        "exit_en":"Reach the underground service lift", "exit_fa":"به آسانسور خدمات زیرزمینی برسید",
        "debrief_en":"The archive points to a failed bio-control signal beneath the marsh.", "debrief_fa":"آرشیو از سیگنال کنترل زیستی معیوبی در زیر مرداب خبر می‌دهد."
    },
    {
        "title_en":"THE BLACK MARSH", "title_fa":"مرداب سیاه",
        "intro_en":"The signal source lies beneath a flooded pumping station. A large aquatic predator patrols the channels. Restart the pump array and retrieve its signal key.",
        "intro_fa":"منبع سیگنال زیر ایستگاه پمپاژ غرق‌شده قرار دارد. شکارچی عظیم آبزی در کانال‌ها گشت می‌زند. سامانهٔ پمپ‌ها را راه‌اندازی و کلید سیگنال را پیدا کنید.",
        "objective_en":"Recover the bio-signal key", "objective_fa":"کلید سیگنال زیستی را پیدا کنید",
        "artifact_en":"BIO-SIGNAL KEY", "artifact_fa":"کلید سیگنال زیستی",
        "pickup_en":"The key unlocks a freight route to the abandoned settlement.", "pickup_fa":"این کلید مسیر باری به سکونتگاه متروکه را باز می‌کند.",
        "exit_en":"Reach the freight causeway", "exit_fa":"به مسیر حمل‌ونقل باری برسید",
        "debrief_en":"The signal is being amplified from an industrial power station.", "debrief_fa":"سیگنال از یک نیروگاه صنعتی تقویت می‌شود."
    },
    {
        "title_en":"THE HUNTING GROUNDS", "title_fa":"محدودهٔ شکار",
        "intro_en":"The freight route ends in an abandoned settlement and quarry. Apex predators have claimed the streets. Restore the transit lift and obtain the reactor access code.",
        "intro_fa":"مسیر باری به سکونتگاه و معدن متروکه ختم می‌شود. شکارچیان رأس هرم غذایی خیابان‌ها را تصرف کرده‌اند. آسانسور حمل‌ونقل را فعال و کد دسترسی راکتور را پیدا کنید.",
        "objective_en":"Find the reactor access code", "objective_fa":"کد دسترسی راکتور را پیدا کنید",
        "artifact_en":"REACTOR ACCESS CODE", "artifact_fa":"کد دسترسی راکتور",
        "pickup_en":"The access code confirms the island core is still active.", "pickup_fa":"کد دسترسی تأیید می‌کند که هستهٔ جزیره هنوز فعال است.",
        "exit_en":"Reach the island core entrance", "exit_fa":"به ورودی هستهٔ جزیره برسید",
        "debrief_en":"The core is broadcasting a command that draws every predator toward it.", "debrief_fa":"هسته فرمانی پخش می‌کند که همهٔ شکارچیان را به‌سوی خود می‌کشاند."
    },
    {
        "title_en":"HEART OF THE ISLAND", "title_fa":"قلب جزیره",
        "intro_en":"At the island's energy core, the source of the migration signal is finally in reach. Disable the control array, defeat the apex specimen and shut down the reactor.",
        "intro_fa":"در مرکز انرژی جزیره، سرانجام به منبع سیگنال مهاجرت می‌رسید. سامانهٔ کنترل را از کار بیندازید، نمونهٔ رأس هرم را شکست دهید و راکتور را خاموش کنید.",
        "objective_en":"Obtain the reactor shutdown key", "objective_fa":"کلید خاموش‌کردن راکتور را به دست آورید",
        "artifact_en":"REACTOR SHUTDOWN KEY", "artifact_fa":"کلید خاموش‌کردن راکتور",
        "pickup_en":"Shutdown key acquired. The core is exposed.", "pickup_fa":"کلید خاموش‌سازی به دست آمد؛ هسته اکنون آسیب‌پذیر است.",
        "exit_en":"Reach the reactor control chamber", "exit_fa":"به اتاق کنترل راکتور برسید",
        "debrief_en":"The control signal is silent. The survivors can finally leave the island.", "debrief_fa":"سیگنال کنترل خاموش شد. بازماندگان سرانجام می‌توانند جزیره را ترک کنند."
    }
]

func _chapter(stage: int) -> Dictionary:
    return CHAPTERS[clampi(stage - 1, 0, CHAPTERS.size() - 1)]

func _localized(chapter: Dictionary, key: String) -> String:
    var suffix := "fa" if GameSettings.language == "fa" else "en"
    return String(chapter.get(key + "_" + suffix, chapter.get(key + "_en", "")))

func title(stage: int) -> String:
    return _localized(_chapter(stage), "title")

func intro(stage: int) -> String:
    return _localized(_chapter(stage), "intro")

func objective(stage: int) -> String:
    return _localized(_chapter(stage), "objective")

func artifact_name(stage: int) -> String:
    return _localized(_chapter(stage), "artifact")

func pickup_message(stage: int) -> String:
    return _localized(_chapter(stage), "pickup")

func exit_objective(stage: int) -> String:
    return _localized(_chapter(stage), "exit")

func debrief(stage: int) -> String:
    return _localized(_chapter(stage), "debrief")
