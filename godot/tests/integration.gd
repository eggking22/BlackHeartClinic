extends SceneTree
## Uses only a disposable save on the migrated database; never edits old saves.
var api
var save_id := ""
var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)
	else: print("PASS: " + message)

func call_api(service: String, method: String, body: Dictionary = {}) -> Variant:
	var value: Variant = await api.call_api(service, method, body)
	check(api.last_error.is_empty(), method + " " + api.last_error)
	return value

func run() -> void:
	api = load("res://scripts/api.gd").new()
	root.add_child(api)
	var result: Variant = await call_api("game", "startgame", {"playerName": "Godot迁移验证临时档", "replaceGameId": null})
	if not result is Dictionary:
		quit(1)
		return
	save_id = result.id
	check(result.finance.cash == 1000, "initial cash 1000")
	var pharmacy: Variant = await call_api("pharmacy", "getpharmacyoverview", {"gameId": save_id})
	check(pharmacy is Dictionary and pharmacy.canPurchase, "morning pharmacy available")
	await call_api("pharmacy", "purchasemedicine", {"gameId": save_id, "medicineId": "medicine-cold", "quantity": 1})
	await call_api("clinic", "hirestaff", {"gameId": save_id, "role": "Nurse"})
	await call_api("game", "openbusinessday", {"gameId": save_id})
	var opened: Variant = await call_api("game", "loadgame", {"gameId": save_id})
	check(opened.state.currentMinute == 540, "opening at 09:00")
	# AI calls are explicitly opt-in to keep repeated regression runs deterministic.
	if "--ai" in OS.get_cmdline_user_args():
		var patient: Variant = await call_api("patient", "generatepatient", {"gameId": save_id})
		var start: Variant = await call_api("consultation", "startconsultation", {"gameId": save_id, "patientId": patient.id})
		if start is Dictionary:
			check(start.has("opening"), "AI opening received")
			check(not start.has("status"), "start response no longer exposes conversation status")
			var active_save: Variant = await call_api("game", "loadgame", {"gameId": save_id})
			var active_snapshots: Array = active_save.consultationSnapshots.filter(func(s): return s.active)
			check(active_snapshots.size() == 1, "active visit restored outside conversation object")
			if not active_snapshots.is_empty():
				var talk: Dictionary = active_snapshots[0].consultation
				check(talk.day == 1 and not talk.has("caseId") and not talk.has("status") and not talk.has("settled") and not talk.has("dialogueCount"), "stable conversation contract")
			var reply: Variant = await call_api("consultation", "submitplayertext", {"consultationId": start.consultationId, "text": "您好，给您开感冒药，请按照说明用药，祝您早日康复。"})
			if reply is Dictionary and reply.get("endReason") == null:
				await call_api("consultation", "endconsultation", {"consultationId": start.consultationId})
			var current: Variant = await call_api("game", "loadgame", {"gameId": save_id})
			var cold_items: Array = current.state.inventory.items.filter(func(item): return item.medicine.id == "medicine-cold")
			check(cold_items.size() == 1 and cold_items[0].quantity == 10, "sale consumes exactly one medicine")
			check(current.ledgerTransactions.filter(func(entry): return entry.transactionType == "medicine-sale").size() == 1, "sale recorded once")
			for event in current.events:
				if event.eventType == "MedicalDispute" and not event.resolved:
					await call_api("event", "resolvemedicaldispute", {"eventId": event.id, "calmingText": "", "timedOut": true})
	var next: Variant = await call_api("game", "endbusinessdayearly", {"gameId": save_id})
	if next is Dictionary:
		check(next.currentDay == 2 and next.currentMinute == 510, "day 2 at 08:30")
		check(next.finance.dailyStatement.expense >= 200, "rent and nurse salary settled")
	var restored: Variant = await call_api("game", "loadgame", {"gameId": save_id})
	check(restored.state.currentDay == 2, "reload persisted next day")
	await call_api("achievement", "getachievementoverview", {"gameId": save_id})
	await call_api("game", "deletegame", {"gameId": save_id})
	var saves: Variant = await call_api("game", "listgamesaves")
	if saves is Array:
		check(saves.filter(func(s): return s.id == save_id).is_empty(), "temporary save cleaned up")
	print("INTEGRATION_FAILED" if failed else "INTEGRATION_OK")
	quit(1 if failed else 0)
