extends Node
const STEP := .5
var world
var active := false
var selected := -1
var items: Array[Dictionary] = []
var panel: PanelContainer
var label: Label
var overlay: Node3D
var ghost: Node3D
var footprint: MeshInstance3D
var origin := Vector2.ZERO
var turn := 0
var candidate_valid := false
var reason := ""
var map_transform: Transform3D
var map_size := 24.0
var item_buttons: Array[Button] = []

func _ready() -> void:
	world = get_parent()
	# Footprints use whole half-metre cells; model dimensions stay unchanged.
	var specs = [
		["DoctorDesk", "办公桌", Vector2(2,1), Vector2(-1.5,1.5), 0],
		["DoctorChair", "医生椅", Vector2(1,1), Vector2(-1,2.5), 2],
		["PatientChair", "患者椅", Vector2(.5,.5), Vector2(-.5,1), 0],
		["MedicineCabinet", "药柜", Vector2(1.5,.5), Vector2(-2.5,1), 1]]
	for s in specs:
		var node: Node3D = world.named("Clinic_"+s[0])
		items.append({"node":node,"label":s[1],"size":s[2],"origin":s[3],"turn":s[4]})
		apply_item(items.size()-1,s[3],s[4])
	for spec in JSON.parse_string(FileAccess.get_file_as_string("res://assets/test_furniture/catalog.json")):
		add_catalog_item(spec, spec.id)
	var layer := CanvasLayer.new()
	add_child(layer)
	panel = PanelContainer.new()
	panel.position = Vector2(880,20)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(.08,.12,.10,.97)
	panel.add_theme_stylebox_override("panel",style)
	layer.layer = 20
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	label = Label.new()
	label.custom_minimum_size.x = 500
	box.add_child(label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500,380)
	box.add_child(scroll)
	var list := VBoxContainer.new()
	scroll.add_child(list)
	for i in items.size():
		var b := Button.new()
		b.text = "%s  占地 %.1f × %.1f 米" % [items[i].label,items[i].size.x,items[i].size.y]
		b.pressed.connect(func(): select_item(i))
		list.add_child(b)
		item_buttons.append(b)
	refresh_buttons()
	var store_button := Button.new()
	store_button.text = "收纳选中测试家具（Del）"
	store_button.pressed.connect(store_selected)
	box.add_child(store_button)
	var close := Button.new()
	close.text = "结束家具摆放（F），返回扩建地图"
	close.pressed.connect(finish)
	box.add_child(close)
	panel.hide()
	if world.status: world.status.tooltip_text = "B：扩建地图；F：家具摆放；Space：跳跃"

func size_at(item: Dictionary, rotation: int) -> Vector2:
	return item.size if rotation % 2 == 0 else Vector2(item.size.y,item.size.x)

func rect_at(index: int, at: Vector2, rotation: int) -> Rect2:
	return Rect2(at,size_at(items[index],rotation))

func apply_item(index: int, at: Vector2, rotation: int) -> void:
	var item: Dictionary = items[index]
	set_stored(index, false)
	item.origin = at
	item.turn = rotation
	var center := at+size_at(item,rotation)*.5
	item.node.global_position = Vector3(center.x,0,center.y)
	item.node.rotation.y = rotation*PI/2

func serialize_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in items:
		result.append({"id":item_id(item), "x":item.origin.x, "z":item.origin.y, "turn":item.turn, "stored":item.get("stored",false)})
	return result

func restore_items(records: Array) -> void:
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/test_furniture/catalog.json"))
	for record in records:
		var id := str(record.get("id",""))
		if not items.any(func(item): return item_id(item) == id):
			for spec in catalog:
				if spec.id == id.get_slice("#",0):
					add_catalog_item(spec,id)
					break
		for index in items.size():
			if item_id(items[index]) == str(record.get("id", "")):
				apply_item(index, Vector2(float(record.get("x", items[index].origin.x)), float(record.get("z", items[index].origin.y))), int(record.get("turn", items[index].turn)))
				set_stored(index,bool(record.get("stored",false)))
				break

	refresh_buttons()

