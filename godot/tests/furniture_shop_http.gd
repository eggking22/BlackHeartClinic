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
	scene.api.base_url="http://127.0.0.1:18081"
	var game: Variant=await scene.api.call_api("game","startgame",{"playerName":"家具商店界面验收临时档"})
	if game == null: push_error(scene.api.last_error);quit(1);return
	scene.game_id=game.id;scene.apply_game_state(game)
	var state: Variant=await scene.api.call_api("world","loadclinicworld",{"gameId":game.id})
	if state == null:
		await scene.api.call_api("game","deletegame",{"gameId":game.id});quit(1);return
	scene.apply_world_state(state);scene.world_ready=true
	scene.toggle_build();scene.build_menu.tabs.current_tab=1
	await scene.build_menu.buy_furniture("ReadingStand")
	check(scene.game_state.finance.cash==820,"shop action updates visible cash")
	check(scene.furniture_placement.items.size()==17,"purchased second copy loaded into warehouse")
	var f=scene.furniture_placement
	check(f.bonuses().decoration==0,"purchased unplaced copy inactive")
	scene.player.global_position=Vector3(2.5,0,3.5)
	check(f.valid(16,Vector2(1,2),1),"purchased instance can rotate and place")
	f.apply_item(16,Vector2(1,2),1)
	await scene.save_world_state()
	var loaded: Variant=await scene.api.call_api("game","loadgame",{"gameId":game.id})
	check(loaded.state.furnitureBonus.decoration==2 and loaded.state.furnitureBonus.reputation==0.5,"HUD and backend agree after placement")
	f.set_stored(16,true);await scene.save_world_state()
	loaded=await scene.api.call_api("game","loadgame",{"gameId":game.id})
	check(loaded.state.furnitureBonus.decoration==0,"stored purchase has zero backend reward")
	await scene.build_menu.buy_land(Vector2i(0,4))
	check(scene.tiles.size()==25 and scene.game_state.finance.cash==720,"same page buys land and updates cash")
	scene.world_ready=false
	await scene.api.call_api("game","deletegame",{"gameId":game.id})
	check(scene.api.last_error.is_empty(),"temporary save deleted")
	print("FURNITURE_SHOP_HTTP_COMPLETE failures=",failures)
	quit(failures)
