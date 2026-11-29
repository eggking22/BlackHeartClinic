extends Node3D

var api = preload("res://scripts/api.gd").new()
var state: Dictionary = {}
var loaded: Dictionary = {}
var consultation: Dictionary = {}
var dispute: Dictionary = {}
var busy := false
var game_id := ""
var panel: VBoxContainer
var hud: Label
var notice: Label
var transcript: RichTextLabel
var input: LineEdit
var content: VBoxContainer
var patient_actor: Node3D
var buttons: Array[Button] = []
var countdown: Label
var deadline := 0.0
var dispute_sending := false
const SETTINGS = "E:/BlackHeartClinic/runtime/client.json"

func _ready() -> void:
	add_child(api)
	if FileAccess.file_exists(SETTINGS):
		var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
		if config is Dictionary:
			api.base_url = config.get("base_url", api.base_url)
			game_id = config.get("game_id", "")
	build_world()
	build_ui()
	show_menu()
	if "--capture" in OS.get_cmdline_user_args():
		await get_tree().create_timer(3.0).timeout
		get_viewport().get_texture().get_image().save_png("E:/BlackHeartClinic/runtime/preview.png")
		get_tree().quit()
	if "--smoke" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		print("SMOKE_OK: scene, UI and API adapter initialized")
		get_tree().quit()

func build_world() -> void:
	if not has_node("Clinic") and ResourceLoader.exists("res://assets/clinic.glb"):
		add_child(load("res://assets/clinic.glb").instantiate())
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(7, 6.5, 9)
	camera.look_at(Vector3(0, 1, 0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12.8
	camera.h_offset = 2.3
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.4
	add_child(sun)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("102b35")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("c3e0d9")
	environment.environment.ambient_light_energy = 0.65
	add_child(environment)
	patient_actor = Node3D.new()
	add_child(patient_actor)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.5
	body.mesh = capsule
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("d7a565")
	body.material_override = material
	body.position.y = 0.9
	patient_actor.add_child(body)
	patient_actor.position = Vector3(0, 0, 0.4)
	patient_actor.hide()

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var theme := Theme.new()
	theme.default_font_size = 19
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei"])
	theme.default_font = font
	var style := StyleBoxFlat.new()
	style.bg_color = Color("173d48")
	style.border_color = Color("42716f")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 15
	style.content_margin_right = 15
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	theme.set_stylebox("normal", "Button", style)
	var hover = style.duplicate()
	hover.bg_color = Color("2d6468")
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", hover)
	root.theme = theme
	var shade := Panel.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	shade.offset_bottom = 105
	root.add_child(shade)
	hud = Label.new()
	hud.position = Vector2(28, 18)
	hud.add_theme_font_size_override("font_size", 27)
	root.add_child(hud)
	var brand := Label.new()
	brand.text = "仁心诊所  /  BLACK HEART CLINIC"
	brand.position = Vector2(28, 65)
	brand.modulate = Color("91b7ae")
	root.add_child(brand)
	var box := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.12, 0.15, 0.96)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 22
	panel_style.content_margin_right = 22
	panel_style.content_margin_top = 20
	panel_style.content_margin_bottom = 20
	box.add_theme_stylebox_override("panel", panel_style)
	box.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	box.offset_left = -590
	box.offset_top = 120
	box.offset_right = -20
	box.offset_bottom = -70
	root.add_child(box)
	var scroll := ScrollContainer.new()
	box.add_child(scroll)
	panel = VBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 12)
	scroll.add_child(panel)
	notice = Label.new()
	notice.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	notice.offset_left = 25
	notice.offset_top = -57
	notice.offset_right = -25
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(notice)

func clear_panel(title: String) -> void:
	buttons.clear()
	countdown = null
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	label(title, 28)
	update_hud()

func label(value: String, size: int = 19) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", size)
	panel.add_child(item)
	return item

