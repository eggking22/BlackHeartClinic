extends "res://world/clinic_world.gd"
const FLOOR = preload("res://assets/modular_architecture/FloorTile.glb")
const WALL = preload("res://assets/modular_architecture/WallSegment.glb")
const API = preload("res://scripts/api.gd")
const WORLD_PATIENT = preload("res://world/world_patient.gd")
const GAME_SESSION = preload("res://world/game_session.gd")
const DIRS = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var tiles: Dictionary = {}
var history: Array[Vector2i] = []
var room: Node3D
var roofs: Array[Node3D] = []
var building := false
var panel: PanelContainer
var info: Label
var grid: GridContainer
var saved_camera: Transform3D
var marker: MeshInstance3D
var edges := 0
var furniture_placement: Node
var game_hud: Node
var game_paused := false
var api: Node
var session: Node
var game_id := ""
var game_state: Dictionary = {}
var world_ready := false
var saving_world := false
var world_save_pending := false
var business_open := false
var business_board: Node3D
var board_material: StandardMaterial3D
var patient_actors: Array = []
var active_patient
var next_patient_minute := 570
var player_is_seated := false
var player_seat: Node3D
var dialogue_panel: PanelContainer
var dialogue_text: Label
var dialogue_transcript: RichTextLabel
var dialogue_input: LineEdit
var dialogue_send: Button
var dialogue_finish: Button
var dialogue_shopping: Label
var dialogue_analysis: Label
var active_consultation_id := ""
var dialogue_busy := false
var management_panel: PanelContainer
var management_content: VBoxContainer
var dispute_panel: PanelContainer
var dispute_input: TextEdit
var active_dispute: Dictionary = {}
var pending_patient_departure := false
var local_save_timer := 0.0
const PROFILE_PATH := "user://clinic_world_profile.json"

func _build_hud() -> void:
	game_hud = load("res://world/game_hud.gd").new()
	game_hud.world = self
	add_child(game_hud)

func obsolete(n: String) -> bool:
	for prefix in ["FloorTile_Placed", "CeilingTile_Placed", "RoofTile_Placed", "Clinic_SouthWall", "Clinic_WestWall", "Clinic_EastWall", "WallCorner_Placed", "ClinicRoofEdge", "ClinicCeilingTrim"]:
		if n.begins_with(prefix): return true
	return false

func _build_clinic_collision() -> void:
	var kept: Array = []
	for c in clinic_data.collisions:
		if not obsolete(str(c.parent)): kept.append(c)
	clinic_data.collisions = kept
	super._build_clinic_collision()

func _ready() -> void:
	super._ready()
	for node in model.find_children("*", "Node3D", true, false):
		if obsolete(str(node.name)): node.hide()
	# Move entire southern background building roots, including their colliders,
	# into a rear row in this demo only. Source GLB and review scene stay intact.
	for item in neighborhood_data.instances:
		var node := named(str(item.node))
		if node and ("House" in str(item.asset) or "Residence" in str(item.asset) or "Workshop" in str(item.asset) or "Courtyard" in str(item.asset)):
			if absf(node.position.x) < 13 and node.position.z >= 0 and node.position.z < 16:
				node.position.z += 18
	for x in range(-3, 3):
		for z in range(4): tiles[Vector2i(x,z)] = true
	room = Node3D.new()
	room.name = "ExpandableClinic"
	add_child(room)
	marker = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(.96,.04,.96)
	marker.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15,.85,.35,.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker.material_override = mat
	add_child(marker)
	marker.hide()
	make_ui()
	rebuild()
	if status: status.tooltip_text = "B：扩建地图；F：家具摆放；Space：跳跃"
	furniture_placement = load("res://world/furniture_placement.gd").new()
	add_child(furniture_placement)
	make_business_board()
	make_patient_dialogue()
	make_management_panel()
	api = API.new()
	add_child(api)
	session = GAME_SESSION.new()
	add_child(session)
	connect_game_session.call_deferred()

func allowed(cell: Vector2i) -> bool:
	if cell.x < -9 or cell.x >= 9 or cell.y < 0 or cell.y >= 12 or tiles.has(cell): return false
	for d in DIRS:
		if tiles.has(cell+d): return true
	return false

func expand(cell: Vector2i) -> bool:
	if not allowed(cell): return false
	tiles[cell] = true
	history.append(cell)
	rebuild()
	return true

func undo() -> bool:
	if history.is_empty(): return false
	var cell: Vector2i = history.back()
	if furniture_placement and furniture_placement.blocks_removal(cell):
		info.text = "无法撤销：请先移走该地块或墙边的家具。"
		return false
	# Keep a margin for the player's capsule and for the restored boundary wall.
	var p := player.global_position
	if p.x > cell.x-.4 and p.x < cell.x+1.4 and p.z > cell.y-.4 and p.z < cell.y+1.4:
		info.text = "无法撤销：请先让玩家离开该地块及墙边。"
		return false
	if pedestrian and pedestrian.visible:
		var q: Vector3 = pedestrian.global_position
		if q.x > cell.x-.4 and q.x < cell.x+1.4 and q.z > cell.y-.4 and q.z < cell.y+1.4:
			info.text = "无法撤销：人物占用了该地块。"
			return false
	history.pop_back()
	tiles.erase(cell)
	rebuild()
	return true

func rebuild() -> void:
	for child in room.get_children():
		room.remove_child(child)
		child.queue_free()
	roofs.clear()
	edges = 0
	for cell: Vector2i in tiles:
		var floor_model: Node3D = FLOOR.instantiate()
		floor_model.position = Vector3(cell.x+.5,0,cell.y+.5)
		room.add_child(floor_model)
		add_box(room,"TileFloor", Vector3(cell.x+.5,-.075,cell.y+.5),Vector3(1,.15,1))
		var roof := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1,.12,1)
		roof.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(.65,.62,.48)
		roof.material_override = mat
		roof.position = Vector3(cell.x+.5,4.06,cell.y+.5)
		room.add_child(roof)
		roofs.append(roof)
		roof.visible = not building
		add_box(room,"TileCeiling",roof.position,Vector3(1,.12,1))
		for d: Vector2i in DIRS:
			if tiles.has(cell+d): continue
			# Retain the authored six-metre northern facade, window and entrance.
			if cell.y == 0 and d == Vector2i.UP and cell.x >= -3 and cell.x < 3: continue
			edges += 1
			var center := Vector3(cell.x+.5+d.x*.5,0,cell.y+.5+d.y*.5)
			var wall: Node3D = WALL.instantiate()
			wall.position = center
			wall.rotation.y = PI/2 if d.x != 0 else 0.0
			room.add_child(wall)
			add_box(room,"BoundaryWall",center+Vector3.UP*2,Vector3(.15,4,1.15) if d.x != 0 else Vector3(1.15,4,.15))
	refresh_ui()

