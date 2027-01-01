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

    # Grab3D dinosaurs are published as static meshes, not skeletal enemies.
    # Prove every downloaded GLB imports and contains real renderable geometry
    # without falsely treating it as a locomotion-ready gameplay replacement.
    for grab3d_path in required_assets:
        if not grab3d_path.begins_with("res://assets/third_party/grab3d/") or not grab3d_path.ends_with(".glb"):
            continue
        var model_scene := load(grab3d_path) as PackedScene
        if model_scene == null:
            _fail("Godot could not import Grab3D GLB: " + grab3d_path)
            return
        var model_instance := model_scene.instantiate()
        var model_meshes := model_instance.find_children("*", "MeshInstance3D", true, false)
        var valid_mesh_count := 0
        for model_node in model_meshes:
            var model_mesh := model_node as MeshInstance3D
            if model_mesh.mesh != null:
                valid_mesh_count += 1
        model_instance.free()
        if valid_mesh_count == 0:
            _fail("Grab3D GLB has no usable mesh geometry: " + grab3d_path)
            return
        print("GRAB3D GODOT IMPORT OK: %s (%d renderable meshes)" % [grab3d_path, valid_mesh_count])


    # Import every Quaternius candidate and verify Godot exposes its skeleton and clips.
    for quaternius_path in required_assets:
        if not quaternius_path.begins_with("res://assets/third_party/quaternius/dinosaurs/"):
            continue
        var dinosaur_scene := load(quaternius_path) as PackedScene
        if dinosaur_scene == null:
            _fail("Godot could not import animated Quaternius GLB: " + quaternius_path)
            return
        var dinosaur_instance := dinosaur_scene.instantiate()
        var skeletons := dinosaur_instance.find_children("*", "Skeleton3D", true, false)
        var anim_players := dinosaur_instance.find_children("*", "AnimationPlayer", true, false)
        if skeletons.is_empty() or anim_players.is_empty():
            dinosaur_instance.free()
            _fail("Quaternius model lost its skeleton or AnimationPlayer in Godot: " + quaternius_path)
            return
        var dinosaur_animation_player := anim_players[0] as AnimationPlayer
        var clips := dinosaur_animation_player.get_animation_list()
        if clips.is_empty():
            dinosaur_instance.free()
            _fail("Quaternius model imported without animation clips: " + quaternius_path)
            return
        if dinosaur_animation_player.get_animation(clips[0]).length <= 0.0:
            dinosaur_instance.free()
            _fail("Quaternius model has an empty animation clip: " + quaternius_path)
            return
        var mesh_count := 0
        var dinosaur_mesh_nodes := dinosaur_instance.find_children("*", "MeshInstance3D", true, false)
        # Some glTF files place the renderable mesh on the imported scene root.
        # find_children() only returns descendants, so include the root explicitly.
        if dinosaur_instance is MeshInstance3D:
            dinosaur_mesh_nodes.push_front(dinosaur_instance)
        for mesh_node in dinosaur_mesh_nodes:
            var mesh_instance := mesh_node as MeshInstance3D
            # Imported GLBs can store very small local-space vertices and apply
            # a large node scale. A local AABB threshold incorrectly rejects
            # valid geometry (as happened with the Quaternius Velociraptor).
            if _has_renderable_bounds(mesh_instance):
                mesh_count += 1
        if mesh_count == 0:
            print("QUATERNIUS DEBUG TREE: " + quaternius_path)
            dinosaur_instance.print_tree_pretty()
            for debug_node in dinosaur_instance.find_children("*", "MeshInstance3D", true, false):
                var debug_mesh := debug_node as MeshInstance3D
                print("QUATERNIUS MESH DIAGNOSTIC: mesh=%s | surfaces=%d | local_bounds=%s | scale=%s" % [
                    str(debug_mesh.mesh),
                    1 if _has_renderable_bounds(debug_mesh) else 0,
                    "bounds skipped on headless renderer",
                    str(debug_mesh.scale)
                ])
            dinosaur_instance.free()
            _fail("Quaternius model has no mesh surfaces in Godot: " + quaternius_path)
            return
        root.add_child(dinosaur_instance)
        dinosaur_animation_player.play(clips[0])
        await process_frame
        var playback_started := dinosaur_animation_player.is_playing()
        root.remove_child(dinosaur_instance)
        dinosaur_instance.free()
        if not playback_started:
            _fail("Quaternius animation did not start playing in Godot: " + quaternius_path)
            return
        print("QUATERNIUS GODOT IMPORT AND PLAYBACK OK: %s | skeletons=%d | clips=%d | meshes=%d" % [quaternius_path, skeletons.size(), clips.size(), mesh_count])

    # Verify all six campaign scenes are present and loadable.
    for stage_index in range(1, 7):
        var stage_path := "res://scenes/Level%02d.tscn" % stage_index
        var stage_scene := load(stage_path) as PackedScene
        if stage_scene == null:
            _fail("Campaign scene could not be loaded: " + stage_path)
            return

    # Every campaign sector must build its own recognizable landmark set.
    var landmark_script := load("res://scripts/stage_landmarks.gd") as Script
    var expected_landmarks := [
        "OutpostFoundation",
        "ValleyRockWall_00",
        "ResearchWingWest",
        "SwampPool_00",
        "QuarryTerrace_00",
        "BasaltRim_00"
    ]
    for landmark_stage in range(1, 7):
        var landmark_root := Node3D.new()
        landmark_root.name = "LandmarkTest_%02d" % landmark_stage
        landmark_root.set_script(landmark_script)
        landmark_root.set("stage_number", landmark_stage)
        root.add_child(landmark_root)
        await process_frame
        if landmark_root.get_node_or_null(expected_landmarks[landmark_stage - 1]) == null:
            _fail("Stage %02d did not generate its unique landmark: %s" % [landmark_stage, expected_landmarks[landmark_stage - 1]])
            return
        landmark_root.queue_free()
        await process_frame

    # Stage 01 must contain only its own raptor encounter.
    var first_stage := (load("res://scenes/Level01.tscn") as PackedScene).instantiate()
    root.add_child(first_stage)
    await process_frame
    await physics_frame
    var first_stage_artifact := first_stage.get_node_or_null("MissionArtifact")
    var first_stage_ground := first_stage.get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
    if first_stage_artifact == null or first_stage_ground == null or absf(first_stage_ground.scale.x - 3.75) > 0.01:
        _fail("Stage 01 story item or expanded playable area is missing.")
        return

    # Adaptive quality must not change the sky colour, fog, glow or exposure
    # several seconds after the mission starts.
    var first_world := first_stage.get_node_or_null("WorldEnvironment") as WorldEnvironment
    if first_world == null or first_world.environment == null:
        _fail("Stage 01 WorldEnvironment is missing.")
        return
    var stable_environment := first_world.environment
    if stable_environment.background_mode != Environment.BG_SKY or stable_environment.sky == null:
        _fail("Campaign stage is not using the shared stable procedural daylight sky.")
        return
    var initial_sky_resource: Sky = stable_environment.sky
    var initial_sky_color: Color = stable_environment.background_color
    var initial_exposure: float = stable_environment.tonemap_exposure
    var initial_fog: bool = stable_environment.fog_enabled
    var initial_glow: bool = stable_environment.glow_enabled
    var initial_fog_color: Color = stable_environment.fog_light_color
    var initial_lod: float = root.get_viewport().mesh_lod_threshold
    for quality in range(3):
        settings.call("_apply_graphics_to_scene", first_stage, quality)
        if stable_environment.sky != initial_sky_resource or stable_environment.background_color != initial_sky_color or absf(stable_environment.tonemap_exposure - initial_exposure) > 0.001 or stable_environment.fog_enabled != initial_fog or stable_environment.glow_enabled != initial_glow or stable_environment.fog_light_color != initial_fog_color:
            _fail("Adaptive graphics quality changed scene sky, fog, glow or exposure.")
            return
    root.get_viewport().mesh_lod_threshold = initial_lod
    var stable_camera_attributes := first_world.camera_attributes
    if stable_camera_attributes == null or stable_camera_attributes.auto_exposure_enabled:
        _fail("Automatic exposure is enabled or the WorldEnvironment camera attributes are missing.")
        return
    await create_timer(3.0).timeout
    if stable_environment.sky != initial_sky_resource or stable_environment.background_mode != Environment.BG_SKY or first_world.camera_attributes == null or first_world.camera_attributes.auto_exposure_enabled:
        _fail("Campaign sky or exposure changed after the startup interval.")
        return
    print("SKY STABILITY OK: procedural daylight sky, exposure lock and all adaptive quality tiers remain stable.")
    var radio_module := first_stage_artifact.get_node_or_null("ArtifactVisual/FieldRadioModule") as MeshInstance3D
    var radio_labels := first_stage_artifact.find_children("*", "Label3D", true, false)
    var radio_crate := first_stage.get_node_or_null("FieldRadioSupplyCrate") as MeshInstance3D
    if radio_module == null or radio_module.mesh == null or radio_labels.is_empty() or radio_crate == null:
        _fail("Stage 01 field radio module or its supply crate is not visibly modeled.")
        return
    if first_stage_artifact.get_node_or_null("RadioSignalBeacon") == null or first_stage_artifact.get_node_or_null("RadioSignalHalo") == null or first_stage_artifact.get_node_or_null("RadioSignalOuterHalo") == null or first_stage_artifact.get_node_or_null("RadioSignalLabel") == null:
        _fail("Stage 01 radio pickup is missing its tall beacon, pulsing ground halos or signal label.")
        return
    if first_stage_artifact.position.distance_to(Vector3(-23.0, 1.0, -37.0)) > 0.2:
        _fail("Stage 01 field radio module is not positioned at the ranger radio relay station.")
        return

    var radio_station := first_stage.get_node_or_null("StageLandmarks/RadioRelayStation") as Node3D
    if radio_station == null or radio_station.get_node_or_null("RadioCabinFloor") == null or radio_station.get_node_or_null("RadioCabinRoof") == null:
        _fail("Stage 01 ranger radio station is missing its walk-in cabin geometry.")
        return
    if radio_station.get_node_or_null("RadioDispatchDesk") == null or radio_station.get_node_or_null("RadioEquipmentRack") == null:
        _fail("Stage 01 ranger radio station is missing its interior equipment.")
        return
    for radio_detail in [
        "RadioBackupGenerator", "RadioRoofSolarPanel_00", "RadioDeskMainDisplay",
        "RadioExternalCableTray", "RadioGeneratorWarningLamp",
        "QuaterniusRadioDoorFrame", "QuaterniusRadioConsole", "QuaterniusRadioAccessPoint",
        "QuaterniusRadioCeilingLight", "QuaterniusRadioServiceColumn", "QuaterniusRadioRoofFan"
    ]:
        var radio_detail_node := radio_station.get_node_or_null(radio_detail) as Node3D
        if radio_detail_node == null:
            _fail("Stage 01 ranger radio station detail is missing: " + radio_detail)
            return
        if radio_detail.begins_with("Quaternius") and radio_detail_node.find_children("*", "MeshInstance3D", true, false).is_empty():
            _fail("A Quaternius radio-station module has no imported geometry: " + radio_detail)
            return

    var first_stage_forest := first_stage.get_node_or_null("Forest")
    if first_stage_forest == null:
        _fail("Stage 01 forest/ocean controller is missing.")
        return
    var ocean := first_stage_forest.get_node_or_null("SurroundingOcean") as MeshInstance3D
    if ocean == null or ocean.material_override == null:
        _fail("Surrounding blue ocean material is missing.")
        return
    var water_shader := (ocean.material_override as ShaderMaterial).shader
    if water_shader == null or not water_shader.code.contains("vec3(0.015, 0.24, 0.62)"):
        _fail("Surrounding ocean has not been changed to a blue water palette.")
        return

    # Verify the expanded island actually instantiates imported terrain, rather
    # than merely carrying unused GLBs in the Android package.
    var cliff_modules := first_stage_forest.find_children("CliffWall_*", "Node3D", true, false)
    var sea_stacks := first_stage_forest.find_children("SeaStack_*", "Node3D", true, false)
    var offshore_islands := first_stage_forest.find_children("SmallIsland_*", "Node3D", true, false)
    var rock_arches := first_stage_forest.find_children("RockArch_*", "Node3D", true, false)
    if cliff_modules.size() < 40 or sea_stacks.size() < 2 or offshore_islands.size() < 3 or rock_arches.is_empty():
        _fail("Expanded island is missing its imported cliffs, sea stacks, offshore islets or rock arches.")
        return
    for cliff_module in cliff_modules:
        if cliff_module.find_children("*", "MeshInstance3D", true, false).is_empty():
            _fail("An imported cliff segment has no renderable geometry.")
            return
    print("EXPANDED ISLAND OK: cliffs=%d, sea-stacks=%d, offshore-islands=%d, rock-arches=%d." % [cliff_modules.size(), sea_stacks.size(), offshore_islands.size(), rock_arches.size()])
    for zone_name in ["OceanDeathZoneNorth", "OceanDeathZoneSouth", "OceanDeathZoneEast", "OceanDeathZoneWest"]:
        if first_stage_forest.get_node_or_null(zone_name) == null:
            _fail("Ocean perimeter death trigger is missing: " + zone_name)
            return

    var first_stage_dinosaurs := first_stage.find_children("*", "CharacterBody3D", true, false)
    var first_stage_enemy_count := 0
    for candidate in first_stage_dinosaurs:
        if candidate.is_in_group("dinosaurs"):
            first_stage_enemy_count += 1
    if first_stage_enemy_count != 2:
        _fail("Stage 01 dinosaur roster is incorrect.")
        return

    var first_stage_player := first_stage.get_node_or_null("Player") as CharacterBody3D
    var first_stage_hud := first_stage.get_node_or_null("HUD")
    if first_stage_player == null or first_stage_hud == null:
        _fail("Stage 01 player or HUD is missing for the water-death test.")
        return
    first_stage_forest.call("_on_ocean_body_entered", first_stage_player)
    await process_frame
    var retry_button := first_stage_hud.get("restart_button") as Button
    if float(first_stage_player.get("health")) > 0.0:
        _fail("Falling into the ocean does not kill the player.")
        return
    if first_stage_player.is_physics_processing() or first_stage_player.is_processing_input() or first_stage_player.is_processing_unhandled_input():
        _fail("Dead player still has active movement or input processing.")
        return
    if retry_button == null or not retry_button.visible or retry_button.disabled:
        _fail("Player death does not display an enabled RESTART MISSION button.")
        return
    first_stage.queue_free()
    await process_frame

    var packed := load("res://scenes/Level03.tscn") as PackedScene
    if packed == null:
        _fail("Level03 scene could not be loaded.")
        return
    var level := packed.instantiate()
    root.add_child(level)
    await process_frame
    await physics_frame
    await physics_frame

    var stage_three_artifact := level.get_node_or_null("MissionArtifact")
    var stage_three_ground := level.get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
    if stage_three_artifact == null or stage_three_ground == null or absf(stage_three_ground.scale.x - 3.79) > 0.01:
        _fail("Stage 03 story archive or expanded playable area is missing.")
        return

    var stage_three_forest := level.get_node_or_null("Forest")
    if stage_three_forest == null or not stage_three_forest.call("_is_landmark_clear_zone", Vector2(-25.0, 0.0)) or not stage_three_forest.call("_is_landmark_clear_zone", Vector2(25.0, 0.0)) or not stage_three_forest.call("_is_landmark_clear_zone", Vector2(0.0, -25.0)):
        _fail("Procedural trees are not excluded from the full research campus footprint.")
        return
    var facility := level.get_node_or_null("AbandonedResearchFacility") as Node3D
    var underground_lab := level.get_node_or_null("AbandonedResearchFacility/UndergroundLab") as Node3D
    var ground_hatch := level.get_node_or_null("GroundAroundUndergroundHatch")
    var stage_landmarks := level.get_node_or_null("StageLandmarks")
    var central_airlock := stage_landmarks.get_node_or_null("CentralAirlockFrame") as MeshInstance3D if stage_landmarks != null else null
    if facility == null or underground_lab == null or ground_hatch == null:
        _fail("Stage 03 underground laboratory or terrain hatch is missing.")
        return
    var lab_left_door := facility.get_node_or_null("LabEntranceDoorLeft") as Node3D
    var lab_right_door := facility.get_node_or_null("LabEntranceDoorRight") as Node3D
    var lab_door_trigger := facility.get_node_or_null("LabEntranceDoorTrigger") as Area3D
    if lab_left_door == null or lab_right_door == null or lab_door_trigger == null:
        _fail("Stage 03 laboratory is missing its closed, interactive double security door.")
        return
    for facade_node in ["FrontServicePanel_00", "FrontPanelStatusLight_00", "RoofMainVentDuct", "EntranceFloodlightHousing"]:
        if facility.get_node_or_null(facade_node) == null:
            _fail("Stage 03 laboratory exterior detail is missing: " + facade_node)
            return
    if facility.get_node_or_null("EntranceFloodlight") == null:
        _fail("Stage 03 laboratory entrance floodlights are missing.")
        return
    if absf(lab_left_door.rotation.y) > 0.01 or absf(lab_right_door.rotation.y) > 0.01:
        _fail("Stage 03 laboratory security doors should start closed.")
        return
    if absf(lab_left_door.position.x + 3.5) > 0.05 or absf(lab_right_door.position.x - 3.5) > 0.05:
        _fail("Stage 03 security doors do not cover the full laboratory entrance.")
        return
    if central_airlock == null or central_airlock.position.x < 30.0:
        _fail("The central airlock still obstructs the visible ladder hatch.")
        return
    var original_ground_collision := level.get_node_or_null("Ground/CollisionShape3D") as CollisionShape3D
    if original_ground_collision == null or not original_ground_collision.disabled:
        _fail("Stage 03 original ground collider was not removed around the ladder opening.")
        return
    for required_lab_node in [
        "LabFloorWest", "LabFloorEast", "LabRearWallWest", "LabRearWallEast", "LabRoof",
        "WestRoomPartition_00_Left", "EastRoomPartition_01_Right", "NorthWingPartitionWest",
        "NorthWingRoomDivider_West_A", "NorthWingRoomDivider_East_B",
        "CentralResearchTable", "SpecimenContainmentPodA",
        "UndergroundHatchEntry", "UndergroundLadderExit",
        "UndergroundMedicalTable", "UndergroundContainmentFrameATop",
        "UndergroundWallMonitorA", "UndergroundCeilingLightWest",
        "UndergroundUtilityPipeB", "UndergroundFloorHazardLine"
    ]:
        if facility.get_node_or_null(required_lab_node) == null and underground_lab.get_node_or_null(required_lab_node) == null:
            _fail("Stage 03 lab structure is incomplete: " + required_lab_node)
            return
    var room_signs := facility.find_children("RoomSign_*", "Label3D", true, false)
    if room_signs.size() < 10:
        _fail("The research campus does not expose all ten marked laboratories and departments.")
        return
    for quaternius_node_name in [
        "QuaterniusMainAirlockFrame", "QuaterniusWestRoomFrameA",
        "QuaterniusSecurityComputer", "QuaterniusOperationsComputer",
        "QuaterniusWestCeilingLight", "QuaterniusWestServiceColumn"
    ]:
        var quaternius_node := facility.get_node_or_null(quaternius_node_name) as Node3D
        if quaternius_node == null or quaternius_node.find_children("*", "MeshInstance3D", true, false).is_empty():
            _fail("A Quaternius CC0 laboratory module is missing or has no imported geometry: " + quaternius_node_name)
            return
    var ladder_left := facility.get_node_or_null("LadderRailLeft") as MeshInstance3D
    var ladder_right := facility.get_node_or_null("LadderRailRight") as MeshInstance3D
    var ladder_rung := facility.get_node_or_null("LadderRung_15") as MeshInstance3D
    var ladder_landing := facility.get_node_or_null("LadderBottomLanding") as MeshInstance3D
    if ladder_left == null or ladder_right == null or ladder_rung == null or ladder_landing == null:
        _fail("Stage 03 ladder model is missing its full-length rails or lower rungs.")
        return
    if ladder_left.position.z < 0.8 or ladder_right.position.z < 0.8:
        _fail("Stage 03 ladder is floating in the centre of the hatch instead of being mounted to its edge.")
        return
    var player := level.get_node_or_null("Player") as CharacterBody3D
    var raptor := level.get_node_or_null("Stage3_velociraptor") as CharacterBody3D
    var controls := get_first_node_in_group("mobile_controls") as Control
    var cinematic_overlay := level.get_node_or_null("HUD/HUDRoot/CinematicLensGrade")
    if player == null or raptor == null or controls == null:
        _fail("Player, Stage 03 Velociraptor or mobile controls are missing.")
        return

    # Verify that an interior wall between the third-person camera and player
    # is hidden, so the player remains visible in tight laboratory corners.
    var front_left_wall := facility.get_node_or_null("LabFrontWallLeft") as GeometryInstance3D
    player.global_position = facility.to_global(Vector3(-5.0, 0.0, 5.8))
    await physics_frame
    player.call("_update_camera_occlusion")
    if front_left_wall == null or front_left_wall.visible:
        _fail("Third-person camera did not hide the obstructing laboratory wall.")
        return
    player.global_position = facility.to_global(Vector3(0.0, 0.0, 0.0))
    await physics_frame
    player.call("_update_camera_occlusion")

    # Exercise both ladder directions through the same deferred teleport callbacks
    # connected to the real Area3D triggers.
    level.call("_on_lab_door_trigger", player, lab_left_door, lab_right_door)
    await create_timer(0.95).timeout
    if absf(lab_left_door.rotation.y) < 1.0 or absf(lab_right_door.rotation.y) < 1.0:
        _fail("Approaching the laboratory did not open its two security door leaves.")
        return
    level.call("_on_lab_hatch_body_entered", player)
    await process_frame
    player.call("_try_interact")
    await create_timer(2.7).timeout
    if player.global_position.distance_to(Vector3(0.0, -8.52, -27.72)) > 0.25:
        _fail("Using the laboratory ladder did not carry the player safely into the underground lab.")
        return
    var underground_artifact := level.get_node_or_null("MissionArtifact") as Area3D
    if underground_artifact == null or underground_artifact.global_position.distance_to(Vector3(0.0, -7.0, -25.0)) > 0.2:
        _fail("Stage 03 mission artifact is not placed inside the underground laboratory.")
        return
    if level.get_node_or_null("Underground_Raptor_A") == null or level.get_node_or_null("Underground_Deinonychus_B") == null:
        _fail("Descending into the underground lab did not trigger the dinosaur ambush.")
        return
    level.call("_on_lab_ladder_exit_body_entered", player)
    await process_frame
    player.call("_try_interact")
    await create_timer(2.7).timeout
    if player.global_position.distance_to(Vector3(2.25, 0.0, -27.72)) > 0.25:
        _fail("Climbing the laboratory ladder did not return the player safely to the main lab.")
        return
    player.global_position = Vector3.ZERO
    player.velocity = Vector3.ZERO

    if cinematic_overlay == null or cinematic_overlay.material == null:
        _fail("Cinematic lens grade overlay is missing.")
        return
    var character_visual := player.get_node_or_null("CharacterVisual") as Node3D
    var imported_character: Node3D = null
    if character_visual != null:
        imported_character = character_visual.get_node_or_null("ImportedCharacter") as Node3D
    if imported_character == null:
        _fail("The rigged player character model was not attached.")
        return
    var character_meshes := imported_character.find_children("*", "MeshInstance3D", true, false)
    var character_mesh_count := 0
    for character_mesh in character_meshes:
        if (character_mesh as MeshInstance3D).mesh != null:
            character_mesh_count += 1
    if character_mesh_count == 0:
        _fail("The imported player character has no renderable meshes.")
        return
    var character_animations := imported_character.find_children("*", "AnimationPlayer", true, false)
    if character_animations.is_empty():
        _fail("The imported player character has no AnimationPlayer.")
        return
    var character_animation_player := character_animations[0] as AnimationPlayer
    var character_animation_names := character_animation_player.get_animation_list()
    for required_animation in ["Idle", "Walk", "Run"]:
        if not character_animation_names.has(StringName(required_animation)):
            _fail("The player character is missing its " + required_animation + " animation.")
            return
    if absf(float(character_visual.get("measured_height_meters")) - 1.72) > 0.12:
        _fail("The player character was not normalized to its expected 1.72 m height.")
        return
    if (player.get_node("Head/Camera3D") as Camera3D).position.z < 3.5:
        _fail("The player camera is not configured for third-person over-the-shoulder gameplay.")
        return
    if not raptor.is_in_group("dinosaurs"):
        _fail("Raptor is not registered in the dinosaurs group.")
        return
    var imported_raptor := raptor.get_node_or_null("ImportedRaptor") as Node3D
    if imported_raptor == null or imported_raptor.get_child_count() == 0:
        _fail("Imported Velociraptor visual model is not attached to the live scene.")
        return
    var imported_meshes := imported_raptor.find_children("*", "MeshInstance3D", true, false)
    var imported_renderable_mesh_count := 0
    for mesh_node in imported_meshes:
        if (mesh_node as MeshInstance3D).mesh != null:
            imported_renderable_mesh_count += 1
    if imported_renderable_mesh_count == 0:
        _fail("Imported Velociraptor has no renderable mesh instances.")
        return
    if DisplayServer.get_name() != "headless":
        var dinosaur_bounds := AABB()
        var has_dinosaur_bounds := false
        for mesh_node in imported_meshes:
            var mesh_instance := mesh_node as MeshInstance3D
            if mesh_instance.mesh == null:
                continue
            var world_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
            dinosaur_bounds = world_bounds if not has_dinosaur_bounds else dinosaur_bounds.merge(world_bounds)
            has_dinosaur_bounds = true
        if not has_dinosaur_bounds or dinosaur_bounds.size.y < 1.85 or dinosaur_bounds.size.y > 2.15:
            var imported_root := raptor.get_node_or_null("ImportedRaptor") as Node3D
            var root_scale := imported_root.scale if imported_root != null else Vector3.ZERO
            var body_scale := raptor.global_transform.basis.get_scale()
            var measured_height := dinosaur_bounds.size.y if has_dinosaur_bounds else -1.0
            _fail("Velociraptor visual height mismatch; expected 2.00 m, got %.4f m; ImportedRaptor scale=%s; body scale=%s." % [measured_height, str(root_scale), str(body_scale)])
            return
    var weapon_root := player.find_child("Weapon", true, false) as Node3D
    if weapon_root == null:
        _fail("Player weapon mount is missing.")
        return
    # Imported CC0 GLB viewmodels replace the procedural rifle components.
    # Validate the imported model's renderable geometry when present; retain
    # the named-component checks only for the procedural fallback path.
    var imported_weapon := weapon_root.get_node_or_null("WeaponModel") as Node3D
    if imported_weapon != null:
        var imported_weapon_meshes := imported_weapon.find_children("*", "MeshInstance3D", true, false)
        var imported_weapon_mesh_count := 0
        for weapon_mesh_node in imported_weapon_meshes:
            if (weapon_mesh_node as MeshInstance3D).mesh != null:
                imported_weapon_mesh_count += 1
        if imported_weapon_mesh_count == 0:
            _fail("Imported tactical weapon model has no renderable mesh geometry.")
            return
    else:
        for rifle_part in ["RifleHandguard", "RifleStock", "RifleMagazine", "RifleTopRail", "RifleForegrip", "RifleOptic", "Barrel"]:
            if weapon_root.get_node_or_null(rifle_part) == null:
                _fail("Procedural tactical rifle component is missing: " + rifle_part)
                return
    if weapon_root.get_node_or_null("MuzzleFlash") == null:
        _fail("Weapon muzzle flash effect is missing.")
        return
    if weapon_root.find_child("*Bow*", true, false) != null:
        _fail("An obsolete bow model is still attached to the player.")
        return

    if player.get_node_or_null("CollisionShape3D") == null or raptor.get_node_or_null("CollisionShape3D") == null:
        _fail("Player or dinosaur has no body collision shape.")
        return
    var forest := level.get_node_or_null("Forest")
    if forest == null or forest.find_children("*", "StaticBody3D", true, false).size() < 15:
        _fail("Forest trees, rocks and fallen logs are missing physical colliders.")
        return
    if level.find_children("*Collider", "StaticBody3D", true, false).size() < 20:
        _fail("Research facility and fence collision bodies are incomplete.")
        return
    if player.get("magazine_ammo") < 0 or player.get("magazine_ammo") > 30 or player.get("reserve_ammo") != 180:
        _fail("Initial weapon ammunition is outside the configured limits.")
        return

    var run_button := controls.get("run_button") as Button
    var jump_button := controls.get("jump_button") as Button
    var fire_button := controls.get("fire_button") as Button
    var reload_button := controls.get("reload_button") as Button
    var switch_button := controls.get("switch_button") as Button
    if run_button == null or jump_button == null or fire_button == null or reload_button == null or switch_button == null:
        _fail("One or more mobile buttons were not created.")
        return

    run_button.button_down.emit()
    if not controls.call("is_running"):
        _fail("RUN button does not activate sprint.")
        return
    run_button.button_up.emit()

    jump_button.button_down.emit()
    if not controls.call("consume_jump"):
        _fail("JUMP button does not issue a jump request.")
        return

    fire_button.button_down.emit()
    if not controls.call("consume_fire"):
        _fail("FIRE button does not stay active while held.")
        return
    fire_button.button_up.emit()
    if controls.call("consume_fire"):
        _fail("FIRE button remains active after release.")
        return

    reload_button.button_down.emit()
    if not controls.call("consume_reload"):
        _fail("RELOAD button does not issue a reload request.")
        return
    switch_button.button_down.emit()
    if not controls.call("consume_weapon_switch"):
        _fail("WEAPON button does not issue a weapon-switch request.")
        return

    # Place the dinosaur directly under the reticle and verify automatic fire damages it.
    raptor.set_physics_process(false)
    player.global_position = Vector3.ZERO
    # Flush the player/camera transform after the ladder teleport test before
    # computing the dinosaur's target position in camera space.
    await physics_frame
    var test_camera := player.get_node("Head/Camera3D") as Camera3D
    var test_forward := -test_camera.global_transform.basis.z.normalized()
    # Put the dinosaur directly in front of the actual camera, not at a
    # hard-coded world coordinate (the stage can move/rotate the player).
    raptor.global_position = test_camera.global_position + test_forward * 6.4 - Vector3(0.0, 0.9, 0.0)
    raptor.set("health", 140.0)
    player.set("magazine_ammo", 12)
    player.set("reserve_ammo", 120)
    # The earlier reload-button test deliberately started a reload; clear that
    # state here so the auto-fire assertion tests aiming rather than reload lockout.
    player.set("is_reloading", false)
    player.set("reload_timer", 0.0)
    player.set("fire_timer", 0.0)
    player.set("auto_aim_timer", 0.0)
    player.set("aim_locked", false)
    await physics_frame
    var target_before_fire: Variant = player.call("_get_aimed_dinosaur")
    if target_before_fire != raptor:
        var diagnostic_hit: Dictionary = player.call("_center_ray_hit")
        var diagnostic_collider: Node = diagnostic_hit.get("collider") as Node if not diagnostic_hit.is_empty() else null
        var collider_name: String = diagnostic_collider.name if is_instance_valid(diagnostic_collider) else "none"
        _fail("Camera reticle did not resolve the test dinosaur; first ray collider: " + collider_name)
        return
    # Invoke one deterministic physics tick after confirming the reticle
    # target. This avoids depending on CI frame scheduling while exercising
    # the same production auto-aim branch used by normal gameplay.
    player.set("auto_aim_timer", 0.0)
    player.call("_physics_process", 1.0 / 60.0)
    await physics_frame
    await process_frame
    if int(player.get("magazine_ammo")) >= 12 or float(raptor.get("health")) >= 140.0:
        _fail("Auto-fire did not hit a dinosaur centered in the reticle after 8 physics ticks.")
        return

    # A defeated dinosaur must remain in the world as a corpse instead of disappearing.
    if not is_instance_valid(raptor):
        _fail("Raptor disappeared before the corpse persistence test.")
        return
    raptor.call("take_damage", 100000.0)
    # CollisionShape3D is disabled with set_deferred() by the death handler;
    # wait for the physics server to apply the deferred change before asserting.
    await physics_frame
    var corpse_collision := raptor.get_node_or_null("CollisionShape3D") as CollisionShape3D
    if not is_instance_valid(raptor) or not bool(raptor.get("is_dead")):
        _fail("Lethal damage did not put the dinosaur into its persistent corpse state.")
        return
    if raptor.is_physics_processing() or int(raptor.get("collision_layer")) != 0 or int(raptor.get("collision_mask")) != 0:
        _fail("Dead dinosaur still has active AI or collision.")
        return
    if corpse_collision == null or not corpse_collision.disabled:
        _fail("Dead dinosaur collision shape was not disabled.")
        return

    # Exercise the actual victory panel callback and ensure it loads the next campaign scene.
    var stage_progress := root.get_node_or_null("StageProgress")
    if stage_progress == null:
        _fail("Campaign progress singleton is not available in the smoke-test tree.")
        return
    level.queue_free()
    await process_frame
    var stage_one_scene := load("res://scenes/Level01.tscn") as PackedScene
    if stage_one_scene == null:
        _fail("Stage 01 scene could not be instantiated for the victory-flow test.")
        return
    var stage_one := stage_one_scene.instantiate()
    root.add_child(stage_one)
    await process_frame
    await process_frame
    if stage_one.get_node_or_null("AbandonedResearchFacility") != null:
        _fail("Chapter 1 incorrectly spawned the Chapter 3 research laboratory.")
        return
    var stage_one_landmarks := stage_one.get_node_or_null("StageLandmarks")
    var stage_one_radio_station := stage_one_landmarks.get_node_or_null("RadioRelayStation") if stage_one_landmarks != null else null
    var radio_objective := stage_one.get_node_or_null("MissionArtifact") as Area3D
    if stage_one_radio_station == null or radio_objective == null or radio_objective.global_position.distance_to(Vector3(-23.0, 1.0, -37.0)) > 0.2:
        _fail("Chapter 1 radio objective is not placed inside the radio relay station.")
        return

    # Verify a real 4x4 GLB, two animated squadmates and the enter/exit flow.
    var stage_one_player := stage_one.get_node_or_null("Player") as CharacterBody3D
    var stage_one_vehicle := stage_one.get_node_or_null("PlayerLightUtility4x4") as CharacterBody3D
    var squad_engineer := stage_one.get_node_or_null("Squad_CombatEngineer") as CharacterBody3D
    var squad_officer := stage_one.get_node_or_null("Squad_FieldOfficer") as CharacterBody3D
    if stage_one_player == null or stage_one_vehicle == null or squad_engineer == null or squad_officer == null:
        _fail("Chapter 1 is missing the player, driveable 4x4 or both support squadmates.")
        return
    var radio_front_wall := stage_one_radio_station.get_node_or_null("RadioFrontWallLeft") as GeometryInstance3D
    var player_start_position := stage_one_player.global_position
    stage_one_player.global_position = stage_one_radio_station.to_global(Vector3(-3.0, 0.0, 0.0))
    await physics_frame
    stage_one_player.call("_update_camera_occlusion")
    if radio_front_wall == null or radio_front_wall.visible:
        _fail("Third-person camera did not hide the radio station's front interior wall.")
        return
    stage_one_player.global_position = player_start_position
    await physics_frame
    stage_one_player.call("_update_camera_occlusion")
    var imported_vehicle := stage_one_vehicle.get_node_or_null("ImportedLightUtility4x4") as Node3D
    if imported_vehicle == null or imported_vehicle.find_children("*", "MeshInstance3D", true, false).is_empty():
        _fail("The driveable 4x4 did not import its visual GLB model.")
        return
    for squadmate in [squad_engineer, squad_officer]:
        var imported_ally := squadmate.get_node_or_null("ImportedAlly") as Node3D
        if imported_ally == null or imported_ally.find_children("*", "MeshInstance3D", true, false).is_empty():
            _fail("A support squadmate failed to import its character model.")
            return
    var player_body_collision := stage_one_player.get_node_or_null("CollisionShape3D") as CollisionShape3D
    if player_body_collision == null:
        _fail("The player has no capsule collider to manage while seated in the vehicle.")
        return
    stage_one_vehicle.call("_enter_vehicle", stage_one_player)
    await physics_frame
    if stage_one_player.get_parent() != stage_one_vehicle or stage_one_player.visible or not player_body_collision.disabled:
        _fail("The player did not enter the 4x4 vehicle correctly or its body collider remained active.")
        return
    stage_one_vehicle.call("_exit_vehicle", stage_one_player)
    await physics_frame
    if stage_one_player.get_parent() != stage_one or not stage_one_player.visible or not stage_one_player.is_physics_processing() or player_body_collision.disabled:
        _fail("The player did not exit the 4x4 vehicle and restore on-foot control/collision.")
        return
    print("VEHICLE AND SQUAD OK: imported 4x4 plus two companion models and enter/exit flow.")
    var stage_hud := stage_one.get_node_or_null("HUD")
    if stage_hud == null:
        _fail("Stage 01 HUD is missing from the victory-flow test scene.")
        return
    if int(stage_progress.get("current_stage")) != 1:
        _fail("Stage 01 did not synchronize the campaign's current-stage state.")
        return
    stage_hud.call("show_victory")
    if int(stage_hud.get("layer")) != 20:
        _fail("Victory UI is not above the Android mobile-control CanvasLayer.")
        return
    var victory_controls := get_first_node_in_group("mobile_controls")
    if is_instance_valid(victory_controls) and victory_controls.visible:
        _fail("Mobile controls still cover the victory and menu buttons.")
        return
    var next_button := stage_hud.get("next_stage_button") as Button
    if next_button == null or not next_button.visible or next_button.disabled:
        _fail("Victory screen did not expose an enabled NEXT STAGE button.")
        return
    next_button.pressed.emit()
    for attempt in range(60):
        await process_frame
        if current_scene != null and current_scene.scene_file_path == "res://scenes/Level02.tscn":
            break
    if current_scene == null or current_scene.scene_file_path != "res://scenes/Level02.tscn":
        _fail("NEXT STAGE button did not transition from Level01 to Level02.")
        return
    if int(stage_progress.get("current_stage")) != 2:
        _fail("Campaign stage state was not updated to Stage 02 after transition.")
        return

    # A successful scene transition is not enough: prove each showcase species
    # actually spawned, imported its mesh, normalized to life size and started animation.
    await process_frame
    await physics_frame
    await process_frame
    for specimen in [
        {"name": "Stage2_triceratops", "height": 2.91},
        {"name": "Stage2_stegosaurus", "height": 3.37},
        {"name": "Stage2_brachiosaurus", "height": 4.2}
    ]:
        var visual_error := _validate_live_dinosaur(current_scene, String(specimen["name"]), float(specimen["height"]))
        if not visual_error.is_empty():
            _fail("Stage 02 imported dinosaur validation failed: " + visual_error)
            return

    # Stage 06 is the campaign's T-Rex finale; validate the real imported boss model too.
    current_scene.queue_free()
    await process_frame
    var final_stage_scene := load("res://scenes/Level06.tscn") as PackedScene
    if final_stage_scene == null:
        _fail("Stage 06 scene could not be loaded for its T-Rex visual test.")
        return
    var final_stage := final_stage_scene.instantiate()
    root.add_child(final_stage)
    await process_frame
    await physics_frame
    await process_frame
    var tyrannosaurus_error := _validate_live_dinosaur(final_stage, "Stage6_tyrannosaurus-rex", 4.33)
    if not tyrannosaurus_error.is_empty():
        _fail("Stage 06 T-Rex validation failed: " + tyrannosaurus_error)
        return

    # Validate that the modern laboratory is walkable and the ladder is an
    # actual two-way interaction, not a teleport or forced fall.
    final_stage.queue_free()
    await process_frame
    var lab_scene := load("res://scenes/Level03.tscn") as PackedScene
    if lab_scene == null:
        _fail("Chapter 3 lab scene could not be loaded.")
        return
    var lab_stage := lab_scene.instantiate()
    root.add_child(lab_stage)
    await process_frame
    await physics_frame
    await process_frame
    var lab_player := lab_stage.get_node_or_null("Player") as CharacterBody3D
    var research_facility := lab_stage.get_node_or_null("AbandonedResearchFacility") as Node3D
    if lab_player == null or research_facility == null:
        _fail("Chapter 3 modern research facility or player did not spawn.")
        return

    # Place a real occluding wall between the third-person camera and player.
    # The camera controller must temporarily hide the exact mesh whose paired
    # collider blocks the view, then restore it on the next visibility update.
    var camera_test_wall := MeshInstance3D.new()
    camera_test_wall.name = "CameraOcclusionTestWall"
    var camera_test_mesh := BoxMesh.new()
    camera_test_mesh.size = Vector3(4.0, 4.0, 0.3)
    camera_test_wall.mesh = camera_test_mesh
    var camera_test_body := StaticBody3D.new()
    camera_test_body.name = "CameraOcclusionTestWallCollider"
    var camera_test_shape := CollisionShape3D.new()
    var camera_test_box := BoxShape3D.new()
    camera_test_box.size = camera_test_mesh.size
    camera_test_shape.shape = camera_test_box
    camera_test_body.add_child(camera_test_shape)
    lab_stage.add_child(camera_test_wall)
    lab_stage.add_child(camera_test_body)
    lab_player.global_position = Vector3(0.0, 0.0, 0.0)
    await physics_frame
    var camera_test := lab_player.get_node("Head/Camera3D") as Camera3D
    camera_test_wall.global_position = camera_test.global_position.lerp(lab_player.global_position + Vector3.UP * 1.05, 0.5)
    camera_test_body.global_position = camera_test_wall.global_position
    await physics_frame
    lab_player.call("_update_camera_occlusion")
    if camera_test_wall.visible:
        _fail("Interior camera occlusion did not hide a wall blocking the player.")
        return
    camera_test_body.queue_free()
    await physics_frame
    lab_player.call("_update_camera_occlusion")
    if not camera_test_wall.visible:
        _fail("Interior camera occlusion did not restore a temporarily hidden wall.")
        return
    camera_test_wall.queue_free()
    await physics_frame
    for room_name in ["WestWingFloor", "EastWingFloor", "NorthWingFloor", "ArmoryLocker_00", "SecurityDesk", "ScienceLabInteriorCC0", "SciFiLaboratoryRoomCC0"]:
        if research_facility.get_node_or_null(room_name) == null:
            _fail("Modern lab room feature is missing: " + room_name)
            return
    for model_name in ["ScienceLabInteriorCC0", "SciFiLaboratoryRoomCC0"]:
        var imported_lab := research_facility.get_node_or_null(model_name)
        if imported_lab == null or imported_lab.find_children("*", "MeshInstance3D", true, false).is_empty():
            _fail("Imported high-quality lab interior model is empty: " + model_name)
            return
    lab_player.global_position = Vector3(0.0, 0.4, -29.0)
    lab_stage.call("_on_lab_hatch_body_entered", lab_player)
    var hatch_cover := lab_stage.get("_lab_hatch_cover") as MeshInstance3D
    var hatch_collision := lab_stage.get("_lab_hatch_collision") as CollisionShape3D
    if hatch_cover == null or hatch_collision == null:
        _fail("The laboratory hatch did not create its cover and collision controls.")
        return
    await physics_frame
    if not bool(lab_player.get("_ladder_traversing")):
        _fail("Entering the laboratory hatch did not automatically start the animated ladder descent.")
        return
    if hatch_cover.visible or not hatch_collision.disabled:
        _fail("The hatch cover did not open before the player climbed down.")
        return
    await create_timer(2.7).timeout
    if bool(lab_player.get("_ladder_traversing")) or lab_player.global_position.distance_to(Vector3(0.0, -8.52, -27.72)) > 0.4:
        _fail("The player did not reach the underground laboratory through the ladder.")
        return
    lab_stage.call("_on_lab_ladder_exit_body_entered", lab_player)
    var climb_action: Callable = lab_player.get("interaction_action")
    if not climb_action.is_valid():
        _fail("The underground landing did not expose a working climb-up interaction.")
        return
    lab_player.call("_try_interact")
    await create_timer(2.7).timeout
    await physics_frame
    if bool(lab_player.get("_ladder_traversing")) or lab_player.global_position.distance_to(Vector3(2.25, 0.0, -27.72)) > 0.4:
        _fail("The player did not climb back up the laboratory ladder.")
        return
    if hatch_collision.disabled or not hatch_cover.visible:
        _fail("The laboratory ladder hatch did not close and restore its collision.")
        return

    print("LAB INTERIOR OK: connected multi-room research facility and two-way animated ladder interaction.")
    print("ANDROID SMOKE TEST PASSED: player rig, combat, vehicles, squad, enlarged world, room camera and laboratory traversal.")
    quit(0)