func button(title: String, action: Callable) -> Button:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size.y = 43
	panel.add_child(item)
	buttons.append(item)
	item.pressed.connect(func():
		if busy: return
		busy = true
		lock_buttons(true)
		notice.text = "正在处理…"
		await action.call()
		busy = false
		lock_buttons(false)
		if notice.text == "正在处理…": notice.text = "操作已完成"
	)
	return item

func lock_buttons(value: bool) -> void:
	for item in buttons:
		if is_instance_valid(item): item.disabled = value

func field(placeholder: String, value: String = "") -> LineEdit:
	var item := LineEdit.new()
	item.placeholder_text = placeholder
	item.text = value
	item.custom_minimum_size.y = 46
	panel.add_child(item)
	return item

func update_hud() -> void:
	if state.is_empty():
		hud.text = "黑心诊所模拟器"
		return
	var minute := int(state.get("currentMinute", 510))
	hud.text = "第 %d 天   %02d:%02d    ¥ %.2f    声誉 %.1f" % [state.currentDay, minute / 60, minute % 60, state.finance.cash, state.reputation.score]
	patient_actor.visible = not consultation.is_empty()

func save_settings() -> void:
	var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
	if file: file.store_string(JSON.stringify({"game_id": game_id, "base_url": api.base_url}))

func request(service: String, method: String, body: Dictionary = {}) -> Variant:
	var result: Variant = await api.call_api(service, method, body)
	if not api.last_error.is_empty(): notice.text = api.last_error
	return result

func show_menu() -> void:
	clear_panel("黑心诊所模拟器")
	label("接手一间小诊所。每一张处方，都在改变它的未来。")
	label("Godot 迁移版 · 经营数据由本地后端保存", 16)
	var name_input := field("医生姓名", "院长")
	button("开始新游戏（保留已有存档）", func():
		var result: Variant = await request("game", "startgame", {"playerName": name_input.text, "replaceGameId": null})
		if result is Dictionary:
			game_id = result.id
			save_settings()
			if await reload_game(): show_clinic()
	)
	button("载入存档", show_saves)
	if not game_id.is_empty():
		button("继续上次经营", func():
			if await reload_game(): show_clinic()
		)
	var server := field("后端地址", api.base_url)
	button("保存连接地址", func():
		api.base_url = server.text.strip_edges().trim_suffix("/")
		save_settings()
		notice.text = "已保存后端地址。"
	)
	button("退出游戏", func(): get_tree().quit())

func show_saves() -> void:
	var saves: Variant = await request("game", "listgamesaves")
	if not saves is Array: return
	clear_panel("载入存档")
	if saves.is_empty(): label("暂无存档，请先开始新游戏。")
	for record in saves:
		var id: String = record.id if record.has("id") else record.get("gameId", "")
		button("%s · 第 %s 天" % [record.get("playerName", "院长"), record.get("currentDay", 1)], func():
			game_id = id
			save_settings()
			if await reload_game(): show_clinic()
		)
		button("删除此存档…", func(): confirm_delete(id))
	button("返回主菜单", show_menu)

func confirm_delete(id: String) -> void:
	clear_panel("删除存档")
	label("将删除这局经营记录及其关联数据，无法撤销。")
	button("确认删除", func():
		var result: Variant = await request("game", "deletegame", {"gameId": id})
		if result != null:
			if game_id == id:
				game_id = ""
				state = {}
				save_settings()
			await show_saves()
	)
	button("取消", show_saves)

func reload_game() -> bool:
	var result: Variant = await request("game", "loadgame", {"gameId": game_id})
	if not result is Dictionary: return false
	loaded = result
	state = result.state
	consultation = {}
	dispute = {}
	for snapshot in result.get("consultationSnapshots", []):
		if snapshot.get("active", false): consultation = snapshot
	for event in result.get("events", []):
		if event.eventType == "MedicalDispute" and not event.resolved: dispute = event
	update_hud()
	return true