func make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	panel = PanelContainer.new()
	panel.position = Vector2(880,20)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(.10,.13,.11,.96)
	panel.add_theme_stylebox_override("panel",panel_style)
	layer.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	info = Label.new()
	stack.add_child(info)
	var label := Label.new()
	label.text = "上方为北侧街道（不可扩建）\n绿色：可扩建  米色：已有  灰色：未连通\n鼠标悬停预览，点击扩建。原有 24 格不能撤销。"
	stack.add_child(label)
	grid = GridContainer.new()
	grid.columns = 18
	stack.add_child(grid)
	for z in range(12):
		for x in range(-9,9):
			var cell := Vector2i(x,z)
			var button := Button.new()
			button.custom_minimum_size = Vector2(30,28)
			button.set_meta("cell",cell)
			button.pressed.connect(func(): purchase_expansion(cell))
			button.mouse_entered.connect(func():
				marker.position = Vector3(cell.x+.5,.04,cell.y+.5)
				marker.visible = allowed(cell))
			button.mouse_exited.connect(func(): marker.hide())
			grid.add_child(button)
	var back := Button.new()
	back.text = "撤销上一次扩建"
	back.pressed.connect(request_undo_expansion)
	stack.add_child(back)
	var close := Button.new()
	close.text = "返回第一人称（B）"
	close.pressed.connect(toggle_build)
	stack.add_child(close)
	panel.hide()

func refresh_ui() -> void:
	var next_cost := (history.size() + 1) * 100
	var cash := float(game_state.get("finance", {}).get("cash", 0.0))
	info.text = "诊所 %d m² · 已扩建 %d 格 · 下块 ¥%d · 现金 ¥%.0f" % [tiles.size(),history.size(),next_cost,cash]
	for button in grid.get_children():
		var cell: Vector2i = button.get_meta("cell")
		button.disabled = not allowed(cell)
		button.text = "■" if tiles.has(cell) else ("+" if allowed(cell) else "·")
		button.modulate = Color(.85,.78,.5) if tiles.has(cell) else (Color(.3,1,.5) if allowed(cell) else Color(.4,.4,.4))

func toggle_build() -> void:
	building = not building
	status.visible = not building
	panel.visible = building
	marker.hide()
	for roof in roofs: roof.visible = not building
	if building:
		saved_camera = camera.global_transform
		camera.top_level = true
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 24
		camera.position = Vector3(5,25,5)
		camera.rotation = Vector3(-PI/2,0,0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.global_transform = saved_camera
		camera.top_level = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func profile_data() -> Dictionary:
	if not FileAccess.file_exists(PROFILE_PATH): return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
	return parsed if parsed is Dictionary else {}

func write_profile() -> void:
	if not world_ready or game_id.is_empty(): return
	var file := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"game_id":game_id, "world":world_payload(), "saved_at":Time.get_datetime_string_from_system()}))

func connect_game_session() -> void:
	var saved := profile_data()
	var force_new: bool = bool(get_tree().root.get_meta("clinic_world_force_new_save", false))
	var selected_game_id: String = str(get_tree().root.get_meta("clinic_world_load_game_id", ""))
	var requested_name: String = str(get_tree().root.get_meta("clinic_world_new_player_name", ""))
	if not selected_game_id.is_empty():
		get_tree().root.remove_meta("clinic_world_load_game_id")
		# 手动选择的存档不能套用上一个档案的本地世界快照。
		saved = {"game_id":selected_game_id}
	if not requested_name.is_empty(): get_tree().root.remove_meta("clinic_world_new_player_name")
	if force_new:
		get_tree().root.remove_meta("clinic_world_force_new_save")
		# 不读取旧档的游戏 ID 或世界 JSON，确保损坏旧档不会污染新档。
		saved = {}
	game_id = str(saved.get("game_id", ""))
	var loaded: Variant = null
	if not game_id.is_empty(): loaded = await api.call_api("game", "loadgame", {"gameId":game_id})
	if loaded == null:
		if not game_id.is_empty() and not api.last_error.is_empty() and not force_new:
			show_hint("旧存档加载失败：" + api.last_error + "。请返回主菜单选择“新建存档”。")
			return
		var player_name := requested_name if not requested_name.is_empty() else "社区诊所经营者"
		var started: Variant = await api.call_api("game", "startgame", {"playerName":player_name})
		if started == null:
			show_hint("无法创建经营存档：" + api.last_error)
			return
		game_id = str(started.id)
		game_state = started
		if session: session.configure(api, game_id, {"state":game_state})
	else:
		game_state = loaded.state
		if session: session.configure(api, game_id, loaded)
	var stored_world: Variant = await api.call_api("world", "loadclinicworld", {"gameId":game_id})
	if stored_world == null:
		show_hint("世界存档加载失败：" + api.last_error)
		return
	# 退出窗口时本地快照会先落盘；启动后优先把它同步回后端，避免
	# 玩家在两次周期同步之间离开时丢失最后的位置或门状态。
	var local_world: Dictionary = saved.get("world", {})
	if not local_world.is_empty(): stored_world = local_world
	apply_game_state(game_state)
	apply_world_state(stored_world)
	world_ready = true
	# 兼容此前已开业但因患者脚本错误而没有成功生成可视角色的旧存档。
	if business_open and patient_actors.is_empty(): restore_or_spawn_first_patient.call_deferred()
	write_profile()
	save_world_state.call_deferred()
	show_hint("经营存档已加载；门口经营牌可开关诊所")

