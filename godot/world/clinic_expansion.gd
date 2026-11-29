extends "res://world/clinic_world.gd"
const FLOOR = preload("res://assets/modular_architecture/FloorTile.glb")
const WALL = preload("res://assets/modular_architecture/WallSegment.glb")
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
			button.pressed.connect(func(): expand(cell))
			button.mouse_entered.connect(func():
				marker.position = Vector3(cell.x+.5,.04,cell.y+.5)
				marker.visible = allowed(cell))
			button.mouse_exited.connect(func(): marker.hide())
			grid.add_child(button)
	var back := Button.new()
	back.text = "撤销上一次扩建"
	back.pressed.connect(undo)
	stack.add_child(back)
	var close := Button.new()
	close.text = "返回第一人称（B）"
	close.pressed.connect(toggle_build)
	stack.add_child(close)
	panel.hide()

func refresh_ui() -> void:
	info.text = "诊所 %d m² · 已扩建 %d 格 · 建设用地 18 × 12 m" % [tiles.size(),history.size()]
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
	if not building: super._unhandled_input(event)

func _physics_process(delta: float) -> void:
	if not building and not game_paused: super._physics_process(delta)
