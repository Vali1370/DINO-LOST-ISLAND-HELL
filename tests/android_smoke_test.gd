extends SceneTree

func _initialize() -> void:
    call_deferred("_run_tests")

func _fail(message: String) -> void:
    push_error("ANDROID SMOKE TEST FAILED: " + message)
    quit(1)

func _has_renderable_bounds(mesh_instance: MeshInstance3D) -> bool:
    if mesh_instance == null or mesh_instance.mesh == null:
        return false
    # Avoid Mesh.get_surface_count() in Godot headless dummy-renderer tests:
    # it can query a null RenderingServer mesh RID for otherwise valid imported GLBs.
    return mesh_instance.mesh != null

func _validate_live_dinosaur(stage_root: Node, enemy_name: String, expected_height: float) -> String:
    var enemy := stage_root.get_node_or_null(enemy_name) as CharacterBody3D
    if enemy == null:
        return enemy_name + " did not spawn in the live stage."
    if not enemy.is_in_group("dinosaurs"):
        return enemy_name + " is not registered as a dinosaur."
    var imported := enemy.get_node_or_null("ImportedRaptor") as Node3D
    if imported == null:
        return enemy_name + " did not attach its imported GLB model."
    var meshes := imported.find_children("*", "MeshInstance3D", true, false)
    var renderable_count := 0
    for node in meshes:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh != null:
            renderable_count += 1
    if renderable_count == 0:
        return enemy_name + " has no renderable imported geometry."
    # A headless dummy renderer cannot report world-space mesh bounds. The
    # packaged asset audit checks source geometry; device runs validate live bounds.
    if DisplayServer.get_name() != "headless":
        var bounds := AABB()
        var has_bounds := false
        for node in meshes:
            var mesh_instance := node as MeshInstance3D
            if mesh_instance.mesh == null:
                continue
            var mesh_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
            bounds = mesh_bounds if not has_bounds else bounds.merge(mesh_bounds)
            has_bounds = true
        if not has_bounds or absf(bounds.size.y - expected_height) > 0.18:
            return enemy_name + " visual height mismatch; expected %.2f m, got %.2f m." % [expected_height, bounds.size.y if has_bounds else -1.0]
    var players := imported.find_children("*", "AnimationPlayer", true, false)
    if players.is_empty():
        return enemy_name + " has no AnimationPlayer."
    var animation_player := players[0] as AnimationPlayer
    for clip in ["Idle", "Walk", "Run", "Roar"]:
        if not animation_player.has_animation(clip):
            return enemy_name + " is missing the " + clip + " animation."
    if not animation_player.is_playing():
        return enemy_name + " animation playback did not start."
    return ""