func restore_active_consultation_visual() -> void:
	if session == null: return
	active_dispute = session.active_medical_dispute()
	if not active_dispute.is_empty(): show_medical_dispute.call_deferred()
	var snapshot: Dictionary = session.active_consultation()
	if snapshot.is_empty(): return
	var consultation: Dictionary = snapshot.get("consultation", {})
	var patient_id := str(consultation.get("patientId", ""))
	var record: Dictionary = session.patient(patient_id)
	if patient_id.is_empty() or record.is_empty(): return
	active_patient = null
	for actor in patient_actors:
		if is_instance_valid(actor) and actor.patient_id == patient_id:
			active_patient = actor
			actor.stage = "seated"
			actor.call_deferred("sit")
			break
	if active_patient == null or not is_instance_valid(active_patient):
		add_patient_actor({"id":patient_id, "name":str(record.get("name", "居民")), "stage":"seated"})
	active_consultation_id = str(consultation.get("id", ""))
	if dialogue_transcript: dialogue_transcript.clear()
	for message in consultation.get("dialogueHistory", []):
		if message is Dictionary:
			append_dialogue("你" if str(message.get("speaker", "")) == "player" else str(record.get("name", "患者")), dialogue_content(message))
	update_dialogue_summary(snapshot)

func apply_game_state(state: Dictionary) -> void:
	game_state = state
	var minute := int(game_state.get("currentMinute", 510))
	next_patient_minute = (floori(float(minute) / 30.0) + 1) * 30
	set_daylight(minute)
	if game_hud and game_hud.has_method("set_game_state"):
		game_hud.set_game_state(game_state, business_open)
	refresh_ui()

func apply_world_state(state: Dictionary) -> void:
	tiles.clear()
	for value in state.get("tiles", []):
		tiles[Vector2i(int(value.get("x", 0)), int(value.get("z", 0)))] = true
	history.clear()
	for value in state.get("history", []): history.append(Vector2i(int(value.get("x", 0)), int(value.get("z", 0))))
	if tiles.is_empty():
		for x in range(-3, 3):
			for z in range(4): tiles[Vector2i(x,z)] = true
	rebuild() # 先恢复地块，再创建新的墙体、天花和碰撞。
	if furniture_placement: furniture_placement.restore_items(state.get("furniture", []))
	var saved_player: Dictionary = state.get("player", {})
	player.global_position = Vector3(float(saved_player.get("x", SPAWN.x)), float(saved_player.get("y", SPAWN.y)), float(saved_player.get("z", SPAWN.z)))
	player.rotation.y = float(saved_player.get("yaw", 0.0))
	camera.rotation.x = float(saved_player.get("pitch", 0.0))
	door_target = OPEN_ANGLE if bool(state.get("doorOpen", false)) else 0.0
	door_angle = door_target
	apply_door_pose()
	business_open = bool(state.get("businessOpen", false))
	update_business_board()
	clear_patients()
	for patient_data in state.get("patients", []):
		if session and session.patient_visit_ended(str(patient_data.get("id", ""))): continue
		add_patient_actor(patient_data)
	restore_active_consultation_visual()
	update_queue_positions()
	if active_patient == null: admit_next_patient()

func world_payload() -> Dictionary:
	var cells: Array[Dictionary] = []
	for cell: Vector2i in tiles: cells.append({"x":cell.x, "z":cell.y})
	var steps: Array[Dictionary] = []
	for cell in history: steps.append({"x":cell.x, "z":cell.y})
	var patient_data: Array[Dictionary] = []
	for actor in patient_actors:
		if is_instance_valid(actor): patient_data.append({"id":actor.patient_id, "name":actor.patient_name, "stage":actor.stage})
	return {
		"tiles":cells, "history":steps,
		"furniture":furniture_placement.serialize_items() if furniture_placement else [],
		"player":{"x":player.global_position.x,"y":player.global_position.y,"z":player.global_position.z,"yaw":player.rotation.y,"pitch":camera.rotation.x},
		"doorOpen":door_target > 1.0, "businessOpen":business_open,
		"patients":patient_data, "savedAt":Time.get_datetime_string_from_system()
	}

func save_world_state() -> void:
	write_profile()
	if not world_ready or game_id.is_empty(): return
	if saving_world:
		world_save_pending = true
		return
	saving_world = true
	var saved: Variant = await api.call_api("world", "saveclinicworld", {"gameId":game_id, "world":world_payload()})
	if saved == null: show_hint("本地已保存；云端同步失败：" + api.last_error)
	saving_world = false
	if world_save_pending:
		world_save_pending = false
		save_world_state.call_deferred()

func purchase_expansion(cell: Vector2i) -> void:
	if not world_ready:
		show_hint("经营存档尚未连接，不能扩建。")
		return
	if not allowed(cell):
		show_hint("位置不合法：请选择相邻的东、西或南侧地块。")
		return
	var result: Variant = await api.call_api("world", "purchaseexpansion", {"gameId":game_id, "cell":{"x":cell.x,"z":cell.y}})
	if result == null:
		show_hint(api.last_error if not api.last_error.is_empty() else "扩建失败。")
		return
	apply_game_state(game_state.merged({"finance":game_state.get("finance", {}).merged({"cash":result.cash})}, true))
	apply_world_state(result.world)
	show_hint("已购买 1 m² 地块，花费 ¥%s" % result.cost)

func request_undo_expansion() -> void:
	if history.is_empty():
		show_hint("没有可撤销的扩建。")
		return
	var cell: Vector2i = history.back()
	if furniture_placement and furniture_placement.blocks_removal(cell):
		show_hint("无法撤销：请先移动该地块上的家具。")
		return
	var p := player.global_position
	if p.x > cell.x-.4 and p.x < cell.x+1.4 and p.z > cell.y-.4 and p.z < cell.y+1.4:
		show_hint("无法撤销：请先离开最后扩建地块。")
		return
	var result: Variant = await api.call_api("world", "undoexpansion", {"gameId":game_id})
	if result == null:
		show_hint(api.last_error if not api.last_error.is_empty() else "撤销失败。")
		return
	apply_game_state(game_state.merged({"finance":game_state.get("finance", {}).merged({"cash":result.cash})}, true))
	apply_world_state(result.world)
	show_hint("已撤销最后地块，退回 ¥%s" % result.cost)

