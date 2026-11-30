extends Node3D
## Isolated acceptance scene. Does not touch main.tscn, backend, purchases or saves.
const ASSETS := "res://assets/neighborhood/"
const PLAYER_MODEL := preload("res://assets/characters/Male_Casual.glb")
const OUTPUT := "E:/BlackHeartClinic/Clinic_Project/Neighborhood/"
const WORLD_LAYER := 1
const PLAYER_LAYER := 2
const OPEN_ANGLE := 100.0
const WALK_SPEED := 2.4
const RUN_SPEED := 3.6
const SPAWN := Vector3(1.5, 0.04, 2.75)
# Source hinges sit at frame mid-depth. Mount leaves just behind the inner jamb
# so their full swept volume clears the frame, instead of rotating through it.
const HINGE_INSET := 0.105

var auto_qa := "--neighborhood-qa" in OS.get_cmdline_user_args() or "--neighborhood-input-qa" in OS.get_cmdline_user_args()
var preview := "--neighborhood-preview" in OS.get_cmdline_user_args()
var model: Node3D
var nodes: Dictionary = {}
var player: CharacterBody3D
var capsule: CapsuleShape3D
var player_shape: CollisionShape3D
var camera: Camera3D
var player_visual: Node3D
var player_animator: AnimationPlayer
var player_skeleton: Skeleton3D
var player_locked := false
var door_leaves: Array[Dictionary] = []
var door_angle := 0.0
var door_target := 0.0
var door_blocked := false
var status: Label
var prompt: Label
var toast_seconds := 0.0
var body_count := 0
var reset_count := 0
var clinic_data: Dictionary
var neighborhood_data: Dictionary
var pedestrian: Node3D
var world_environment: WorldEnvironment
var world_sun: DirectionalLight3D
var sky_material: ProceduralSkyMaterial

func read_json(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ASSETS + file))

func bv(p: Array) -> Vector3:
	return Vector3(float(p[0]), float(p[2]), -float(p[1]))

func bs(p: Array) -> Vector3:
	return Vector3(float(p[0]), float(p[2]), float(p[1]))

func named(original: String) -> Node3D:
	return nodes.get(original, nodes.get(original.validate_node_name())) as Node3D

func _ready() -> void:
	model = load(ASSETS + "Clinic_Neighborhood.glb").instantiate()
	add_child(model)
	for node in model.find_children("*", "Node3D", true, false):
		nodes[String(node.name)] = node
	nodes[String(model.name)] = model
	clinic_data = read_json("integration_manifest.json")
	neighborhood_data = read_json("neighborhood_manifest.json")
	_build_clinic_collision()
	_build_street_collision()
	_build_background_collision()
	_build_lighting()
	_build_player()
	_build_hud()
	if not auto_qa and not preview:
		pedestrian = load("res://tests/street_pedestrian.gd").new()
		pedestrian.scene = self
		add_child(pedestrian)
		if not get_meta("formal_hud", false):
			status.text += "\nN 重播路人路线   T 测试医生椅 / 患者椅 / 返回街道"
	if auto_qa:
		var runner: Node = load("res://tests/neighborhood_qa.gd").new()
		add_child(runner)
		runner.call_deferred("run_input_only" if "--neighborhood-input-qa" in OS.get_cmdline_user_args() else "run", self)
	elif preview:
		capture_previews.call_deferred()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func add_box(parent: Node3D, label: String, center: Vector3, size: Vector3, moving: bool = false) -> PhysicsBody3D:
	assert(parent != null, "Missing collider parent: " + label)
	var body: PhysicsBody3D
	if moving:
		body = AnimatableBody3D.new()
		(body as AnimatableBody3D).sync_to_physics = false
	else:
		body = StaticBody3D.new()
	body.name = label.validate_node_name()
	body.position = center
	body.collision_layer = WORLD_LAYER
	body.collision_mask = PLAYER_LAYER
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	body_count += 1
	return body

