extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures+=1
func run() -> void:
	var scene=load("res://world/clinic_expansion.tscn").instantiate()
	scene.set_script(load("res://tests/furniture_test_world.gd"));root.add_child(scene);scene.set_physics_process(false)
	await physics_frame;await physics_frame
	var menu=scene.build_menu
	scene.game_state={"finance":{"cash":1000},"reputation":{"score":60}}
	scene.world_ready=true
	scene.toggle_build()
	check(menu.tabs.get_tab_count()==3,"land, shop and warehouse tabs")
	check(menu.shop_grid.get_child_count()==12,"twelve shop cards")
	check(menu.stock_grid.get_child_count()==12,"twelve warehouse cards")
	check(menu.land_grid.get_child_count()==216,"land grid retained")
	var spec=menu.catalog[1]
	scene.furniture_placement.restore_items([{"id":"ReadingStand#preview-instance","x":1,"z":2,"turn":1,"stored":true}])
	menu.refresh()
	check(menu.stock_grid.get_child_count()==13,"purchased instance appears independently")
	check(scene.furniture_placement.bonuses().decoration==0,"purchased stock remains inactive")
	if "--preview" in OS.get_cmdline_user_args():
		for tab_index in 3:
			menu.tabs.current_tab=tab_index
			for i in 10: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("E:/BlackHeartClinic/runtime/task-furniture/build_%d.png" % tab_index)
	scene.world_ready=false
	print("FURNITURE_SHOP_UI_COMPLETE failures=",failures)
	quit(failures)