func make_business_board() -> void:
	business_board = Node3D.new()
	business_board.name = "BusinessBoard"
	business_board.position = Vector3(3.0, .72, -.72)
	var board := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(.72, 1.05, .07)
	board.mesh = mesh
	board_material = StandardMaterial3D.new()
	board_material.albedo_color = Color("8e3b2d")
	board.material_override = board_material
	business_board.add_child(board)
	add_child(business_board)
	add_box(business_board, "BusinessBoardCollider", Vector3(0,0,0), Vector3(.78,1.1,.12))
	update_business_board()

func update_business_board() -> void:
	if board_material: board_material.albedo_color = Color("47795d") if business_open else Color("8e3b2d")

func board_in_focus() -> bool:
	if business_board == null or camera == null: return false
	var direction := business_board.global_position + Vector3.UP*.2 - camera.global_position
	return direction.length() < 2.3 and direction.normalized().dot(-camera.global_basis.z) > .62

func toggle_business_board() -> void:
	if not world_ready:
		show_hint("经营存档尚未加载。")
		return
	if business_open:
		var closed: Variant = await api.call_api("game", "endbusinessdayearly", {"gameId":game_id})
		if closed == null:
			show_hint(api.last_error)
			return
		business_open = false
		apply_game_state(closed)
		clear_patients()
		update_business_board()
		save_world_state.call_deferred()
		show_hint("经营牌已翻到打烊；已完成日结算并扣除 ¥100 生存开销。")
	else:
		var opened: Variant = await api.call_api("game", "openbusinessday", {"gameId":game_id})
		if opened == null:
			show_hint(api.last_error)
			return
		business_open = true
		apply_game_state(opened)
		update_business_board()
		if patient_actors.is_empty(): await restore_or_spawn_first_patient()
		save_world_state.call_deferred()
		show_hint("经营牌已翻到营业；每 30 分钟将有一位居民到访。")

func request_door_interaction() -> bool:
	var changed := super.request_door_interaction()
	if changed and business_open: advance_interaction_time.call_deferred(5)
	return changed

func doctor_seat_anchor() -> Node3D:
	for node in model.find_children("*", "Node3D", true, false):
		if "DoctorChair_SeatAnchor" in str(node.name): return node
	return null

func doctor_chair_in_focus() -> bool:
	var anchor := doctor_seat_anchor()
	if anchor == null or camera == null: return false
	var direction := anchor.global_position + Vector3.UP*.45 - camera.global_position
	return direction.length() < 2.0 and direction.normalized().dot(-camera.global_basis.z) > .58