func _build_clinic_collision() -> void:
	for c in clinic_data.collisions:
		var parent := named(c.parent)
		assert(parent != null, "Missing imported node: " + str(c.parent))
		var moving := bool(c.dynamic)
		if moving:
			parent.position.z += HINGE_INSET
		var body := add_box(parent, c.name, bv(c.center_blender), bs(c.size_blender), moving)
		if moving:
			body.add_to_group("clinic_door")
			door_leaves.append({"hinge": parent, "body": body, "shape": body.get_child(0).shape,
				"center": bv(c.center_blender), "sign": -1.0 if "Left" in str(c.parent) else 1.0})
		elif str(c.parent) == "Clinic_DoorFrame":
			body.add_to_group("door_frame")
	assert(door_leaves.size() == 2)

func _build_street_collision() -> void:
	# Long flat primitives reduce physics objects and avoid artificial tile seams.
	add_box(self, "NearSidewalk", Vector3(0, -.075, -1.15), Vector3(60, .15, 2))
	add_box(self, "RoadSurface", Vector3(0, -.225, -5.15), Vector3(60, .15, 6))
	add_box(self, "FarSidewalk", Vector3(0, -.075, -9.15), Vector3(60, .15, 2))
	for z in [-2.075, -8.225]:
		add_box(self, "Curb", Vector3(0, -.07, z), Vector3(60, .16, .15))
	var prop_manifest := read_json("props_manifest.json")
	var defs: Dictionary = {}
	for a in prop_manifest.assets: defs[a.name] = a
	for item in prop_manifest.instances:
		for c in defs[item.asset].collision_boxes:
			add_box(named(item.node), "PropCollision", bv(c.center), bs(c.size))
	for shop in read_json("shops_manifest.json").assets:
		for c in shop.collision_boxes:
			var body := add_box(named(shop.name), "ClosedShop", bv(c.center), bs(c.size))
			body.add_to_group("closed_shop")
	# Bevel only the curb collision, so the 16 cm rise is walkable without jumping.
	# Visual curb stones remain intact; this narrow transition avoids a raised road.
	add_curb_transition("NearCurbTransition", -2.50, -.15, -2.15, .01)
	add_curb_transition("FarCurbTransition", -8.15, .01, -7.80, -.15)
	# Both sidewalks and the road are now accessible. End caps span the entire
	# street width and meet solid building fronts; there is no road-entry barrier.
	for x in [-30.0, 30.0]:
		var barrier := add_box(self, "StreetEnd", Vector3(x, 2, -5), Vector3(.10, 4, 11))
		barrier.add_to_group("activity_boundary")

func add_curb_transition(label: String, z0: float, y0: float, z1: float, y1: float) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = WORLD_LAYER
	body.collision_mask = PLAYER_LAYER
	var points := PackedVector3Array()
	for x in [-30.0, 30.0]:
		points.append(Vector3(x, -.30, z0))
		points.append(Vector3(x, y0, z0))
		points.append(Vector3(x, -.30, z1))
		points.append(Vector3(x, y1, z1))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	body_count += 1