func valid(index: int, at: Vector2, rotation: int) -> bool:
	var rect := rect_at(index,at,rotation)
	for x in range(roundi(rect.size.x/STEP)):
		for z in range(roundi(rect.size.y/STEP)):
			var p := at+Vector2(x+.5,z+.5)*STEP
			if not world.tiles.has(Vector2i(floori(p.x),floori(p.y))):
				reason = "占地超出已购买房间"
				return false
	for i in items.size():
		if i != index and not items[i].get("stored",false) and rect.intersects(rect_at(i,items[i].origin,items[i].turn)):
			reason = "与其他家具占地重叠"
			return false
	if rect.intersects(Rect2(.1,0,2.8,1.4)):
		reason = "请留出入口和门扇活动空间"
		return false
	var p: Vector3 = world.player.global_position
	if rect.grow(.3).has_point(Vector2(p.x,p.z)):
		reason = "玩家在此处，请先移开"
		return false
	if world.pedestrian and world.pedestrian.mode == "seated":
		reason = "人物正在坐姿测试，请先按 T 让人物返回街道"
		return false
	# Test actual simplified furniture shapes against walls, ceiling and scenery.
	var root: Node3D = items[index].node
	var exclusions: Array[RID] = []
	for body in root.find_children("*","PhysicsBody3D",true,false): exclusions.append(body.get_rid())
	var center := rect.get_center()
	var target := Transform3D(Basis(Vector3.UP,rotation*PI/2),Vector3(center.x,0,center.y))
	for shape in root.find_children("*","CollisionShape3D",true,false):
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape.shape
		query.transform = target*root.global_transform.affine_inverse()*shape.global_transform
		query.transform.origin.y += .005
		query.collision_mask = 1
		query.exclude = exclusions
		if not world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			reason = "模型与墙体或场景碰撞"
			return false
	reason = "可放置：点击左键确认"
	return true

func blocks_removal(cell: Vector2i) -> bool:
	var removed := Rect2(Vector2(cell),Vector2.ONE).grow(.075)
	for i in items.size():
		if not items[i].get("stored",false) and removed.intersects(rect_at(i,items[i].origin,items[i].turn)): return true
	return false

func select_item(index: int) -> void:
	cancel_preview()
	selected = index
	turn = items[index].turn
	ghost = items[index].node.duplicate(0)
	ghost.position = Vector3.ZERO
	world.add_child(ghost)
	for body in ghost.find_children("*","PhysicsBody3D",true,false): body.free()
	ghost.hide()
	footprint = MeshInstance3D.new()
	footprint.mesh = BoxMesh.new()
	world.add_child(footprint)
	footprint.hide()

func cancel_preview() -> void:
	if is_instance_valid(ghost): ghost.queue_free()
	if is_instance_valid(footprint): footprint.queue_free()
	ghost = null
	footprint = null
	selected = -1

func finish() -> void:
	active = false
	world.camera.global_transform = map_transform
	world.camera.size = map_size
	panel.hide()
	cancel_preview()
	if is_instance_valid(overlay): overlay.queue_free()
	world.panel.visible = world.building
	world.refresh_ui()

func start() -> void:
	if not world.building: world.toggle_build()
	map_transform = world.camera.global_transform
	map_size = world.camera.size
	world.camera.size = 12
	world.camera.position = Vector3(2.5,25,3)
	active = true
	world.panel.hide()
	panel.show()
	label.text = "选择家具，然后移动鼠标预览\nR：旋转 90°  左键：放置  Esc：取消\n占地边缘吸附 0.5 米网格"
	overlay = Node3D.new()
	world.add_child(overlay)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(.35,.8,.55)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for cell: Vector2i in world.tiles:
		for axis in 2:
			for offset in [0.0,.5,1.0]:
				var line := MeshInstance3D.new()
				var mesh := BoxMesh.new()
				mesh.size = Vector3(.012,.008,1) if axis==0 else Vector3(1,.008,.012)
				line.mesh = mesh
				line.material_override = mat
				line.position = Vector3(cell.x+offset,.012,cell.y+.5) if axis==0 else Vector3(cell.x+.5,.012,cell.y+offset)
				overlay.add_child(line)