func sit_player() -> void:
	var anchor := doctor_seat_anchor()
	if anchor == null: return
	player_seat = anchor
	player_is_seated = true
	player_locked = true
	player.velocity = Vector3.ZERO
	player.global_position = anchor.global_position
	player.rotation.y = anchor.global_rotation.y
	if player_animator and player_animator.has_animation("Man_SeatedDoctor"):
		player_animator.play("Man_SeatedDoctor")
		player_animator.seek(1.0, true)
		player_animator.pause()
	if player_skeleton:
		player_skeleton.force_update_all_bone_transforms()
		var hip := player_skeleton.find_bone("Hips")
		if hip >= 0:
			var world_hip := player_skeleton.to_global(player_skeleton.get_bone_global_pose(hip).origin)
			player.global_position += anchor.global_position + Vector3.UP*.07 - world_hip
	player_shape.set_deferred("disabled", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_patient_dialogue_if_ready()
	show_hint("已坐下接诊；按 E 起身。")

func stand_player() -> void:
	if not player_is_seated: return
	player_is_seated = false
	player_locked = false
	if dialogue_panel: dialogue_panel.hide()
	if player_animator and player_animator.has_animation("Man_Idle"): player_animator.play("Man_Idle")
	var exit_position := player.global_position + player.global_basis.z*.72
	player.global_position = Vector3(exit_position.x, .04, exit_position.z)
	player.velocity = Vector3.ZERO
	player_shape.set_deferred("disabled", false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	show_hint("已起身；患者对话已收起。")

func show_patient_dialogue_if_ready() -> void:
	if not player_is_seated or active_patient == null or not is_instance_valid(active_patient): return
	if active_patient.stage != "seated": return
	if dialogue_text: dialogue_text.text = "正在接诊：%s" % active_patient.patient_name
	if dialogue_panel: dialogue_panel.show()
	if active_consultation_id.is_empty() and not dialogue_busy:
		begin_active_consultation.call_deferred()
	elif dialogue_input:
		dialogue_input.grab_focus()

func restore_or_spawn_first_patient() -> void:
	var full_state: Variant = await api.call_api("game", "loadgame", {"gameId":game_id})
	if not full_state is Dictionary:
		show_hint("读取患者失败：" + api.last_error)
		return
	session.configure(api, game_id, full_state)
	restore_active_consultation_visual()
	if active_patient != null: return
	for first in full_state.get("patients", []):
		if session.patient_visit_ended(str(first.id)): continue
		add_patient_actor({"id":first.id, "name":first.name, "stage":"queue"})
		update_queue_positions()
		admit_next_patient()
		return
	await spawn_patient()

func patient_door_point() -> Vector3: return Vector3(1.5, 0, -.38)
func patient_exit_point() -> Vector3: return Vector3(1.5, 0, -3.1)
func patient_chair_point() -> Vector3:
	var anchor := patient_seat_anchor()
	return anchor.global_position if anchor else Vector3(-.25,0,1.25)

func patient_seat_anchor() -> Node3D:
	for node in model.find_children("*", "Node3D", true, false):
		if "PatientChair_SeatAnchor" in str(node.name): return node
	return null

func open_door_for_patient() -> void:
	door_target = OPEN_ANGLE

func add_patient_actor(data: Dictionary) -> void:
	var actor = WORLD_PATIENT.new()
	actor.setup(self, data)
	add_child(actor)
	patient_actors.append(actor)
	if str(data.get("stage", "")) == "seated": active_patient = actor

func clear_patients() -> void:
	for actor in patient_actors:
		if is_instance_valid(actor): actor.queue_free()
	patient_actors.clear()
	active_patient = null
	active_consultation_id = ""
	dialogue_busy = false
	pending_patient_departure = false
	if dialogue_transcript: dialogue_transcript.clear()
	if dialogue_panel: dialogue_panel.hide()

func update_queue_positions() -> void:
	var slot := 0
	for actor in patient_actors:
		if is_instance_valid(actor) and actor != active_patient and actor.stage == "queue":
			actor.wait_at(Vector3(1.5 - slot*.72, 0, -1.05))
			slot += 1

func admit_next_patient() -> void:
	if not active_dispute.is_empty() or dispute_panel != null: return
	if active_patient != null and is_instance_valid(active_patient): return
	for actor in patient_actors:
		if is_instance_valid(actor) and actor.stage == "queue":
			active_patient = actor
			active_consultation_id = ""
			if dialogue_transcript: dialogue_transcript.clear()
			actor.begin_visit()
			update_queue_positions()
			return

func patient_seated(actor) -> void:
	if actor != active_patient: return
	if dialogue_text: dialogue_text.text = "%s 已坐下，等待医生接诊。" % actor.patient_name
	if dialogue_panel and player_is_seated: dialogue_panel.show()
	if player_is_seated and active_consultation_id.is_empty() and not dialogue_busy:
		begin_active_consultation.call_deferred()
	save_world_state.call_deferred()

func make_patient_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_panel.position = Vector2(-340,-350)
	dialogue_panel.custom_minimum_size = Vector2(680,280)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(.07,.10,.10,.94)
	style.border_color = Color("88a8a0")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	dialogue_panel.add_theme_stylebox_override("panel", style)
	layer.add_child(dialogue_panel)
	var margins := MarginContainer.new()
	margins.add_theme_constant_override("margin_left", 16)
	margins.add_theme_constant_override("margin_right", 16)
	margins.add_theme_constant_override("margin_top", 12)
	margins.add_theme_constant_override("margin_bottom", 12)
	dialogue_panel.add_child(margins)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margins.add_child(box)
	dialogue_text = Label.new()
	dialogue_text.add_theme_font_size_override("font_size", 19)
	box.add_child(dialogue_text)
	dialogue_transcript = RichTextLabel.new()
	dialogue_transcript.bbcode_enabled = false
	dialogue_transcript.scroll_following = true
	dialogue_transcript.custom_minimum_size = Vector2(0, 126)
	dialogue_transcript.add_theme_font_size_override("normal_font_size", 16)
	box.add_child(dialogue_transcript)
	dialogue_shopping = Label.new()
	dialogue_shopping.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_shopping.add_theme_font_size_override("font_size", 14)
	dialogue_shopping.add_theme_color_override("font_color", Color("b8d9b1"))
	box.add_child(dialogue_shopping)
	dialogue_analysis = Label.new()
	dialogue_analysis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_analysis.add_theme_font_size_override("font_size", 13)
	dialogue_analysis.add_theme_color_override("font_color", Color("d9c99a"))
	box.add_child(dialogue_analysis)
	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 8)
	box.add_child(input_row)
	dialogue_input = LineEdit.new()
	dialogue_input.placeholder_text = "输入要对患者说的话…（Enter 发送）"
	dialogue_input.max_length = 500
	dialogue_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_input.text_submitted.connect(func(_text: String): submit_dialogue_text())
	input_row.add_child(dialogue_input)
	dialogue_send = Button.new()
	dialogue_send.text = "发送"
	dialogue_send.pressed.connect(func(): submit_dialogue_text())
	input_row.add_child(dialogue_send)
	dialogue_finish = Button.new()
	dialogue_finish.text = "结束本次接诊"
	dialogue_finish.pressed.connect(finish_active_patient)
	box.add_child(dialogue_finish)
	dialogue_panel.hide()

func make_management_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 14
	add_child(layer)
	management_panel = PanelContainer.new()
	management_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	management_panel.position = Vector2(-465, -300)
	management_panel.custom_minimum_size = Vector2(440, 600)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("e9eee4")
	skin.border_color = Color("54787b")
	skin.set_border_width_all(3)
	skin.set_corner_radius_all(12)
	skin.content_margin_left = 18
	skin.content_margin_right = 18
	skin.content_margin_top = 16
	skin.content_margin_bottom = 16
	management_panel.add_theme_stylebox_override("panel", skin)
	layer.add_child(management_panel)
	management_content = VBoxContainer.new()
	management_content.add_theme_constant_override("separation", 10)
	management_panel.add_child(management_content)
	management_panel.hide()

func management_label(value: String, size: int = 16) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("193d61"))
	return label

func clear_management_panel() -> void:
	if management_content == null: return
	for child in management_content.get_children(): child.queue_free()

func open_management_panel(kind: String) -> void:
	if management_panel == null: make_management_panel()
	clear_management_panel()
	management_panel.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var header := HBoxContainer.new()
	management_content.add_child(header)
	var title := management_label({"consultation":"接诊台", "pharmacy":"药房", "staff":"员工", "finance":"财务"}.get(kind, "诊所管理"), 25)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "关闭"
	close.pressed.connect(close_management_panel)
	header.add_child(close)
	if kind == "pharmacy": await show_pharmacy_panel()
	elif kind == "staff": await show_staff_panel()
	elif kind == "finance": await show_finance_panel()
	else: show_consultation_panel()

func close_management_panel() -> void:
	if management_panel: management_panel.hide()
	if not player_is_seated and not game_paused: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func show_consultation_panel() -> void:
	var queue_count := 0
	for actor in patient_actors:
		if is_instance_valid(actor) and actor.stage == "queue": queue_count += 1
	management_content.add_child(management_label("当前患者：" + (active_patient.patient_name if active_patient else "暂无")))
	management_content.add_child(management_label("门外排队：%d 人\n患者会每 30 分钟自动到访。坐到医生椅后可开始文字接诊。" % queue_count, 15))