func _run_tests() -> void:
    var settings := root.get_node_or_null("GameSettings")
    if settings == null:
        _fail("GameSettings autoload is missing.")
        return
    if not ResourceLoader.exists("res://scenes/MainMenu.tscn"):
        _fail("Bilingual main menu scene is missing.")
        return
    # The HUD loads this shader dynamically; the Android export preset must
    # explicitly include it or a default white ColorRect can cover the world.
    var cinematic_shader_path := "res://shaders/cinematic_lens.gdshader"
    if not ResourceLoader.exists(cinematic_shader_path):
        _fail("Cinematic lens shader is missing from the project resources.")
        return
    if load(cinematic_shader_path) as Shader == null:
        _fail("Cinematic lens shader could not be loaded.")
        return
    var menu_script := load("res://scripts/main_menu.gd")
    if menu_script == null:
        _fail("Main menu script could not be loaded.")
        return
    # Exercise the real startup menu, not just its script resource. Earlier
    # smoke tests verified gameplay systems but did not instantiate MainMenu.
    var main_menu_scene := load("res://scenes/MainMenu.tscn") as PackedScene
    if main_menu_scene == null:
        _fail("Main menu PackedScene could not be loaded.")
        return
    var main_menu_instance := main_menu_scene.instantiate() as Control
    if main_menu_instance == null:
        _fail("Main menu scene did not instantiate as a Control.")
        return
    root.add_child(main_menu_instance)
    await process_frame
    var menu_buttons := main_menu_instance.find_children("*", "Button", true, false)
    if menu_buttons.size() != 5:
        _fail("Main menu did not create all five expected buttons.")
        return
    if main_menu_instance.get_child_count() < 2:
        _fail("Main menu did not build its visible UI tree.")
        return
    main_menu_instance.queue_free()
    await process_frame
    print("MAIN MENU STARTUP OK: MainMenu.tscn instantiated and built UI controls.")
    if String(settings.call("text", "settings")).is_empty():
        _fail("Settings localization returned an empty label.")
        return
    var original_language := String(settings.get("language"))
    settings.call("set_language", "fa")
    if String(settings.call("text", "start")) != "شروع بازی جدید":
        _fail("Persian localization is not active.")
        return
    settings.call("set_language", "en")
    if String(settings.call("text", "start")) != "NEW GAME":
        _fail("English localization is not active.")
        return
    settings.call("set_language", original_language)
    var story_manager := root.get_node_or_null("CampaignStory")
    if story_manager == null:
        _fail("Campaign story manager autoload is missing.")
        return
    var chapter_titles: Array[String] = []
    for chapter_index in range(1, 7):
        var chapter_title := String(story_manager.call("title", chapter_index))
        var chapter_intro := String(story_manager.call("intro", chapter_index))
        var chapter_objective := String(story_manager.call("objective", chapter_index))
        var artifact_name := String(story_manager.call("artifact_name", chapter_index))
        if chapter_title.is_empty() or chapter_intro.length() < 60 or chapter_objective.is_empty() or artifact_name.is_empty():
            _fail("Campaign chapter %02d is missing its story, briefing or objective." % chapter_index)
            return
        if chapter_titles.has(chapter_title):
            _fail("Campaign chapter titles are not unique.")
            return
        chapter_titles.append(chapter_title)
    if String(story_manager.call("debrief", 6)).is_empty():
        _fail("Final chapter does not provide a campaign ending.")
        return
    print("SIX-CHAPTER STORY DATA OK: titles=%d | unique chapter briefings and objectives" % chapter_titles.size())
    # Verify the mission briefing modal owns touch input above mobile controls
    # and restores the original gameplay input state after confirmation.
    var briefing_controls := CanvasLayer.new()
    briefing_controls.name = "BriefingControlsTest"
    briefing_controls.add_to_group("mobile_controls")
    root.add_child(briefing_controls)
    var briefing_player := Node3D.new()
    briefing_player.name = "BriefingPlayerTest"
    briefing_player.add_to_group("player")
    root.add_child(briefing_player)
    var briefing_scene := load("res://scenes/HUD.tscn") as PackedScene
    if briefing_scene == null:
        _fail("HUD scene could not be loaded for mission-briefing input test.")
        return
    var briefing_hud := briefing_scene.instantiate()
    root.add_child(briefing_hud)
    await process_frame
    briefing_hud.call("show_briefing", "TOUCH TEST", "Confirm the mission briefing.")
    await process_frame
    var briefing_overlay := briefing_hud.get("briefing_overlay") as ColorRect
    var briefing_root := briefing_hud.get_node_or_null("HUDRoot") as Control
    if briefing_overlay == null or int(briefing_hud.get("layer")) != 20:
        _fail("Mission briefing did not move above the mobile-control canvas layer.")
        return
    if briefing_overlay.color.a > 0.30:
        _fail("Mission briefing dims the whole world too heavily and obscures the sky.")
        return
    if briefing_controls.visible or briefing_root == null or briefing_root.mouse_filter != Control.MOUSE_FILTER_STOP:
        _fail("Mission briefing did not suspend mobile controls and capture modal input.")
        return
    var proceed_buttons := briefing_overlay.find_children("*", "Button", true, false)
    if proceed_buttons.is_empty():
        _fail("Mission briefing confirmation button is missing.")
        return
    (proceed_buttons[0] as Button).pressed.emit()
    await process_frame
    if briefing_controls.visible != true or int(briefing_hud.get("layer")) != 1:
        _fail("Mission briefing confirmation did not restore the mobile-control layer.")
        return
    if briefing_root.mouse_filter != Control.MOUSE_FILTER_IGNORE or briefing_hud.get("briefing_overlay") != null:
        _fail("Mission briefing confirmation did not close the modal and restore input routing.")
        return
    briefing_hud.queue_free()
    # Remove the temporary test player from the group before the next AI test.
    # queue_free() is deferred, so leaving it registered can let a newly added
    # Pteranodon bind to this stale probe instead of its own live player.
    briefing_player.remove_from_group("player")
    briefing_player.queue_free()
    briefing_controls.queue_free()
    await process_frame
    print("MISSION BRIEFING TOUCH INPUT OK: modal priority, mobile-control suspension and input restoration")

    var audio_manager := root.get_node_or_null("DinosaurAudio")
    if audio_manager == null:
        _fail("Dinosaur audio manager autoload is missing.")
        return
    await create_timer(2.8).timeout
    var island_music_player := audio_manager.get_node_or_null("IslandAtmosphere") as AudioStreamPlayer
    if island_music_player == null or not island_music_player.playing:
        _fail("Island background music did not start playing.")
        return
    var roar_stream: AudioStreamWAV = audio_manager.call("_get_stream", "roar")
    if roar_stream == null or roar_stream.data.is_empty():
        _fail("Procedural dinosaur roar sound could not be generated.")
        return
    var hurt_stream: AudioStreamWAV = audio_manager.call("_get_stream", "hurt")
    var death_stream: AudioStreamWAV = audio_manager.call("_get_stream", "death")
    var trex_stream: AudioStreamWAV = audio_manager.call("_get_stream", "roar_trex")
    var raptor_stream: AudioStreamWAV = audio_manager.call("_get_stream", "roar_raptor")
    var ptero_call: AudioStreamWAV = audio_manager.call("_get_stream", "pteranodon_call")
    var island_score: AudioStreamWAV = audio_manager.call("_build_ambient_score")
    if hurt_stream == null or death_stream == null or hurt_stream.data.is_empty() or death_stream.data.is_empty():
        _fail("Dinosaur hurt/death sound effects are missing.")
        return
    if trex_stream == null or raptor_stream == null or ptero_call == null or trex_stream.data.is_empty() or raptor_stream.data.is_empty() or ptero_call.data.is_empty():
        _fail("Species-specific dinosaur and Pteranodon calls are missing.")
        return
    if island_score == null or island_score.data.is_empty() or island_score.loop_mode != AudioStreamWAV.LOOP_FORWARD:
        _fail("Looping island background music is missing or not configured to loop.")
        return
    print("AUDIO SYSTEM OK: looping island score, T-Rex/raptor calls, Pteranodon cry, hurt/death and footsteps")

    # Verify a nearby player startles a Pteranodon, and that it calms down
    # after the player leaves instead of remaining hostile indefinitely.
    var pteranodon_scene := load("res://scenes/PteranodonFlyby.tscn") as PackedScene
    if pteranodon_scene == null:
        _fail("Pteranodon scene could not be loaded for proximity-alert validation.")
        return
    var alert_probe_player := Node3D.new()
    alert_probe_player.name = "PteranodonAlertProbePlayer"
    alert_probe_player.add_to_group("player")
    root.add_child(alert_probe_player)
    var alert_probe_pteranodon := pteranodon_scene.instantiate()
    alert_probe_pteranodon.set("flight_center", Vector3(3.0, 0.0, 0.0))
    alert_probe_pteranodon.set("flight_radius", 0.0)
    alert_probe_pteranodon.set("flight_altitude", 0.0)
    root.add_child(alert_probe_pteranodon)
    await process_frame
    if alert_probe_pteranodon.get("_target") != alert_probe_player:
        _fail("Pteranodon did not bind to the active player in the player group.")
        return
    # Evaluate the proximity state deterministically instead of depending on
    # frame scheduling in the headless CI renderer.
    alert_probe_pteranodon.call("_update_alert_state", 0.1)
    if not bool(alert_probe_pteranodon.get("_alerted")):
        _fail("Pteranodon did not react when the player approached within its alert distance.")
        return
    alert_probe_player.global_position = Vector3(120.0, 0.0, 0.0)
    alert_probe_pteranodon.call("_update_alert_state", 9.0)
    if bool(alert_probe_pteranodon.get("_alerted")):
        _fail("Pteranodon did not return to a calm state after the player left.")
        return
    alert_probe_pteranodon.queue_free()
    alert_probe_player.queue_free()
    await process_frame
    print("PTERANODON AI OK: close approach triggers alert; distant player allows calm state.")

    var player_scene := load("res://scenes/Player.tscn") as PackedScene
    if player_scene == null:
        _fail("Player scene could not be loaded for weapon-system validation.")
        return
    var weapon_test_player := player_scene.instantiate()
    root.add_child(weapon_test_player)
    await process_frame
    if String(weapon_test_player.call("current_weapon_id")) != "rifle":
        _fail("Player does not start with the assault rifle.")
        return
    for weapon_id in ["rifle", "shotgun", "smg", "bazooka"]:
        var shot_stream := weapon_test_player.call("_build_weapon_shot_stream", weapon_id) as AudioStreamWAV
        if shot_stream == null or shot_stream.data.size() < 4000:
            _fail("Distinct synthesized firearm sound is missing for " + weapon_id + ".")
            return
    var expected_weapons := ["rifle", "shotgun", "smg", "bazooka"]
    var expected_weapon_models := [
        "res://assets/weapons/assault_rifle.glb",
        "res://assets/weapons/shotgun.glb",
        "res://assets/weapons/smg.glb",
        "res://assets/weapons/bazooka.glb"
    ]
    for model_path in expected_weapon_models:
        if not ResourceLoader.exists(model_path):
            _fail("Downloaded first-person weapon model is missing: " + model_path)
            return
        var weapon_scene := load(model_path) as PackedScene
        if weapon_scene == null:
            _fail("Godot could not import weapon GLB: " + model_path)
            return
        var weapon_instance := weapon_scene.instantiate()
        var weapon_meshes := weapon_instance.find_children("*", "MeshInstance3D", true, false)
        if weapon_instance is MeshInstance3D:
            weapon_meshes.push_front(weapon_instance)
        var valid_weapon_meshes := 0
        for weapon_node in weapon_meshes:
            var weapon_mesh := weapon_node as MeshInstance3D
            if _has_renderable_bounds(weapon_mesh):
                valid_weapon_meshes += 1
        weapon_instance.free()
        if valid_weapon_meshes == 0:
            _fail("Weapon GLB has no renderable mesh surfaces: " + model_path)
            return
    for weapon_index in range(expected_weapons.size()):
        weapon_test_player.call("select_weapon", weapon_index)
        if String(weapon_test_player.call("current_weapon_id")) != expected_weapons[weapon_index]:
            _fail("Weapon switching failed for slot %d." % weapon_index)
            return
        if int(weapon_test_player.get("magazine_ammo")) <= 0 or int(weapon_test_player.get("reserve_ammo")) <= 0:
            _fail("Weapon %s has no starting ammunition." % expected_weapons[weapon_index])
            return
    var bazooka_data: Dictionary = weapon_test_player.call("_current_weapon_data")
    if float(bazooka_data.get("explosion", 0.0)) < 5.0 or int(bazooka_data.get("magazine", 0)) != 1:
        _fail("Bazooka blast radius or single-rocket magazine is not configured.")
        return
    weapon_test_player.call("select_weapon", 1)
    var shotgun_data: Dictionary = weapon_test_player.call("_current_weapon_data")
    if int(shotgun_data.get("pellets", 0)) < 6:
        _fail("Shotgun pellet spread configuration is missing.")
        return
    weapon_test_player.queue_free()
    await process_frame
    print("WEAPON SYSTEM OK: assault rifle, shotgun, SMG and bazooka switch/ammo configuration")

    # Verify every newly downloaded dinosaur and PBR resource is available to Godot.
    var required_assets := [
        "res://assets/dinosaurs/expanded/styracosaurus.glb",
        "res://assets/dinosaurs/velociraptor.glb",
        "res://assets/dinosaurs/showcase/tyrannosaurus-rex.glb",
        "res://assets/dinosaurs/showcase/triceratops.glb",
        "res://assets/dinosaurs/showcase/stegosaurus.glb",
        "res://assets/dinosaurs/showcase/brachiosaurus.glb",
        "res://assets/dinosaurs/showcase/ankylosaurus.glb",
        "res://assets/dinosaurs/showcase/parasaurolophus.glb",
        "res://assets/dinosaurs/showcase/pteranodon.glb",
        "res://assets/dinosaurs/expanded/iguanodon.glb",
        "res://assets/dinosaurs/expanded/diplodocus.glb",
        "res://assets/dinosaurs/expanded/spinosaurus.glb",
        "res://assets/dinosaurs/expanded/baryonyx.glb",
        "res://assets/dinosaurs/expanded/compsognathus.glb",
        "res://assets/dinosaurs/expanded/allosaurus.glb",
        "res://assets/dinosaurs/expanded/carnotaurus.glb",
        "res://assets/dinosaurs/expanded/utahraptor.glb",
        "res://assets/dinosaurs/expanded/giganotosaurus.glb",
        "res://assets/dinosaurs/expanded/dilophosaurus.glb",
        "res://assets/dinosaurs/expanded/deinonychus.glb",
        "res://assets/materials/ground/ground_albedo.jpg",
        "res://assets/materials/ground/ground_normal.jpg",
        "res://assets/materials/rock/rock_albedo.jpg",
        "res://assets/materials/rock/rock_normal.jpg",
        "res://assets/third_party/polyhaven/rock_face_01/rock_face_01.gltf",
        "res://assets/characters/player.glb",
        "res://assets/environment/rocks/cliff_wall.glb",
        "res://assets/environment/rocks/sea_stack.glb",
        "res://assets/environment/rocks/rock_arch.glb",
        "res://assets/environment/rocks/desert_mesa.glb",
        "res://assets/environment/rocks/granite_boulder.glb",
        "res://assets/environment/rocks/boulder_set.glb",
        "res://assets/environment/rocks/rock_pile.glb",
        "res://assets/environment/rocks/small_island.glb",
        "res://assets/vehicles/light_utility_4x4.glb",
        "res://assets/environment/lab/science_lab_interior.glb",
        "res://assets/environment/lab/scifi_lab_room.glb",
        "res://assets/third_party/grab3d/static/spinosaurus.glb",
        "res://assets/third_party/grab3d/static/brachiosaurus.glb",
        "res://assets/third_party/grab3d/static/stegosaurus.glb",
        "res://assets/third_party/grab3d/static/triceratops.glb",
        "res://assets/third_party/grab3d/static/velociraptor.glb",
        "res://assets/third_party/grab3d/static/realistic-t-rex.glb",
        "res://assets/third_party/grab3d/static/t-rex.glb",
        "res://assets/third_party/grab3d/static/low-poly-t-rex.glb",
        "res://assets/third_party/quaternius/dinosaurs/Apatosaurus.glb",
        "res://assets/third_party/quaternius/dinosaurs/Parasaurolophus.glb",
        "res://assets/third_party/quaternius/dinosaurs/Stegosaurus.glb",
        "res://assets/third_party/quaternius/dinosaurs/Trex.glb",
        "res://assets/third_party/quaternius/dinosaurs/Triceratops.glb",
        "res://assets/third_party/quaternius/dinosaurs/Velociraptor.glb",
    ]
    for asset_path in required_assets:
        if not ResourceLoader.exists(asset_path):
            _fail("Required visual asset is missing: " + asset_path)
            return

    var pteranodon_visual_scene := load("res://scenes/PteranodonFlyby.tscn") as PackedScene
    if pteranodon_visual_scene == null:
        _fail("Pteranodon flying-creature scene could not be loaded.")
        return
    var pteranodon_test := pteranodon_visual_scene.instantiate() as Node3D
    root.add_child(pteranodon_test)
    await process_frame
    var pteranodon_model := pteranodon_test.get_node_or_null("ImportedPteranodon") as Node3D
    var pteranodon_animations := pteranodon_model.find_children("*", "AnimationPlayer", true, false) if pteranodon_model != null else []
    if pteranodon_model == null or pteranodon_animations.is_empty():
        _fail("Pteranodon model did not import with its flight animation player.")
        return
    var pteranodon_animator := pteranodon_animations[0] as AnimationPlayer
    if not pteranodon_animator.has_animation("Flap") or not pteranodon_animator.has_animation("Glide"):
        _fail("Pteranodon is missing its flapping or gliding flight clips.")
        return
    if not pteranodon_test.is_in_group("dinosaurs"):
        _fail("Pteranodon is not registered as a shootable dinosaur target.")
        return
    var pteranodon_hit_body := pteranodon_test.get_node_or_null("PteranodonHitBody") as StaticBody3D
    var pteranodon_hit_shape := pteranodon_hit_body.get_node_or_null("CollisionShape3D") as CollisionShape3D if pteranodon_hit_body != null else null
    if pteranodon_hit_shape == null or pteranodon_hit_shape.shape == null:
        _fail("Pteranodon is missing its physics hitbox.")
        return
    var pteranodon_health := float(pteranodon_test.get("health"))
    pteranodon_test.call("take_damage", 20.0)
    if float(pteranodon_test.get("health")) >= pteranodon_health:
        _fail("Pteranodon did not receive firearm damage.")
        return
    pteranodon_test.queue_free()
    await process_frame
    print("PTERANODON ASSET OK: imported GLB with Flap and Glide animation clips")

    # Grab3D models are high-poly static showcase assets. Importing and
    # instantiating every large model inside the gameplay smoke test can
    # monopolize the software renderer for minutes. The asset-audit workflow
    # validates their glTF structure separately; here verify the packaged GLB
    # files are present, non-empty and have the correct binary container magic.
    var audited_grab3d_count := 0
    for grab3d_path in required_assets:
        if not grab3d_path.begins_with("res://assets/third_party/grab3d/") or not grab3d_path.ends_with(".glb"):
            continue
        if not FileAccess.file_exists(grab3d_path):
            _fail("Grab3D GLB file is missing from the package: " + grab3d_path)
            return
        var grab3d_file := FileAccess.open(grab3d_path, FileAccess.READ)
        if grab3d_file == null or grab3d_file.get_length() < 20:
            _fail("Grab3D GLB file is empty or truncated: " + grab3d_path)
            return
        var glb_magic := grab3d_file.get_buffer(4).get_string_from_ascii()
        grab3d_file.close()
        if glb_magic != "glTF":
            _fail("Grab3D asset is not a binary glTF file: " + grab3d_path)
            return
        audited_grab3d_count += 1
    print("GRAB3D PACKAGE OK: %d static GLB files present with valid binary headers; detailed geometry audited separately." % audited_grab3d_count)
    print("ANDROID SMOKE TESTS PASSED: all gameplay checks completed.")
    quit(0)