func _process(_delta: float) -> void:
	if not active or selected < 0: return
	var mouse: Vector2 = world.get_viewport().get_mouse_position()
	if panel.get_global_rect().has_point(mouse): return
	var camera: Camera3D = world.camera
	var hit = Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(mouse),camera.project_ray_normal(mouse))
	if hit == null: return
	var size := size_at(items[selected],turn)
	origin = (Vector2(hit.x,hit.z)-size*.5).snapped(Vector2.ONE*STEP)
	candidate_valid = valid(selected,origin,turn)
	var center := origin+size*.5
	ghost.global_position = Vector3(center.x,0,center.y)
	ghost.rotation.y = turn*PI/2
	ghost.show()
	footprint.mesh.size = Vector3(size.x,.025,size.y)
	footprint.position = Vector3(center.x,.025,center.y)
	footprint.show()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(.1,.9,.3,.45) if candidate_valid else Color(1,.15,.1,.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	footprint.material_override = mat
	for mesh in ghost.find_children("*","MeshInstance3D",true,false): mesh.material_override = mat
	label.text = "%s · %.1f × %.1f 米\n%s\nR 旋转 · 左键确认 · Esc 取消" % [items[selected].label,size.x,size.y,reason]

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F:
			if active: finish()
			else:
				if not world.building: world.toggle_build()
				world.build_menu.tabs.current_tab = 2
				world.refresh_ui()
			get_viewport().set_input_as_handled()
		elif active and event.physical_keycode == KEY_B:
			finish()
		elif active and event.physical_keycode == KEY_DELETE:
			store_selected()
		elif active and event.physical_keycode == KEY_R:
			turn = (turn+1)%4
			get_viewport().set_input_as_handled()
		elif active and event.physical_keycode == KEY_ESCAPE:
			cancel_preview()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if active and selected >= 0 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if valid(selected,origin,turn):
			apply_item(selected,origin,turn)
			cancel_preview()
			label.text = "家具已放置，可继续选择其他家具。"
			if world.has_method("save_world_state"): world.save_world_state.call_deferred()
			refresh_buttons()
			finish()
		get_viewport().set_input_as_handled()

func set_stored(index: int, stored: bool) -> void:
	var item: Dictionary = items[index]
	item.stored = stored
	item.node.visible = not stored
	# Park stored bodies outside the playable world; hidden nodes still collide.
	if stored: item.node.position = Vector3(0,-1000-index*5,0)

func refresh_buttons() -> void:
	for i in item_buttons.size():
		var item: Dictionary = items[i]
		item_buttons[i].text = "%s · %s · %.1f×%.1f m" % [item.label,"仓库" if item.get("stored",false) else "已摆放",item.size.x,item.size.y]
		item_buttons[i].tooltip_text = "装饰 +%s · 声誉 +%s · 建议售价 ¥%s" % [item.get("decoration",0),item.get("reputation",0),item.get("price",0)]

func store_selected() -> void:
	if selected < 4:
		label.text = "请选择测试家具；接诊必需家具暂不收纳。"
		return
	set_stored(selected,true)
	cancel_preview()
	refresh_buttons()
	label.text = "已收纳；摆放收益已撤销。"
	if world.has_method("save_world_state"): world.save_world_state.call_deferred()

func bonuses() -> Dictionary:
	var counts := {}
	var decoration := 0.0
	var reputation := 0.0
	for item in items:
		if item.get("stored",false) or not layout_legal(items.find(item)): continue
		var id := item_id(item).get_slice("#",0)
		var count := int(counts.get(id,0))
		var factor := 1.0 if count == 0 else (0.5 if count == 1 else 0.0)
		counts[id] = count+1
		decoration += float(item.get("decoration",0))*factor
		reputation += float(item.get("reputation",0))*factor
	return {"decoration":decoration,"reputation":minf(reputation,10.0),"tipMultiplier":1.0+minf(decoration,50.0)/100.0}

func layout_legal(index: int) -> bool:
	var item: Dictionary = items[index]
	var rect := rect_at(index,item.origin,item.turn)
	if rect.intersects(Rect2(.1,0,2.8,1.4)): return false
	for x in range(roundi(rect.size.x/STEP)):
		for z in range(roundi(rect.size.y/STEP)):
			var p: Vector2 = item.origin+Vector2(x+.5,z+.5)*STEP
			if not world.tiles.has(Vector2i(floori(p.x),floori(p.y))): return false
	for i in items.size():
		if i != index and not items[i].get("stored",false) and rect.intersects(rect_at(i,items[i].origin,items[i].turn)): return false
	return true

func add_catalog_item(spec: Dictionary, id: String) -> void:
	var node: Node3D = load("res://assets/test_furniture/%s.glb" % spec.id).instantiate()
	node.name = "Clinic_" + id
	world.add_child(node)
	for mesh in node.find_children("*", "MeshInstance3D", true, false): mesh.create_convex_collision()
	items.append({"node":node,"id":id,"label":spec.label,"size":Vector2(spec.width,spec.depth),"origin":Vector2.ZERO,"turn":0,"stored":true,"decoration":spec.decoration,"reputation":spec.reputation,"price":spec.price})
	set_stored(items.size()-1,true)

func item_id(item: Dictionary) -> String:
	return str(item.get("id",str(item.node.name).replace("Clinic_", "")))