func _build_background_collision() -> void:
	var prop_defs: Dictionary = {}
	for a in read_json("props_manifest.json").assets: prop_defs[a.name] = a
	var background_defs: Dictionary = {}
	for a in neighborhood_data.assets: background_defs[a.name] = a
	for item in neighborhood_data.instances:
		var root := named(item.node)
		assert(root != null, "Missing background root: " + str(item.node))
		var boxes: Array = []
		if item.asset == "ExistingTree":
			boxes = prop_defs.Tree.collision_boxes
		elif item.asset == "StreetTurnWest":
			# Western visual extension is mirrored geometry, not a negative-scale root.
			for c in background_defs.StreetTurnExtension.collision_boxes:
				boxes.append({"center": [-float(c.center[0]), c.center[1], c.center[2]], "size": c.size})
		else:
			# glTF extras are not guaranteed to become flat Godot node metadata.
			# Use the explicit authored asset manifest as the authoritative source.
			assert(background_defs.has(item.asset), "Missing background collision definition: " + str(item.asset))
			boxes = background_defs[item.asset].collision_boxes
		for c in boxes:
			add_box(root, "BackgroundCollision", bv(c.center), bs(c.size))

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "FirstPersonPlayer"
	player.collision_layer = PLAYER_LAYER
	player.collision_mask = WORLD_LAYER
	player.floor_snap_length = .22
	player.safe_margin = .001
	capsule = CapsuleShape3D.new()
	capsule.radius = .25
	capsule.height = 1.80
	player_shape = CollisionShape3D.new()
	player_shape.shape = capsule
	player_shape.position.y = .90
	player.add_child(player_shape)
	add_child(player)
	player.position = SPAWN
	# 主控使用与街道人物一致的低模人体。第一人称相机不放进头部网格，
	# 而是置于角色根节点前方，并忽略自身专用渲染层，避免看到模型内部。
	player_visual = PLAYER_MODEL.instantiate()
	player_visual.name = "PlayerBody"
	player_visual.scale = Vector3.ONE * .375
	# 源角色面向 +Z，而第一人称角色的前方是 -Z。
	player_visual.rotation.y = PI
	player.add_child(player_visual)
	for geometry in player_visual.find_children("*", "GeometryInstance3D", true, false):
		(geometry as GeometryInstance3D).layers = 1 << 3
	var players := player_visual.find_children("*", "AnimationPlayer", true, false)
	var skeletons := player_visual.find_children("*", "Skeleton3D", true, false)
	if not players.is_empty(): player_animator = players[0]
	if not skeletons.is_empty(): player_skeleton = skeletons[0]
	camera = Camera3D.new()
	camera.name = "FirstPersonCamera"
	camera.fov = 75
	camera.near = .06
	camera.far = 250
	camera.current = true
	camera.position = Vector3(0, 1.62, -.18)
	# 第四层只属于本地主控身体；保留身体用于坐姿和未来第三人称，
	# 但不让第一人称镜头渲染它。
	camera.cull_mask &= ~(1 << 3)
	player.add_child(camera)

func _build_lighting() -> void:
	var settings := read_json("sky_environment.json")
	sky_material = ProceduralSkyMaterial.new()
	var c: Array = settings.sky_top_color
	sky_material.sky_top_color = Color(c[0], c[1], c[2])
	c = settings.sky_horizon_color
	sky_material.sky_horizon_color = Color(c[0], c[1], c[2])
	c = settings.ground_bottom_color
	sky_material.ground_bottom_color = Color(c[0], c[1], c[2])
	c = settings.ground_horizon_color
	sky_material.ground_horizon_color = Color(c[0], c[1], c[2])
	sky_material.sky_curve = .2
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Compatibility renderer has limited HDR handling: use restrained warm fill
	# rather than stacking a bright sky and strong direct lights into clipped whites.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bcb8a6")
	env.ambient_light_energy = .38
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment = WorldEnvironment.new()
	world_environment.environment = env
	add_child(world_environment)
	world_sun = DirectionalLight3D.new()
	world_sun.name = "WarmAfternoonSun"
	world_sun.rotation_degrees = Vector3(-32, -28, 0)
	world_sun.light_color = Color("ffd3a0")
	world_sun.light_energy = .45
	world_sun.shadow_enabled = true
	world_sun.directional_shadow_max_distance = 100
	add_child(world_sun)
	for x in [-1.5, 1.5]:
		var light := SpotLight3D.new()
		light.name = "ClinicCeilingLight"
		light.position = Vector3(x, 3.85, 2)
		light.rotation.x = -PI / 2
		light.spot_range = 5.5
		light.spot_angle = 75
		light.spot_angle_attenuation = .5
		light.light_color = Color("fff0cf")
		light.light_energy = .65
		# Broad fixture fill stays unshadowed to avoid local shadow-map banding on
		# flat plaster in Compatibility; the sun still supplies exterior shadows.
		light.shadow_enabled = false
		add_child(light)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	set_daylight(9 * 60)

