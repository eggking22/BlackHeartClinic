extends SceneTree
var scene
var npc
var failures := 0
var lines: Array[String] = []
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	lines.append(("PASS " if ok else "FAIL ") + label)
	print(lines[-1])
	if not ok: failures += 1
func shot(label: String, eye: Vector3, target: Vector3) -> void:
	if DisplayServer.get_name() == "headless": return
	scene.camera.global_position = eye
	scene.camera.look_at(target)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("E:/BlackHeartClinic/Clinic_Project/Characters/Quaternius/" + label + ".png")
func run() -> void:
	scene = load("res://tests/clinic_neighborhood.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.camera.top_level = true
	npc = scene.pedestrian
	npc.set_process(false)
	await physics_frame
	check(npc.animator.has_animation("Man_Walk"), "official walk animation imported")
	check(npc.animator.has_animation("Man_Sitting"), "official sitting animation imported")
	check(npc.animator.has_animation("Man_Standing"), "official stand animation imported")
	npc.animator.seek(0.0, true)
	var leg: int = npc.skeleton.find_bone("LowerLeg.L")
	var initial: Transform3D = npc.skeleton.get_bone_global_pose(leg)
	npc.animator.seek(.35, true)
	check(not initial.is_equal_approx(npc.skeleton.get_bone_global_pose(leg)), "walk clip deforms leg skeleton")
	npc.distance = 48.0
	npc.update_route()
	npc.animator.seek(.4, true)
	await shot("Walking", Vector3(-8, 1.65, -4), npc.position + Vector3.UP)
	var last: Vector3 = npc.position
	npc._process(1.0)
	check(absf(npc.position.distance_to(last) - 1.25) < .01, "walk speed 1.25 m/s")
	npc.distance = 105.0
	npc.update_route()
	check(absf(absf(npc.rotation.y) - PI) < .01, "east bend turns north")
	await shot("Corner", Vector3(36, 2.2, -6), npc.position + Vector3.UP)
	npc._process(40.0)
	check(not npc.visible and npc.mode == "away", "actor hides only at route end")
	var ignored: Array[RID] = []
	for barrier in get_nodes_in_group("activity_boundary"): ignored.append(barrier.get_rid())
	for x in [-29.0, 0.0, 29.0]:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 1.65, -.75), npc.position + Vector3.UP, 1)
		ray.exclude = ignored
		check(not scene.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "exit hidden by buildings from x=%s" % x)
	npc._process(8.1)
	check(npc.visible and npc.mode == "walk", "route respawns after delay")
	for i in 2:
		npc.cycle_seat()
		await process_frame
		var hip: Vector3 = npc.skeleton.to_global(npc.skeleton.get_bone_global_pose(npc.skeleton.find_bone("Hips")).origin)
		check(hip.distance_to(npc.seat.global_position + Vector3.UP * .07) < .01, "chair %d pelvis alignment" % i)
		for bone in ["Foot.L", "Foot.R"]:
			var foot: Vector3 = npc.skeleton.to_global(npc.skeleton.get_bone_global_pose(npc.skeleton.find_bone(bone)).origin)
			check(absf(foot.y - .0203) < .01, "chair %d %s foot IK grounded" % [i, bone])
		await shot("DoctorChair" if i == 0 else "PatientChair", Vector3(1.3, 1.5, 3.2) if i == 0 else Vector3(1.2, 1.5, .2), npc.position + Vector3.UP * .85)
		print("SEATED root ", npc.position, " hip ", hip)
	npc.cycle_seat()
	check(npc.mode == "walk", "seat demo returns to street")
	var file := FileAccess.open("E:/BlackHeartClinic/Clinic_Project/Characters/Quaternius/qa.txt", FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\nfailures=%d\n" % failures)
	quit(failures)

