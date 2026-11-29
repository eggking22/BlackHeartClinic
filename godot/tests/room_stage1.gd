extends Node3D
## Isolated, backend-free room acceptance scene. North = -Z.
var player: CharacterBody3D
var camera: Camera3D
var room: Node3D
var auto_test := "--room-qa" in OS.get_cmdline_user_args()
var results: Array[String] = []
var room_size := Vector3(10,4,8)
var door_x := 3.55
var door_width := 2.2

func _ready() -> void:
	room = load("res://assets/room_stage1/Room.glb").instantiate()
	add_child(room)
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/room_stage1/room_manifest.json"))
	room_size = Vector3(manifest.interior_m[0],manifest.interior_m[2],manifest.interior_m[1])
	door_x = manifest.door_center_blender[0]
	door_width = manifest.rough_door_opening_m[0]
	for item in manifest.collision_boxes:
		var body := StaticBody3D.new()
		body.name = item.name + "_Collision"
		body.position = Vector3(item.center[0], item.center[1], item.center[2])
		var shape := BoxShape3D.new()
		shape.size = Vector3(item.size[0], item.size[1], item.size[2])
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("a6b5bd")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("fff0d9")
	world.environment.ambient_light_energy = 0.65
	add_child(world)
	var light := OmniLight3D.new()
	light.position = Vector3(0,room_size.y-.6,0)
	light.omni_range = 14
	light.light_energy = 1.0
	add_child(light)
	player = CharacterBody3D.new()
	player.name = "QA_Player"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.75
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.875
	player.add_child(collider)
	add_child(player)
	player.position = Vector3(0,0.03,1.15)
	camera = Camera3D.new()
	camera.position.y = 1.65
	camera.fov = 75
	player.add_child(camera)
	camera.current = true
	var canvas := CanvasLayer.new()
	canvas.name="ReviewHUD"
	var label := Label.new()
	label.name="HelpLabel"
	label.text = ("STAGE 1 / EMPTY ROOM   |   %s x %s x %s m\n" % [room_size.x,room_size.z,room_size.y])+"WASD move   Mouse look   Esc release   Click capture\nC ceiling visibility   R reset   North door: right side\nPlayer diameter 0.50 m / eye height 1.65 m"
	label.position = Vector2(20,20)
	canvas.add_child(label)
	add_child(canvas)
	if auto_test:
		run_checks()
	elif "--room-preview" in OS.get_cmdline_user_args():
		capture_preview()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func capture_preview() -> void:
	player.position = Vector3(0.2,0.03,room_size.z/2-.55)
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("E:/BlackHeartClinic/Clinic_Project/Previews/Godot_FirstPerson.png")
	get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if auto_test: return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * 0.002)
		camera.rotation.x = clamp(camera.rotation.x-event.relative.y*0.002,-1.4,1.4)
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.keycode == KEY_R: player.position = Vector3(0,.03,1.15)
		if event.keycode == KEY_C:
			var ceiling = room.find_child("Room_Ceiling",true,false)
			ceiling.visible = not ceiling.visible

func _physics_process(delta: float) -> void:
	if auto_test: return
	var motion := Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	motion = player.basis * motion.normalized() * 2.2
	player.velocity.x=motion.x
	player.velocity.z=motion.z
	player.velocity.y-=9.8*delta
	player.move_and_slide()
	if player.position.y < -2: player.position=Vector3(door_x,.03,-room_size.z/2+.8)

func check(value: bool, message: String) -> void:
	results.append(("PASS " if value else "FAIL ")+message)
	if not value: push_error(message)

func travel(start: Vector3, motion: Vector3, frames: int) -> Vector3:
	player.position=start
	player.velocity=Vector3.ZERO
	await get_tree().physics_frame
	for i in frames:
		player.velocity=motion
		player.move_and_slide()
		await get_tree().physics_frame
	return player.position

func run_checks() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(room.find_child("Room_Ceiling",true,false)!=null,"Independent ceiling survives GLB import")
	var p: Vector3 = await travel(Vector3(0,.02,0),Vector3(0,-2,0),30)
	check(abs(p.y)<.03,"Player rests on floor at y=0")
	var hx := room_size.x/2
	var hz := room_size.z/2
	p = await travel(Vector3(hx-1,.02,0),Vector3(4,-.1,0),45)
	check(abs(p.x-(hx-.25))<.04,"East wall blocks player")
	p = await travel(Vector3(-hx+1,.02,0),Vector3(-4,-.1,0),45)
	check(abs(p.x-(-hx+.25))<.04,"West wall blocks player")
	p = await travel(Vector3(0,.02,hz-1),Vector3(0,-.1,4),45)
	check(abs(p.z-(hz-.25))<.04,"South wall blocks player")
	p = await travel(Vector3(0,.02,-hz+1),Vector3(0,-.1,-4),45)
	check(abs(p.z-(-hz+.25))<.04,"North solid wall blocks player")
	p = await travel(Vector3(door_x,.02,-hz+.9),Vector3(0,0,-2),50)
	check(p.z < -hz-.4,"0.50 m player capsule passes through north-right doorway")
	for side in [-1.0,1.0]:
		p = await travel(Vector3(door_x+side*(door_width/2-.35),.02,-hz+.9),Vector3(0,0,-2),50)
		check(p.z < -hz-.4,"Widened doorway side %s passes player capsule" % side)
	p = await travel(Vector3(0,.02,0),Vector3(0,4,0),75)
	check(abs(p.y-(room_size.y-1.75))<.04,"Ceiling collision limits capsule height")
	# Future footprints only. Desk z=.35; doctor chair z=1.0, depth .65.
	check(hz-.024-(1.0+.325)>=1.0,"Reserved doctor-chair rear clearance >= 1.0 m")
	# Desk centered x=-.3, width 1.6 -> right edge .5.
	check(hx-.024-.5>=1.2,"Reserved main aisle >= 1.2 m")
	var failures := 0
	for line in results:
		print(line)
		if line.begins_with("FAIL"): failures+=1
	var file := FileAccess.open("E:/BlackHeartClinic/Clinic_Project/Validation/godot_qa.txt",FileAccess.WRITE)
	file.store_string("Godot "+Engine.get_version_info().string+"\n"+"\n".join(results)+"\n")
	get_tree().quit(0 if failures==0 else 1)
