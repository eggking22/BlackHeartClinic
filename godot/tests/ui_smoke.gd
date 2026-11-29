extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var initial: Variant = await scene.request("game", "startgame", {"playerName": "UI迁移验证临时档", "replaceGameId": null})
	if not initial is Dictionary:
		push_error("UI test could not create disposable save")
		quit(1)
		return
	scene.game_id = initial.id
	await scene.reload_game()
	scene.show_clinic()
	await process_frame
	await scene.show_pharmacy()
	await process_frame
	scene.show_staff()
	await process_frame
	await scene.show_records()
	await process_frame
	await scene.show_saves()
	await process_frame
	scene.show_menu()
	await scene.request("game", "deletegame", {"gameId": initial.id})
	print("UI_SMOKE_OK: clinic, pharmacy, staff, ledger, achievements, saves and menu")
	quit()