func show_pharmacy_panel() -> void:
	var overview: Variant = await api.call_api("pharmacy", "getpharmacyoverview", {"gameId":game_id})
	if overview == null:
		management_content.add_child(management_label("无法读取药房：" + api.last_error))
		return
	management_content.add_child(management_label("库存 · 现金 ¥%.0f" % float(overview.get("cash", 0))))
	var inventory: Dictionary = overview.get("inventory", {})
	var inventory_items: Array = inventory.get("items", [])
	management_content.add_child(management_label("现有药品：" + ("、".join(pharmacy_item_names(inventory_items)) if not inventory_items.is_empty() else "暂无"), 15))
	management_content.add_child(management_label("市场药品" if bool(overview.get("canPurchase", false)) else "市场药品（仅营业准备阶段可采购）", 17))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 300)
	management_content.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for medicine in overview.get("marketMedicines", []):
		if not medicine is Dictionary: continue
		var row := HBoxContainer.new()
		list.add_child(row)
		var price: Dictionary = medicine.get("price", {})
		var text := management_label("%s\n进价 ¥%s · 售价 ¥%s" % [str(medicine.get("name", "药品")), str(price.get("purchasePrice", 0)), str(price.get("salePrice", 0))], 14)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var buy := Button.new()
		buy.text = "采购 1 份"
		buy.disabled = not bool(overview.get("canPurchase", false))
		var medicine_id := str(medicine.get("id", ""))
		buy.pressed.connect(func(): purchase_medicine(medicine_id))
		row.add_child(buy)

func pharmacy_item_names(items: Array) -> Array[String]:
	var names: Array[String] = []
	for item in items:
		if item is Dictionary:
			var medicine: Dictionary = item.get("medicine", {})
			names.append("%s ×%s" % [str(medicine.get("name", "药品")), int(item.get("quantity", 0))])
	return names

func purchase_medicine(medicine_id: String) -> void:
	if medicine_id.is_empty(): return
	var result: Variant = await api.call_api("pharmacy", "purchasemedicine", {"gameId":game_id, "medicineId":medicine_id, "quantity":1})
	if result == null:
		show_hint("采购失败：" + api.last_error)
		return
	await refresh_state_after_consultation()
	show_hint("采购成功，库存已更新。")
	await open_management_panel("pharmacy")

func show_staff_panel() -> void:
	var clinic: Dictionary = game_state.get("clinic", {})
	var staff: Array = clinic.get("employees", [])
	management_content.add_child(management_label("在职员工", 18))
	if staff.is_empty(): management_content.add_child(management_label("目前没有员工。", 15))
	for employee in staff:
		if employee is Dictionary:
			management_content.add_child(management_label("%s · %s · ¥%s/日" % [str(employee.get("name", "员工")), str(employee.get("role", "")), str(employee.get("dailySalary", 0))], 15))
	management_content.add_child(management_label("雇佣员工（每日工资 ¥100）", 18))
	var row := HBoxContainer.new()
	management_content.add_child(row)
	for spec in [["Nurse", "雇佣护士"], ["SecurityGuard", "雇佣保安"]]:
		var button := Button.new()
		button.text = spec[1]
		button.pressed.connect(func(): hire_staff(str(spec[0])))
		row.add_child(button)

func hire_staff(role: String) -> void:
	var result: Variant = await api.call_api("clinic", "hirestaff", {"gameId":game_id, "role":role})
	if result == null:
		show_hint("雇佣失败：" + api.last_error)
		return
	await refresh_state_after_consultation()
	show_hint("员工已加入诊所。")
	await open_management_panel("staff")

func show_finance_panel() -> void:
	if session and not await session.refresh():
		management_content.add_child(management_label("无法读取财务：" + api.last_error))
		return
	var current: Dictionary = session.loaded if session else {}
	var state: Dictionary = current.get("state", game_state)
	var finance: Dictionary = state.get("finance", {})
	management_content.add_child(management_label("现金 ¥%.0f · 声誉 %.1f" % [float(finance.get("cash", 0)), float(state.get("reputation", {}).get("score", 0))], 18))
	var statement: Variant = finance.get("dailyStatement", null)
	if statement is Dictionary:
		management_content.add_child(management_label("最近日结算：收入 ¥%s · 支出 ¥%s" % [str(statement.get("income", 0)), str(statement.get("expense", 0))], 15))
	management_content.add_child(management_label("最近流水", 18))
	var records: Array = current.get("ledgerTransactions", [])
	if records.is_empty(): management_content.add_child(management_label("尚无流水记录。", 15))
	for record in records.slice(maxi(0, records.size() - 8)):
		if record is Dictionary:
			management_content.add_child(management_label("第 %s 天 · %s · ¥%s\n%s" % [str(record.get("occurredOn", "")), str(record.get("transactionType", "")), str(record.get("amount", 0)), str(record.get("description", ""))], 14))

func append_dialogue(speaker: String, content: String) -> void:
	if dialogue_transcript == null or content.strip_edges().is_empty(): return
	dialogue_transcript.append_text("%s：%s\n\n" % [speaker, content.strip_edges()])
	dialogue_transcript.scroll_to_line(dialogue_transcript.get_line_count())

func dialogue_content(value: Variant) -> String:
	return str(value.get("content", "")) if value is Dictionary else ""

func update_dialogue_summary(snapshot_or_response: Dictionary) -> void:
	var items: Variant = snapshot_or_response.get("prescriptionItems", snapshot_or_response.get("shoppingList", []))
	var names: Array[String] = []
	for item in items:
		if item is Dictionary:
			var medicine: Dictionary = item.get("medicine", {})
			names.append("%s × %s" % [str(medicine.get("name", "药品")), int(item.get("quantity", 1))])
	if dialogue_shopping:
		dialogue_shopping.text = "待结算药品：" + ("、".join(names) if not names.is_empty() else "暂无")
	var analysis: Variant = snapshot_or_response.get("analysis", null)
	if analysis == null:
		var analyses: Variant = snapshot_or_response.get("playerTextAnalyses", [])
		if analyses is Array and not analyses.is_empty(): analysis = analyses.back()
	if dialogue_analysis:
		if analysis is Dictionary:
			dialogue_analysis.text = "沟通评估：%s · 意图：%s" % [str(analysis.get("attitude", "未评估")), str(analysis.get("intent", "问诊"))]
		else:
			dialogue_analysis.text = ""