func show_clinic() -> void:
	if not dispute.is_empty():
		show_dispute()
		return
	if not consultation.is_empty():
		show_consultation()
		return
	clear_panel("仁心诊所 · 接诊台")
	if state.get("bankrupt", false):
		label("本次经营已经结束。可查看成就与经营记录。")
	else:
		label("早晨备货，营业接诊。患者的信任与诊所的现金，都需要你作出选择。")
		if int(state.currentMinute) < 1020: button("接待下一位患者", welcome_patient)
		button("药房与采购", show_pharmacy)
		button("员工管理", show_staff)
		if int(state.currentMinute) >= 540:
			button("日结算" if int(state.currentMinute) >= 1020 else "提前下班…", confirm_day)
	button("账本与成就", show_records)
	button("刷新／恢复状态", func():
		if await reload_game(): show_clinic()
	)
	button("返回主菜单", show_menu)

func welcome_patient() -> void:
	var follow_up: Variant = await request("reputation", "tryrecoveryfollowup", {"gameId": game_id})
	if not api.last_error.is_empty(): return
	if follow_up is Dictionary:
		await reload_game()
		clear_panel("康复回访")
		label(follow_up.get("message", "感谢医生！"))
		label("声誉 +1")
		button("继续", show_clinic)
		return
	if await request("game", "openbusinessday", {"gameId": game_id}) == null: return
	var patient: Variant = await request("patient", "generatepatient", {"gameId": game_id})
	if patient == null: return
	var result: Variant = await request("consultation", "startconsultation", {"gameId": game_id, "patientId": patient.id})
	if result == null: return
	if await reload_game():
		patient_actor.position.x = -3
		create_tween().tween_property(patient_actor, "position:x", 0.0, 0.6)
		show_clinic()

func show_consultation() -> void:
	clear_panel("患者问诊")
	transcript = RichTextLabel.new()
	transcript.custom_minimum_size.y = 260
	transcript.scroll_following = true
	panel.add_child(transcript)
	for message in consultation.consultation.get("dialogueHistory", []):
		transcript.add_text(("医生" if message.speaker == "player" else "患者") + "：" + message.content + "\n\n")
	var shopping: Array = consultation.get("prescriptionItems", [])
	var names: Array[String] = []
	for item in shopping: names.append("%s × %s" % [item.medicine.name, item.quantity])
	label("待结算药品：" + ("、".join(names) if not names.is_empty() else "暂无"), 16)
	input = field("输入问诊内容或药品名称")
	input.max_length = 500
	button("发送", func():
		if input.text.strip_edges().is_empty():
			notice.text = "请输入问诊内容。"
			return
		await finish_reply("submitplayertext", {"consultationId": consultation.consultation.id, "text": input.text})
	)
	button("结束本次接诊", func(): await finish_reply("endconsultation", {"consultationId": consultation.consultation.id}))
	button("刷新／恢复状态", func():
		if await reload_game(): show_clinic()
	)
	button("返回主菜单（保留接诊）", show_menu)

func finish_reply(method: String, body: Dictionary) -> void:
	var result: Variant = await request("consultation", method, body)
	if not result is Dictionary: return
	if not await reload_game(): return
	if not dispute.is_empty():
		show_dispute()
	elif consultation.is_empty():
		clear_panel("本次接诊已结算")
		if result.get("patientMessage") is Dictionary: label(result.patientMessage.content)
		if result.get("nurseGuidance") is Dictionary: label(result.nurseGuidance.content)
		if result.get("stockShortage", false): label("库存不足，未出售药品。")
		label("收入、库存及声誉已保存。")
		button("回到接诊台", show_clinic)
	else: show_consultation()

