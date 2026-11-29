extends SceneTree
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures += 1
func run() -> void:
	var scene = load("res://world/clinic_expansion.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	check(scene.tiles.size()==24,"initial 24 tiles")
	check(not scene.expand(Vector2i(0,-1)),"street protected")
	check(not scene.expand(Vector2i(8,11)),"isolated tile rejected")
	check(scene.expand(Vector2i(3,2)),"east expansion")
	check(scene.expand(Vector2i(-4,2)),"west expansion")
	check(scene.expand(Vector2i(0,4)),"south expansion")
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var blocked := 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(.65,2,.65)
	for x in range(-9,9):
		for z in range(12):
			if x >= -3 and x < 3 and z < 4: continue
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = shape
			query.collision_mask = 1
			query.transform.origin = Vector3(x+.5,1.2,z+.5)
			var hits := space.intersect_shape(query)
			if not hits.is_empty():
				blocked += 1
				print("BLOCKED_PLOT ",x,",",z," ",hits[0].collider.get_parent().name)
	check(blocked==0,"reserved land clear of buildings")
	for p in [Vector3(3.5,0,2.5),Vector3(-3.5,0,2.5),Vector3(.5,0,4.5)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.5,p-Vector3.UP*.3,1))
		check(not hit.is_empty() and absf(hit.position.y)<.02,"expanded floor support "+str(p))
	for pair in [[Vector3(2.5,1,2.5),Vector3(3.5,1,2.5)],[Vector3(-2.5,1,2.5),Vector3(-3.5,1,2.5)],[Vector3(.5,1,3.5),Vector3(.5,1,4.5)]]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pair[0],pair[1],1))
		check(hit.is_empty(),"old internal wall removed "+str(pair[1]))
	scene.player.position = Vector3(.5,0,4.5)
	check(not scene.undo(),"occupied undo rejected")
	scene.player.position = Vector3(1.5,0,2.75)
	check(scene.undo(),"south undo")
	check(scene.undo(),"west undo")
	check(scene.undo(),"east undo")
	check(not scene.undo() and scene.tiles.size()==24,"initial room protected")
	scene.toggle_build()
	check(scene.building and scene.panel.visible,"build UI opens")
	scene.expand(Vector2i(3,2))
	scene.expand(Vector2i(4,2))
	scene.expand(Vector2i(0,4))
	if "--preview" in OS.get_cmdline_user_args():
		for i in 15: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("E:/BlackHeartClinic/Clinic_Project/Neighborhood/Previews/Expansion.png")
	scene.toggle_build()
	check(not scene.building and not scene.camera.top_level,"first person restored")
	print("EXPANSION_QA_COMPLETE failures=",failures)
	quit(failures)