func set_dialogue_busy(value: bool) -> void:
	dialogue_busy = value
	if dialogue_input: dialogue_input.editable = not value
	if dialogue_send:
		dialogue_send.disabled = value
		dialogue_send.text = "患者回应中…" if value else "发送"
	if dialogue_finish: dialogue_finish.disabled = value

func begin_active_consultation() -> void:
	if dialogue_busy or not player_is_seated or active_patient == null or not is_instance_valid(active_patient): return
	if active_patient.stage != "seated" or not active_consultation_id.is_empty(): return
	set_dialogue_busy(true)
	if dialogue_text: dialogue_text.text = "正在接诊：%s（患者正在说明情况…）" % active_patient.patient_name
	var started: Variant = await api.call_api("consultation", "startconsultation", {"gameId":game_id, "patientId":active_patient.patient_id})
	set_dialogue_busy(false)
	if started == null:
		append_dialogue("系统", "无法开始问诊：" + api.last_error)
		return
	if active_patient == null or not is_instance_valid(active_patient): return
	active_consultation_id = str(started.get("consultationId", ""))
	if active_consultation_id.is_empty():
		append_dialogue("系统", "问诊创建失败，请稍后重试。")
		return
	if dialogue_text: dialogue_text.text = "正在接诊：%s" % active_patient.patient_name
	append_dialogue(active_patient.patient_name, dialogue_content(started.get("opening", {})))
	update_dialogue_summary({"shoppingList": []})
	if dialogue_input and player_is_seated: dialogue_input.grab_focus()

func submit_dialogue_text() -> void:
	if dialogue_busy or dialogue_input == null or pending_patient_departure or not active_dispute.is_empty(): return
	var text := dialogue_input.text.strip_edges()
	if text.is_empty():
		show_hint("请输入问诊内容。")
		return
	if active_consultation_id.is_empty():
		show_hint("正在建立问诊，请稍候。")
		return
	set_dialogue_busy(true)
	var response: Variant = await api.call_api("consultation", "submitplayertext", {"consultationId":active_consultation_id, "text":text})
	if response == null:
		var error_text: String = api.last_error
		var recovered := await recover_finished_consultation()
		set_dialogue_busy(false)
		if not recovered: append_dialogue("系统", "发送失败：" + error_text)
		return
	dialogue_input.clear()
	append_dialogue("你", dialogue_content(response.get("playerMessage", {})) if dialogue_content(response.get("playerMessage", {})) != "" else text)
	append_dialogue(active_patient.patient_name if active_patient else "患者", dialogue_content(response.get("patientMessage", {})))
	update_dialogue_summary(response)
	await refresh_state_after_consultation()
	if response.get("medicalDispute") is Dictionary:
		active_dispute = response.medicalDispute
		show_medical_dispute()
	if response.get("endReason") != null:
		show_hint("本次问诊已结束，患者将离开。")
		if active_dispute.is_empty(): depart_active_patient()
		else: pending_patient_departure = true
	elif dialogue_input and player_is_seated:
		dialogue_input.grab_focus()
	set_dialogue_busy(false)

func finish_active_patient() -> void:
	if active_patient == null or active_consultation_id.is_empty() or dialogue_busy or pending_patient_departure or not active_dispute.is_empty(): return
	set_dialogue_busy(true)
	var response: Variant = await api.call_api("consultation", "endconsultation", {"consultationId":active_consultation_id})
	if response == null:
		var error_text: String = api.last_error
		var recovered := await recover_finished_consultation()
		set_dialogue_busy(false)
		if not recovered: append_dialogue("系统", "结束问诊失败：" + error_text)
		return
	append_dialogue("你", dialogue_content(response.get("playerMessage", {})))
	append_dialogue(active_patient.patient_name if active_patient else "患者", dialogue_content(response.get("patientMessage", {})))
	update_dialogue_summary(response)
	await refresh_state_after_consultation()
	if response.get("medicalDispute") is Dictionary:
		active_dispute = response.medicalDispute
		pending_patient_departure = true
		show_medical_dispute()
	if active_dispute.is_empty(): depart_active_patient()
	set_dialogue_busy(false)

func recover_finished_consultation() -> bool:
	# A failed/timeout request may already have committed. Read the exact visit
	# before retrying; never interpret a missing snapshot as a finished visit.
	var consultation_id := active_consultation_id
	if session == null or consultation_id.is_empty(): return false
	if not await session.refresh(): return false
	if consultation_id != active_consultation_id: return false
	apply_game_state(session.state())
	var snapshot: Dictionary = session.consultation_snapshot(consultation_id)
	if snapshot.is_empty() or not snapshot.has("active") or bool(snapshot.active): return false
	active_dispute = session.active_medical_dispute()
	if active_dispute.is_empty():
		depart_active_patient()
	else:
		pending_patient_departure = true
		show_medical_dispute()
	show_hint("本次问诊已结算，已恢复患者离场流程。")
	return true

func refresh_state_after_consultation() -> void:
	var loaded: Variant = await api.call_api("game", "loadgame", {"gameId":game_id})
	if loaded is Dictionary and loaded.get("state") is Dictionary:
		if session: session.configure(api, game_id, loaded)
		apply_game_state(loaded.state)

func depart_active_patient() -> void:
	if active_patient == null: return
	if dialogue_panel: dialogue_panel.hide()
	var leaving = active_patient
	patient_actors.erase(leaving)
	active_patient = null
	active_consultation_id = ""
	pending_patient_departure = false
	leaving.leave()
	admit_next_patient()
	save_world_state.call_deferred()

