extends "res://tests/room_stage1.gd"
## Modeling acceptance scene; independent of game/backend/save data.
var furniture_manifest: Dictionary
var models: Dictionary = {}
var preview_open := false

func _ready() -> void:
	super._ready()
	furniture_manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/clinic_furniture/furniture_manifest.json"))
	for asset in furniture_manifest.assets:
		var model: Node3D=load("res://assets/clinic_furniture/"+asset.name+".glb").instantiate()
		add_child(model)
		var p=asset.placement_blender.position
		model.position=Vector3(p[0],p[2],-p[1])
		model.rotation.y=asset.placement_blender.rotation_z
		models[asset.name]=model
		for entry in asset.collision_world_godot:
			var body:=StaticBody3D.new()
			body.name=entry.name+"_Collision"
			body.position=Vector3(entry.center[0],entry.center[1],entry.center[2])
			var shape:=BoxShape3D.new()
			shape.size=Vector3(entry.size[0],entry.size[1],entry.size[2])
			var col:=CollisionShape3D.new()
			col.shape=shape
			body.add_child(col)
			add_child(body)
	player.position=Vector3(1.4,.03,2.3)
	var help_label:=get_node("ReviewHUD/HelpLabel") as Label
	help_label.text=help_label.text.replace("STAGE 1 / EMPTY ROOM","CLINIC / FURNITURE REVIEW")
	var label:=Label.new()
	label.text="FURNITURE REVIEW | 1 cabinet doors | 2 desk drawers | 3 chair swivel\nArticulation preview only; collision envelopes remain in the closed pose."
	label.position=Vector2(20,130)
	get_node("ReviewHUD").add_child(label)

func node_named(model: String, name: String) -> Node3D:
	return models[model].find_child(name,true,false) as Node3D

func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_1:
			preview_open=not preview_open
			node_named("MedicineCabinet","MedicineCabinet_Hinge_Left").rotation.y=deg_to_rad(-100 if preview_open else 0)
			node_named("MedicineCabinet","MedicineCabinet_Hinge_Right").rotation.y=deg_to_rad(100 if preview_open else 0)
		if event.keycode==KEY_2:
			for side in ["Left","Right"]:
				for i in range(1,4):
					var drawer:=node_named("DoctorDesk","DoctorDesk_Drawer_"+side+"_"+str(i))
					drawer.position.z=.315 if drawer.position.z<.1 else .035
		if event.keycode==KEY_3:
			node_named("DoctorChair","DoctorChair_Swivel").rotate_y(PI/4)

func capture_preview() -> void:
	for i in 10:await get_tree().process_frame
	player.position=Vector3(2.1,.03,3.2)
	camera.look_at(Vector3(-.8,.7,0))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("E:/BlackHeartClinic/Clinic_Project/Previews/Godot_Furnished.png")
	get_tree().quit()

func run_checks() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for asset in furniture_manifest.assets:
		var model:Node3D=models[asset.name]
		check(model!=null,asset.name+" imported independently")
		for node_name in asset.nodes:
			check(model.name==node_name or model.find_child(node_name,true,false)!=null,"Preserved node: "+node_name)
	check(furniture_manifest.doctor_rear_clearance_m>=1.0,"Doctor-chair rear clearance >= 1 m")
	check(furniture_manifest.east_main_aisle_m>=1.2,"Main aisle >= 1.2 m")
	var p:Vector3=await travel(Vector3(-1.5,.02,2.3),Vector3(2,-.1,0),90)
	check(p.x>1.4,"Player walks behind doctor chair")
	p=await travel(Vector3(1.8,.02,-2.8),Vector3(0,-.1,3),110)
	check(p.z>2.5,"Player traverses east main aisle")
	p=await travel(Vector3(-3.8,.02,-.65),Vector3(-2,-.1,0),60)
	check(p.x> -4.34 and p.x< -4.2,"Cabinet collision stops player at interaction front")
	p=await travel(Vector3(1.4,.02,.5),Vector3(-2,-.1,0),60)
	check(p.x>.70 and p.x<.80,"Desk collision stops player")
	p=await travel(Vector3(.8,.02,1.4),Vector3(-2,-.1,0),60)
	check(p.x>.20 and p.x<.32,"Doctor chair collision stops player")
	p=await travel(Vector3(.8,.02,-.4),Vector3(-2,-.1,0),60)
	check(p.x>.15 and p.x<.24,"Patient chair collision stops player")
	var col:=player.get_child(0) as CollisionShape3D
	var capsule:=col.shape as CapsuleShape3D
	capsule.height=2.4
	col.position.y=1.2
	p=await travel(Vector3(door_x,.02,-3.1),Vector3(0,0,-2),50)
	check(p.z< -4.4,"New 2.50 m doorway passes a 2.40 m test capsule")
	capsule.height=1.75
	col.position.y=.875
	var hinge:=node_named("MedicineCabinet","MedicineCabinet_Hinge_Left")
	var pane:=node_named("MedicineCabinet","MedicineCabinet_Glass_Left")
	var old_transform:=pane.global_transform
	hinge.rotation.y=-PI/2
	check(not pane.global_transform.is_equal_approx(old_transform),"Cabinet glass follows independent hinge")
	hinge.rotation.y=0
	var drawer:=node_named("DoctorDesk","DoctorDesk_Drawer_Left_1")
	var tray:=node_named("DoctorDesk","DoctorDesk_DrawerMesh_Left_1")
	var old_origin:=tray.global_position
	drawer.position.z+=.28
	check(abs(tray.global_position.distance_to(old_origin)-.28)<.001,"Drawer geometry follows slide pivot")
	drawer.position.z-=.28
	var swivel:=node_named("DoctorChair","DoctorChair_Swivel")
	var seat:=node_named("DoctorChair","DoctorChair_SeatAnchor")
	old_transform=seat.global_transform
	swivel.rotate_y(PI/2)
	check(not seat.global_transform.is_equal_approx(old_transform),"Seat anchor follows swivel")
	swivel.rotation.y=0
	var failures:=0
	for line in results:
		print(line)
		if line.begins_with("FAIL"):failures+=1
	var f:=FileAccess.open("E:/BlackHeartClinic/Clinic_Project/Validation/furniture_godot_qa.txt",FileAccess.WRITE)
	f.store_string("Godot "+Engine.get_version_info().string+"\n"+"\n".join(results)+"\n")
	get_tree().quit(0 if failures==0 else 1)
