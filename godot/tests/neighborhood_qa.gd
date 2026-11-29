extends Node
## Drives the actual CharacterBody3D against the same physics used in the playable scene.
var scene
var results: Array[String] = []
var failures := 0

func check(ok: bool, message: String) -> void:
	results.append(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1
	print(results[-1])

func frames(count: int) -> void:
	for i in count: await get_tree().physics_frame

func travel(start: Vector3, velocity: Vector3, ticks: int) -> Vector3:
	scene.player.position = start
	scene.player.velocity = Vector3.ZERO
	await frames(2)
	for i in ticks:
		scene.player.velocity = velocity
		scene.player.move_and_slide()
		await get_tree().physics_frame
	return scene.player.position

func walk_to(target: Vector3) -> bool:
	for i in 400:
		var d: Vector3 = target - scene.player.position
		d.y = 0
		if d.length() < .045: return true
		scene.player.velocity = d.normalized() * 2.4 + Vector3(0, -.5, 0)
		scene.player.move_and_slide()
		await get_tree().physics_frame
	return false

func open_door() -> void:
	scene.player.position = Vector3(1.5, .02, 2.8)
	scene.door_target = 100.0
	await frames(70)

func run(game: Node3D) -> void:
	scene = game
	await frames(4)
	check(scene.named("Clinic_Door") != null, "Imported clinic doorway has its original name")
	check(scene.named("Clinic_DoctorChair") != null, "Imported furniture remains independent")
	check(scene.door_leaves.size() == 2, "Two independent moving door-leaf colliders")
	check(is_equal_approx(scene.camera.position.y, 1.65) and is_equal_approx(scene.capsule.height, 1.8) and is_equal_approx(scene.capsule.radius, .25), "Player diameter 0.50 m, height 1.80 m, eye 1.65 m")
	check(scene.body_count < 600, "Simple box collision count remains bounded: %d" % scene.body_count)
	var background_count := 0
	var background_missing := 0
	for item in scene.neighborhood_data.instances:
		if item.asset not in ["OchreRowHouse", "ShutterWorkshop", "SageResidence", "BrickCourtyard", "DistantRoofHouse", "GroundSurround"]: continue
		background_count += 1
		var body: Node = scene.named(item.node).find_child("BackgroundCollision*", false, false)
		if body == null: background_missing += 1
	check(background_count >= 44 and background_missing == 0, "All background buildings and ground have actual physics bodies: %d checked, %d missing" % [background_count, background_missing])

	var p: Vector3 = await travel(Vector3(1.5, .40, 3.0), Vector3(0, -2, 0), 30)
	check(absf(p.y) < .02, "Player settles on clinic floor without falling through")
	p = await travel(Vector3(1.5, .02, 1.3), Vector3(0, -.5, -2.4), 65)
	check(p.z > .28 and p.z < .36, "Closed door blocks passage (z=%.3f)" % p.z)
	# Check actual door sweep against world collision, including both frame jambs.
	var exclusions: Array[RID] = []
	for leaf in scene.door_leaves: exclusions.append(leaf.body.get_rid())
	var frame_clear := true
	for angle in range(0, 101, 5):
		if not scene.door_pose_clear(float(angle), 1, exclusions): frame_clear = false
	check(frame_clear, "0..100 degree leaf sweep clears frame and other world collision after inward hinge mounting")

	await open_door()
	check(is_equal_approx(scene.door_angle, 100), "Door opens over physics frames to 100 degrees")
	p = await travel(Vector3(1.5, .02, .9), Vector3(0, -.5, -2.4), 45)
	check(p.z < -.80 and p.z > -1.1 and absf(p.y) < .02, "Player crosses flush threshold onto near sidewalk")
	p = await travel(Vector3(1.5, .02, -1.0), Vector3(0, -.5, 2.4), 65)
	check(p.z > 1.5 and absf(p.y) < .02, "Player returns through doorway into clinic")

	scene.capsule.height = 2.4; scene.player_shape.position.y = 1.2
	p = await travel(Vector3(1.5, .02, .9), Vector3(0, -.5, -2.4), 45)
	check(p.z < -.80, "2.40 m tall test capsule fits 2.50 m entrance")
	scene.capsule.height = 1.8; scene.player_shape.position.y = .9

	p = await travel(Vector3(-1.6, .02, 3.4), Vector3(-2.4, -.5, 0), 60)
	check(p.x > -2.77 and p.x < -2.70, "West wall blocks player")
	p = await travel(Vector3(1.9, .02, 3.4), Vector3(2.4, -.5, 0), 60)
	check(p.x < 2.77 and p.x > 2.70, "East wall blocks player")
	p = await travel(Vector3(1.5, .02, 3), Vector3(0, -.5, 2.4), 60)
	check(p.z < 3.77 and p.z > 3.70, "Rear wall blocks player")
	p = await travel(Vector3(-1.5, .02, .7), Vector3(0, -.5, -2.4), 60)
	check(p.z > .23, "Window wall cannot be walked through")
	p = await travel(Vector3(1.5, .02, 3.2), Vector3(0, 4, 0), 70)
	check(absf(p.y - 2.2) < .03, "Independent ceiling physically stops capsule at 4 m")

	p = await travel(Vector3(1.1, .02, 1.72), Vector3(-2.4, -.5, 0), 60)
	check(p.x > .42 and p.x < .49, "Desk blocks player")
	p = await travel(Vector3(-1.9, .02, 1.7), Vector3(-2.4, -.5, 0), 60)
	check(p.x > -2.34 and p.x < -2.27, "Medicine cabinet leaves a usable interaction front")
	# Approach from the west: the open left door occupies the eastern approach.
	p = await travel(Vector3(-1.6, .02, .73), Vector3(2.4, -.5, 0), 60)
	check(p.x > -1.13 and p.x < -1.05, "Patient chair blocks player (x=%.3f)" % p.x)
	p = await travel(Vector3(.5, .02, 2.56), Vector3(-2.4, -.5, 0), 60)
	check(absf(p.x) < .035, "Doctor chair blocks player")
	scene.player.position = Vector3(-1.45, .02, 2.56)
	await frames(2)
	var route_ok := true
	for waypoint in [Vector3(-1.45, 0, 3.35), Vector3(1.5, 0, 3.35), Vector3(1.5, 0, -.85)]:
		route_ok = (await walk_to(waypoint)) and route_ok
	check(route_ok, "Actual player walks from chair exit, behind chair, through east aisle and doorway")

	p = await travel(Vector3(0, .02, -.75), Vector3(3.6, -.5, 0), 600)
	check(p.x > 29.65 and p.x < 29.76 and absf(p.y) < .02, "Full east sidewalk traversal reaches physical endpoint barrier")
	p = await travel(Vector3(0, .02, -.75), Vector3(-3.6, -.5, 0), 600)
	check(p.x < -29.65 and p.x > -29.76 and absf(p.y) < .02, "Full west sidewalk traversal reaches physical endpoint barrier")
	for x in [-26.0, -18.0, 1.5, 10.5, 26.0]:
		scene.player.position = Vector3(x, .02, -.75)
		await frames(2)
		var crossed: bool = await walk_to(Vector3(x, 0, -9.1))
		check(crossed and absf(scene.player.position.y) < .025, "Cross road and climb opposite curb at x=%.1f" % x)
		var returned: bool = await walk_to(Vector3(x, 0, -.75))
		check(returned and absf(scene.player.position.y) < .025, "Return across road and climb clinic-side curb at x=%.1f" % x)
	for z in [-5.15, -9.1]:
		for side in [-1.0, 1.0]:
			p = await travel(Vector3(0, .02, z), Vector3(side * 3.6, -.5, 0), 600)
			var expected_height: float = -.15 if z > -8.15 else 0.0
			check(absf(p.x) > 29.65 and absf(p.x) < 29.76 and absf(p.y - expected_height) < .025,
				"Road/far sidewalk continuous to endpoint: z=%.2f side=%.0f" % [z, side])
	for side in [-1.0, 1.0]:
		p = await travel(Vector3(side * 29.1, .02, -9.1), Vector3(side * 2.5, -.5, -2.5), 100)
		check(absf(p.x) < 29.77 and p.z > -9.95 and absf(p.y) < .025, "Diagonal approach cannot escape between far building and endpoint")
	# Probe shops, residential fronts and the exact joints between neighbouring buildings.
	for x in [-27.0, -21.0, -15.0, -9.0, -5.0, -3.0, 1.0, 3.0, 7.0, 9.0, 15.0, 21.0, 27.0]:
		p = await travel(Vector3(x, .02, -9.1), Vector3(0, -.5, -2.4), 65)
		check(p.z > -9.93 and p.z < -9.85 and absf(p.y) < .025, "Building frontage/joint stops player without falling at x=%.1f" % x)
	var floor_samples := 0
	var floor_misses := 0
	for ix in range(-59, 60):
		for z in [-.4, -1.1, -2.2, -3.0, -5.15, -7.8, -8.4, -9.1, -9.7, -10.0]:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(ix * .5, .30, z), Vector3(ix * .5, -.5, z), 1)
			var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(ray)
			floor_samples += 1
			if hit.is_empty() or float(hit.position.y) < -.17: floor_misses += 1
	check(floor_misses == 0, "Ground support under road, curbs and both building fronts: %d samples, %d gaps" % [floor_samples, floor_misses])
	for item in [[12.0, "Bench"], [13.3, "Trash bin"], [16.0, "Tree"], [9.0, "Street lamp"]]:
		p = await travel(Vector3(item[0], .02, -.65), Vector3(0, -.5, -2.4), 45)
		check(p.z > -1.58 and p.z < -1.0, str(item[1]) + " has physical collision")

	await open_door()
	scene.player.position = Vector3(1.0, .02, .65)
	await frames(3)
	var old_position: Vector3 = scene.player.position
	scene.door_target = 0.0
	await frames(95)
	check(scene.door_angle > 15 and scene.door_blocked, "Closing pauses instead of clipping through player in leaf sweep")
	check(scene.player.position.distance_to(old_position) < .01, "Door does not push/teleport the waiting player")
	scene.player.position = Vector3(1.5, .02, 2.8)
	await frames(95)
	check(scene.door_angle < .01, "Closing resumes once player steps clear")
	scene.player.position = Vector3(1.0, .02, .65)
	await frames(3)
	scene.door_target = 100.0
	await frames(95)
	check(scene.door_angle < 90 and scene.door_blocked, "Opening also pauses for player in leaf sweep")
	scene.player.position = Vector3(1.5, .02, 2.8)
	await frames(95)
	check(scene.door_angle > 99.9, "Opening resumes when sweep clears")

	scene.player.position = Vector3(15, .02, -.75)
	scene.camera.look_at(Vector3(1.5, 1.25, 0))
	await frames(2)
	check(not scene.request_door_interaction(), "Door cannot be operated from across street segment")
	scene.player.position = Vector3(1.5, .02, 1.55)
	scene.camera.look_at(Vector3(1.5, 1.25, 0))
	await frames(2)
	check(scene.request_door_interaction(), "Near doorway gaze activates the same interaction used by E")
	await frames(95)
	check(scene.door_angle < .01, "Interactive close request reaches closed pose")
	check(scene.reset_count == 0, "No fall-recovery teleport was used to pass movement tests")
	finish("godot_neighborhood_qa.txt", "NEIGHBORHOOD_QA_COMPLETE")