func show_medical_dispute() -> void:
	if active_dispute.is_empty() or dispute_panel != null: return
	game_paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	dispute_panel = PanelContainer.new()
	dispute_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dispute_panel.position = Vector2(-280, -220)
	dispute_panel.custom_minimum_size = Vector2(560, 440)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("fff0e8")
	skin.border_color = Color("a0443d")
	skin.set_border_width_all(3)
	skin.set_corner_radius_all(12)
	dispute_panel.add_theme_stylebox_override("panel", skin)
	layer.add_child(dispute_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	dispute_panel.add_child(box)
	var title := management_label("医闹发生", 27)
	title.add_theme_color_override("font_color", Color("8d3434"))
	box.add_child(title)
	box.add_child(management_label(str(active_dispute.get("description", "患者情绪失控，请及时安抚。")), 16))
	var countdown := management_label("安抚时间：20 秒", 16)
	countdown.name = "Countdown"
	box.add_child(countdown)
	dispute_input = TextEdit.new()
	dispute_input.placeholder_text = "输入安抚患者的话…"
	dispute_input.custom_minimum_size = Vector2(0, 120)
	box.add_child(dispute_input)
	var calm := Button.new()
	calm.text = "尝试安抚"
	calm.pressed.connect(func(): resolve_medical_dispute(false))
	box.add_child(calm)
	var timer := Timer.new()
	timer.name = "DisputeTimer"
	timer.wait_time = 20.0
	timer.one_shot = true
	timer.timeout.connect(func(): resolve_medical_dispute(true))
	dispute_panel.add_child(timer)
	timer.start()
	var ticker := Timer.new()
	ticker.name = "DisputeTicker"
	ticker.wait_time = 1.0
	ticker.timeout.connect(func():
		if is_instance_valid(countdown) and is_instance_valid(timer): countdown.text = "安抚时间：%d 秒" % ceili(timer.time_left)
	)
	dispute_panel.add_child(ticker)
	ticker.start()
	dispute_input.grab_focus()

func resolve_medical_dispute(timed_out: bool) -> void:
	if active_dispute.is_empty() or dispute_panel == null: return
	var text := dispute_input.text.strip_edges() if dispute_input else ""
	if not timed_out and text.is_empty():
		show_hint("请输入安抚患者的话。")
		return
	var result: Variant = await api.call_api("event", "resolvemedicaldispute", {"eventId":str(active_dispute.get("id", "")), "calmingText":text, "timedOut":timed_out})
	if result == null:
		show_hint("事件处理失败：" + api.last_error)
		return
	await refresh_state_after_consultation()
	for child in dispute_panel.get_children(): child.queue_free()
	var outcome := VBoxContainer.new()
	dispute_panel.add_child(outcome)
	outcome.add_child(management_label("医闹结算", 25))
	outcome.add_child(management_label(str(result.get("message", "事件已处理。")), 16))
	outcome.add_child(management_label("声誉变化：%s · 财产损失：¥%s" % [str(result.get("reputationDelta", 0)), str(result.get("cashLoss", 0))], 15))
	var close := Button.new()
	close.text = "继续经营"
	close.pressed.connect(close_medical_dispute)
	outcome.add_child(close)
	active_dispute = {}

func close_medical_dispute() -> void:
	if dispute_panel:
		var layer := dispute_panel.get_parent()
		layer.queue_free()
	dispute_panel = null
	dispute_input = null
	game_paused = false
	if not player_is_seated: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if pending_patient_departure and active_patient and is_instance_valid(active_patient): depart_active_patient()
	else: admit_next_patient()

func advance_interaction_time(minutes: int) -> void:
	if not business_open or game_id.is_empty(): return
	var result: Variant = await api.call_api("world", "advanceworldtime", {"gameId":game_id, "minutes":minutes})
	if result == null:
		show_hint(api.last_error)
		return
	game_state.currentDay = result.day
	game_state.currentMinute = result.minute
	apply_game_state(game_state)
	while business_open and int(game_state.currentMinute) >= next_patient_minute and next_patient_minute < 18*60:
		next_patient_minute += 30
		await spawn_patient()
	if int(game_state.currentMinute) >= 18*60:
		business_open = false
		update_business_board()
		clear_patients()
		var next_day: Variant = await api.call_api("game", "advancegameday", {"gameId":game_id})
		if next_day != null:
			apply_game_state(next_day)
			show_hint("18:00 自动下班，已结算 ¥100 生存开销。")
		save_world_state.call_deferred()

func spawn_patient() -> void:
	var queued := 0
	for actor in patient_actors:
		if is_instance_valid(actor) and actor.stage == "queue": queued += 1
	if queued >= 5:
		show_hint("门外已有 5 人排队，暂不生成新患者。")
		return
	var follow_up: Variant = await api.call_api("reputation", "tryrecoveryfollowup", {"gameId":game_id})
	if follow_up is Dictionary:
		await refresh_state_after_consultation()
		show_recovery_follow_up(follow_up)
		return
	var patient: Variant = await api.call_api("patient", "generatepatient", {"gameId":game_id})
	if patient == null:
		show_hint(api.last_error)
		return
	add_patient_actor({"id":patient.id, "name":patient.name, "stage":"queue"})
	update_queue_positions()
	admit_next_patient()
	save_world_state.call_deferred()

func show_recovery_follow_up(follow_up: Dictionary) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 19
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-235, -150)
	panel.custom_minimum_size = Vector2(470, 300)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("e9f8ff")
	skin.border_color = Color("397ea8")
	skin.set_border_width_all(3)
	skin.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", skin)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_child(management_label("康复回访", 25))
	box.add_child(management_label("%s：\n“%s”" % [str(follow_up.get("patientName", "居民")), str(follow_up.get("message", "谢谢医生。"))], 16))
	box.add_child(management_label("声誉 +%s" % str(follow_up.get("reputationDelta", 1)), 17))
	var close := Button.new()
	close.text = "继续经营"
	close.pressed.connect(func(): layer.queue_free())
	box.add_child(close)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		if game_hud: game_hud.toggle_drawers()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P:
		if game_hud: game_hud.toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE and game_hud and game_hud.paused:
		game_hud.toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_B:
		toggle_build()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E and player_is_seated:
		stand_player()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E and doctor_chair_in_focus():
		sit_player()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E and board_in_focus():
		toggle_business_board()
		get_viewport().set_input_as_handled()
		return
	if not building: super._unhandled_input(event)

func _physics_process(delta: float) -> void:
	if not building and not game_paused: super._physics_process(delta)
	local_save_timer += delta
	if world_ready and local_save_timer >= 12.0:
		local_save_timer = 0.0
		save_world_state.call_deferred()
	if not building and not game_paused and board_in_focus() and toast_seconds <= 0:
		prompt.text = "E  %s经营牌" % ("翻到打烊" if business_open else "翻到营业")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		write_profile()