## 06:00 开始天亮，12:00 光照最强，18:00 后进入低饱和夜景。
func set_daylight(minute: int) -> void:
	if world_sun == null or world_environment == null: return
	var progress := clampf((float(minute) - 360.0) / 720.0, 0.0, 1.0)
	var daylight := sin(progress * PI)
	world_sun.light_energy = lerpf(.035, .62, daylight)
	world_sun.light_color = Color("6c7483").lerp(Color("ffe0ad"), daylight)
	world_sun.rotation_degrees = Vector3(-8.0 - daylight * 54.0, lerpf(75.0, -28.0, progress), 0)
	var env := world_environment.environment
	env.ambient_light_energy = lerpf(.10, .40, daylight)
	env.ambient_light_color = Color("596476").lerp(Color("c1b79e"), daylight)
	sky_material.sky_top_color = Color("45546b").lerp(Color("90b4cc"), daylight)
	sky_material.sky_horizon_color = Color("6d7180").lerp(Color("ddd2bc"), daylight)

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "ReviewHUD"
	add_child(canvas)
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(screen)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei"])
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(.06, .10, .085, .82)
	style.content_margin_left = 16; style.content_margin_right = 16
	style.content_margin_top = 10; style.content_margin_bottom = 10
	style.corner_radius_top_left = 6; style.corner_radius_bottom_right = 6
	panel.add_theme_stylebox_override("panel", style)
	screen.add_child(panel)
	status = Label.new()
	status.add_theme_font_override("font", font)
	status.add_theme_font_size_override("font_size", 18)
	status.text = "和平里 · 社区诊所\nWASD 移动   鼠标观察   E 开关门\nShift 快走   Space 跳跃   Esc 释放鼠标   R 返回诊室"
	panel.add_child(status)
	prompt = Label.new()
	prompt.add_theme_font_override("font", font)
	prompt.add_theme_font_size_override("font_size", 22)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.offset_top = -66; prompt.offset_bottom = -22
	screen.add_child(prompt)
	var crosshair := Label.new()
	crosshair.text = "·"
	crosshair.add_theme_font_size_override("font_size", 30)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position -= Vector2(5, 20)
	screen.add_child(crosshair)

func _unhandled_input(event: InputEvent) -> void:
	if auto_qa or preview: return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		if not player_locked and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and player.is_on_floor():
			player.velocity.y = 5.2
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Screen-space motion keeps sensitivity stable when the game window is resized.
		player.rotate_y(-event.screen_relative.x * .002)
		camera.rotation.x = clampf(camera.rotation.x - event.screen_relative.y * .002, -1.40, 1.40)
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_R: reset_player()
			KEY_E: request_door_interaction()
			KEY_N:
				if pedestrian: pedestrian.restart()
			KEY_T:
				if pedestrian: pedestrian.cycle_seat()

func reset_player() -> void:
	player_locked = false
	player_shape.set_deferred("disabled", false)
	player.position = SPAWN
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	camera.rotation = Vector3.ZERO

func door_in_focus() -> bool:
	var target := Vector3(1.5, 1.25, 0)
	var direction := target - camera.global_position
	if direction.length() > 2.65 or direction.normalized().dot(-camera.global_basis.z) < .65:
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, target, WORLD_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider.is_in_group("clinic_door") or hit.collider.is_in_group("door_frame")

func request_door_interaction() -> bool:
	if not door_in_focus(): return false
	door_target = 0.0 if door_target > 0.0 else OPEN_ANGLE
	return true

func leaf_transform(leaf: Dictionary, angle: float) -> Transform3D:
	var hinge: Node3D = leaf.hinge
	var local := Transform3D(Basis(Vector3.UP, deg_to_rad(angle * float(leaf.sign))), hinge.position)
	return hinge.get_parent_node_3d().global_transform * local * Transform3D(Basis.IDENTITY, leaf.center)

