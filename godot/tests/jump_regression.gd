extends SceneTree
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func run() -> void:
	for path in ["res://tests/clinic_neighborhood.tscn", "res://world/clinic_expansion.tscn"]:
		var scene = load(path).instantiate()
		root.add_child(scene)
		for i in 20: await physics_frame
		check(scene.player.is_on_floor(), path + " starts and lands")
		var event := InputEventKey.new()
		event.physical_keycode = KEY_SPACE
		event.pressed = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		scene._unhandled_input(event)
		check(scene.player.velocity.y > 5, "space starts jump")
		for i in 12: await physics_frame
		check(scene.player.position.y > .3, "player rises above floor")
		var velocity: float = scene.player.velocity.y
		scene._unhandled_input(event)
		check(is_equal_approx(scene.player.velocity.y, velocity), "no midair double jump")
		for i in 90: await physics_frame
		check(scene.player.is_on_floor(), "player lands")
		if scene.has_method("toggle_build"):
			scene.toggle_build()
			velocity = scene.player.velocity.y
			scene._unhandled_input(event)
			check(is_equal_approx(scene.player.velocity.y, velocity), "build mode blocks jumping")
			scene.toggle_build()
		root.remove_child(scene)
		scene.queue_free()
		await process_frame
	print("JUMP_REGRESSION_COMPLETE failures=", failures)
	quit(failures)
