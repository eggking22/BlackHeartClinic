extends SceneTree
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures += 1
func run() -> void:
	var scene = load("res://world/clinic_expansion.tscn").instantiate()
	scene.set_script(load("res://tests/furniture_test_world.gd"))
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	await physics_frame
	var f = scene.furniture_placement
	check(f.items.size()==16,"four essential and twelve test units")
	check(f.bonuses().decoration==0,"free issue starts in storage")
	var anchors := 0
	for i in range(4,16):
		var item: Dictionary = f.items[i]
		check(item.stored and not item.node.visible,"stored "+item.label)
		anchors += item.node.find_children("SeatAnchor*","Node3D",true,false).size()
		check(f.size_at(item,1)==Vector2(item.size.y,item.size.x),"rotated "+item.label)
	check(anchors==16,"sixteen reserved seat anchors")
	scene.player.global_position = Vector3(2.5,0,3.5)
	check(f.valid(4,Vector2(1,2),0),"stored plant can be placed")
	f.apply_item(4,Vector2(1,2),0)
	check(f.bonuses().decoration==2,"placement adds decoration")
	check(f.blocks_removal(Vector2i(1,2)),"occupied tile protected")
	var records = f.serialize_items()
	f.set_stored(4,true)
	check(f.bonuses().decoration==0,"storage removes decoration")
	f.restore_items(records)
	check(not f.items[4].stored and f.items[4].node.visible,"save restores placement")
	f.set_stored(4,true)
	records=f.serialize_items()
	f.restore_items(records)
	check(f.items[4].stored and f.bonuses().decoration==0,"save restores storage")
	f.start();f.select_item(5)
	check(is_instance_valid(f.ghost),"warehouse preview")
	if "--preview" in OS.get_cmdline_user_args():
		f.set_process(false)
		for i in 10: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("E:/BlackHeartClinic/runtime/task-furniture/warehouse.png")
	f.store_selected();f.finish()
	print("TEST_FURNITURE_COMPLETE failures=",failures)
	quit(failures)