func door_pose_clear(angle: float, mask: int = PLAYER_LAYER, exclusions: Array[RID] = []) -> bool:
	for leaf in door_leaves:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = leaf.shape
		query.transform = leaf_transform(leaf, angle)
		query.collision_mask = mask
		query.margin = .001 if mask == WORLD_LAYER else .025
		query.exclude = exclusions
		if not get_world_3d().direct_space_state.intersect_shape(query, 8).is_empty(): return false
	return true

func apply_door_pose() -> void:
	for leaf in door_leaves:
		var hinge: Node3D = leaf.hinge
		hinge.rotation.y = deg_to_rad(door_angle * float(leaf.sign))

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player): return
	door_blocked = false
	if absf(door_target - door_angle) > .001:
		var proposed := move_toward(door_angle, door_target, 125 * delta)
		if door_pose_clear(proposed):
			door_angle = proposed
			apply_door_pose()
		else:
			door_blocked = true
	if auto_qa or preview: return
	if player_locked:
		player.velocity = Vector3.ZERO
		toast_seconds = maxf(0, toast_seconds - delta)
		return
	var motion := Vector3.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		motion = Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0,
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		motion = player.basis * motion.normalized() * (RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED)
	player.velocity.x = motion.x; player.velocity.z = motion.z
	player.velocity.y -= 9.8 * delta
	player.move_and_slide()
	if player.position.y < -3:
		reset_count += 1
		reset_player()
		show_hint("已返回诊室")
	for i in player.get_slide_collision_count():
		var body := player.get_slide_collision(i).get_collider() as Node
		if body and body.is_in_group("activity_boundary"):
			show_hint("已到街区边界，可沿道路及两侧人行道活动")
	toast_seconds = maxf(0, toast_seconds - delta)
	if door_blocked:
		prompt.text = "门前有人，请让开一点"
	elif toast_seconds <= 0:
		prompt.text = ("E  关门" if door_target > 0 else "E  开门") if door_in_focus() else ""

func show_hint(message: String) -> void:
	prompt.text = message
	toast_seconds = 1.4

func capture_previews() -> void:
	for i in 12: await get_tree().process_frame
	door_angle = 0.0; door_target = 0.0; apply_door_pose()
	camera.top_level = true
	var shots := [
		["Godot_Interior.png", Vector3(2.42, 1.65, .65), Vector3(-1.0, 1.25, 2.3)],
		["Godot_Door_To_Street.png", Vector3(1.5, 1.65, 1.8), Vector3(1.5, 1.65, -12)],
		["Godot_Sidewalk_East.png", Vector3(1.5, 1.65, -.75), Vector3(24, 1.75, -3.5)],
		["Godot_Clinic_Facade.png", Vector3(6, 3.0, -7), Vector3(0, 2.0, 0)],
		["Godot_East_End.png", Vector3(29, 1.65, -.85), Vector3(39, 2, -6)],
		["Godot_West_End.png", Vector3(-29, 1.65, -.85), Vector3(-39, 2, -6)],
		["Godot_Across_Street.png", Vector3(2, 1.65, -9.1), Vector3(1.5, 1.7, 0)],
		["Godot_Resident_Approach.png", Vector3(18, 1.65, -9.1), Vector3(18, 1.8, -12)],
	]
	for shot in shots:
		if shot[0] != "Godot_Interior.png":
			door_angle = OPEN_ANGLE; door_target = OPEN_ANGLE; apply_door_pose()
		camera.global_position = shot[1]
		camera.look_at(shot[2])
		for i in 12: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var error := get_viewport().get_texture().get_image().save_png(OUTPUT + "Previews/" + shot[0])
		assert(error == OK)
		print("PREVIEW_SAVED ", shot[0])
	get_tree().quit()
