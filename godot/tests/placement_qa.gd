extends SceneTree
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ")+text)
	if not ok: failures += 1
func run() -> void:
	var scene = load("res://world/clinic_expansion.tscn").instantiate()
	scene.set_script(load("res://tests/furniture_test_world.gd"))
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	await physics_frame
	var f = scene.furniture_placement
	for i in 4:
		check(f.valid(i,f.items[i].origin,f.items[i].turn),"initial placement "+str(i)+" "+f.reason)
	check(not f.valid(0,Vector2(3,0),0),"outside room rejected")
	check(not f.valid(2,Vector2(-1,2.5),0),"furniture overlap rejected")
	check(not f.valid(2,Vector2(1,0),0),"entrance protected")
	scene.expand(Vector2i(0,4))
	scene.expand(Vector2i(1,4))
	await physics_frame
	await physics_frame
	check(f.valid(2,Vector2(.5,4),0),"new land accepts furniture "+f.reason)
	f.apply_item(2,Vector2(.5,4),0)
	check(f.blocks_removal(Vector2i(0,4)),"occupied tile removal guarded")
	check(f.size_at(f.items[0],1)==Vector2(1,2),"90 degree footprint rotation")
	f.start()
	f.select_item(0)
	check(f.active and is_instance_valid(f.ghost),"UI and preview open")
	if "--preview" in OS.get_cmdline_user_args():
		for i in 15: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("E:/BlackHeartClinic/Clinic_Project/Neighborhood/Previews/FurniturePlacement.png")
	f.finish()
	scene.toggle_build()
	check(not scene.building,"return to first person")
	print("PLACEMENT_QA_COMPLETE failures=",failures)
	quit(failures)