func run_input_only(game: Node3D) -> void:
	scene = game
	await frames(4)
	check(DisplayServer.get_name() != "headless", "Input smoke test uses actual window/rendering backend")
	# Feed actual physical-key state into the playable movement loop, not travel().
	scene.reset_player()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	scene.auto_qa = false
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W; key.keycode = KEY_W; key.pressed = true
	Input.parse_input_event(key)
	await frames(45)
	key = InputEventKey.new(); key.physical_keycode = KEY_W; key.keycode = KEY_W; key.pressed = false
	Input.parse_input_event(key)
	await frames(2)
	check(scene.player.position.z < 1.1 and scene.player.position.z > .8, "W input drives playable first-person movement loop (z=%.3f, mode=%d)" % [scene.player.position.z, Input.mouse_mode])
	# Use the normal gravity/movement loop for a complete crossing and return.
	scene.player.position = Vector3(1.5, .02, -.75)
	scene.player.velocity = Vector3.ZERO
	scene.player.rotation = Vector3.ZERO
	scene.camera.rotation = Vector3.ZERO
	await frames(3)
	key = InputEventKey.new(); key.physical_keycode = KEY_W; key.keycode = KEY_W; key.pressed = true
	Input.parse_input_event(key)
	await frames(250)
	key = InputEventKey.new(); key.physical_keycode = KEY_W; key.keycode = KEY_W; key.pressed = false
	Input.parse_input_event(key)
	await frames(3)
	check(scene.player.position.z < -8.8 and absf(scene.player.position.y) < .025, "W input and gravity cross road, climb curb and reach opposite buildings")
	key = InputEventKey.new(); key.physical_keycode = KEY_S; key.keycode = KEY_S; key.pressed = true
	Input.parse_input_event(key)
	await frames(250)
	key = InputEventKey.new(); key.physical_keycode = KEY_S; key.keycode = KEY_S; key.pressed = false
	Input.parse_input_event(key)
	await frames(3)
	check(scene.player.position.z > -1.3 and scene.player.position.z < .1 and absf(scene.player.position.y) < .025,
		"S input and gravity return to clinic-side sidewalk without jump or reset")
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(40, -20)
	mouse.screen_relative = Vector2(40, -20)
	var old_yaw: float = scene.player.rotation.y
	var old_pitch: float = scene.camera.rotation.x
	Input.parse_input_event(mouse)
	await frames(2)
	var yaw_change: float = scene.player.rotation.y - old_yaw
	var pitch_change: float = scene.camera.rotation.x - old_pitch
	check(absf(yaw_change + .08) < .01 and absf(pitch_change - .04) < .01, "Mouse input controls yaw and pitch (change=%.3f, %.3f)" % [yaw_change, pitch_change])
	key = InputEventKey.new(); key.physical_keycode = KEY_ESCAPE; key.keycode = KEY_ESCAPE; key.pressed = true
	Input.parse_input_event(key)
	await frames(2)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Esc input releases mouse capture")
	scene.auto_qa = true
	finish("godot_neighborhood_input_qa.txt", "NEIGHBORHOOD_INPUT_QA_COMPLETE")

func finish(filename: String, marker: String) -> void:
	var file := FileAccess.open(scene.OUTPUT + "Validation/" + filename, FileAccess.WRITE)
	file.store_string("Godot " + Engine.get_version_info().string + "\n" + "\n".join(results) + "\n")
	print(marker, " checks=", results.size(), " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)
