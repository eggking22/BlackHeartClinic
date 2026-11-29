extends SceneTree
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func run() -> void:
	var menu = load("res://world/MainMenu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	check(menu.has_node("Buttons/EnterCommunity") and menu.has_node("Buttons/Legacy"), "main menu exposes community and legacy entries")
	root.remove_child(menu)
	menu.queue_free()
	var scene = load("res://world/ClinicWorld.tscn").instantiate()
	root.add_child(scene)
	for i in 20: await physics_frame
	check(scene.game_hud != null and scene.status != null and scene.prompt != null, "formal HUD connected to player scene")
	check(not scene.game_hud.collapsed, "HUD starts expanded")
	var r := InputEventKey.new()
	r.physical_keycode = KEY_R
	r.pressed = true
	scene._unhandled_input(r)
	check(scene.game_hud.collapsed, "R drawer state can collapse")
	scene._unhandled_input(r)
	check(not scene.game_hud.collapsed, "R drawer state can expand")
	var p := InputEventKey.new()
	p.physical_keycode = KEY_P
	p.pressed = true
	scene._unhandled_input(p)
	check(scene.game_paused and scene.game_hud.pause_panel.visible, "settings pauses gameplay")
	scene._unhandled_input(p)
	check(not scene.game_paused and not scene.game_hud.pause_panel.visible, "resume restores gameplay")
	if "--preview" in OS.get_cmdline_user_args():
		scene.player.position = Vector3(1.5,.04,-.75)
		scene.player.rotation.y = 0
		for i in 10: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("E:/BlackHeartClinic/Clinic_Project/Neighborhood/Previews/ClinicWorld_HUD.png")
	print("CLINICWORLD_FLOW_COMPLETE failures=", failures)
	quit(failures)