func show_pharmacy() -> void:
	var result: Variant = await request("pharmacy", "getpharmacyoverview", {"gameId": game_id})
	if not result is Dictionary: return
	clear_panel("药房与采购")
	label("采购仅在 08:30 准备阶段开放。", 16)
	for item in result.inventory.items: label("%s  × %s" % [item.medicine.name, item.quantity], 17)
	if result.canPurchase:
		label("市场", 23)
		for medicine in result.marketMedicines:
			button("%s · 进价 ¥%s / 售价 ¥%s · 买 1 份" % [medicine.name, medicine.price.purchasePrice, medicine.price.salePrice], func():
				if await request("pharmacy", "purchasemedicine", {"gameId": game_id, "medicineId": medicine.id, "quantity": 1}) != null:
					await reload_game()
					await show_pharmacy()
			)
	button("返回", show_clinic)

func show_staff() -> void:
	clear_panel("员工管理")
	for employee in state.clinic.employees: label("%s · 日薪 ¥%s" % [employee.name, employee.dailySalary])
	for role in ["Nurse", "SecurityGuard"]:
		button(("雇佣护士" if role == "Nurse" else "雇佣保安") + " · 日薪 ¥100", func():
			if await request("clinic", "hirestaff", {"gameId": game_id, "role": role}) != null:
				await reload_game()
				show_staff()
		)
	button("返回", show_clinic)

func confirm_day() -> void:
	clear_panel("结束今日营业")
	label("结算房租水电 ¥100 和在职员工工资，随后进入次日。现金不足将结束经营。")
	button("确认结算", func():
		var method := "advancegameday" if int(state.currentMinute) >= 1020 else "endbusinessdayearly"
		if await request("game", method, {"gameId": game_id}) != null:
			await reload_game()
			clear_panel("每日经营报告")
			var report: Variant = state.finance.get("dailyStatement")
			if report is Dictionary:
				label("收入 ¥%s\n支出 ¥%s\n结余 ¥%s" % [report.get("income", 0), report.get("expense", 0), report.get("closingCash", 0)])
			button("继续", show_clinic)
	)
	button("继续营业", show_clinic)

func show_records() -> void:
	var achievements: Variant = await request("achievement", "getachievementoverview", {"gameId": game_id})
	clear_panel("账本与成就")
	for entry in loaded.get("ledgerTransactions", []).slice(-20):
		label("第 %s 天 · %s · ¥%s" % [entry.occurredOn, entry.description, entry.amount], 16)
	if achievements is Dictionary:
		label("成就与结局", 25)
		for entry in achievements.get("entries", []):
			var unlocked: bool = entry.id in achievements.get("unlockedAchievementIds", [])
			label(("✓ " if unlocked else "○ ") + entry.title, 21)
			label(entry.description, 16)
	button("返回", show_clinic)

func show_dispute() -> void:
	clear_panel("医患纠纷 · 请安抚患者")
	label(dispute.description)
	countdown = label("剩余 20 秒")
	input = field("输入安抚话术")
	deadline = Time.get_ticks_msec() / 1000.0 + 20.0
	button("提交安抚", func():
		if input.text.strip_edges().is_empty():
			notice.text = "请输入安抚话术。"
			return
		await resolve_dispute(false)
	)

func _process(_delta: float) -> void:
	if is_instance_valid(countdown) and not dispute_sending and not dispute.is_empty():
		var seconds := maxi(0, ceili(deadline - Time.get_ticks_msec() / 1000.0))
		countdown.text = "剩余 %s 秒" % seconds
		if seconds == 0 and not busy:
			busy = true
			lock_buttons(true)
			await resolve_dispute(true)
			busy = false
			lock_buttons(false)

func resolve_dispute(timed_out: bool) -> void:
	dispute_sending = true
	var result: Variant = await request("event", "resolvemedicaldispute", {"eventId": dispute.id, "calmingText": input.text, "timedOut": timed_out})
	if result is Dictionary:
		await reload_game()
		clear_panel("医闹处理结果")
		label(result.message)
		button("继续", show_clinic)
	else:
		countdown = null
		for item in buttons: item.hide()
		button("重新加载事件状态", func():
			if await reload_game(): show_clinic()
		)
	dispute_sending = false
