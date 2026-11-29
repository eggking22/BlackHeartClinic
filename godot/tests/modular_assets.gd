extends SceneTree
## Stage 1 import/seam/hinge acceptance fixture. No expansion or placement system.
var failures: Array[String]=[]
var checks: Array[String]=[]
var base: Node3D
var defs: Dictionary={}
var avatar: CharacterBody3D

func check(ok: bool,message: String) -> void:
	checks.append(("PASS " if ok else "FAIL ")+message)
	if not ok:failures.append(message)

func attach(asset: String,where: Vector3,with_collision: bool=true) -> Node3D:
	var node: Node3D=load("res://assets/modular_architecture/"+asset+".glb").instantiate()
	base.add_child(node)
	node.position=where
	if with_collision:
		for c in defs[asset].collision_boxes:
			var parent: Node3D=node
			if c.has("parent"):parent=node.find_child(c.parent,true,false)
			var body:=StaticBody3D.new()
			body.name=c.node+"_Physics"
			var p=c.center_blender
			body.position=Vector3(p[0],p[2],-p[1])
			parent.add_child(body)
			var shape:=BoxShape3D.new()
			var s=c.size_blender
			shape.size=Vector3(s[0],s[2],s[1])
			var col:=CollisionShape3D.new()
			col.shape=shape
			body.add_child(col)
	return node

func world_bounds(node: Node3D) -> AABB:
	var first:=true
	var result:=AABB()
	for ob in node.find_children("*","MeshInstance3D",true,false):
		var mesh:=ob as MeshInstance3D
		var box: AABB=mesh.global_transform*mesh.get_aabb()
		if first:result=box;first=false
		else:result=result.merge(box)
	return result

func travel(from: Vector3,velocity: Vector3,frames: int) -> Vector3:
	avatar.position=from
	await physics_frame
	for i in frames:
		avatar.velocity=velocity
		avatar.move_and_slide()
		await physics_frame
	return avatar.position

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	base=Node3D.new();root.add_child(base)
	var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/modular_architecture/architecture_manifest.json"))
	for entry in manifest.assets:defs[entry.name]=entry
	for entry in manifest.assets:
		var node:=attach(entry.name,Vector3(30,0,0),false)
		var d=entry.dimensions_m
		check(world_bounds(node).size.distance_to(Vector3(d[0],d[2],d[1]))<.001,entry.name+" dimensions survive GLB")
		for expected in entry.nodes:
			check(node.name==expected or node.find_child(expected,true,false)!=null,entry.name+" retains "+expected)
		node.free()
	# A 3 x 2 tile strip only, plus a threshold tile outside: import test fixture.
	for x in [-1,0,1]:
		for z in [.5,1.5]:attach("FloorTile",Vector3(x,0,z))
	attach("FloorTile",Vector3(0,0,-.5))
	var a:=attach("FloorTile",Vector3(8,0,0),false)
	var b:=attach("FloorTile",Vector3(9,0,0),false)
	check(abs(world_bounds(a).end.x-world_bounds(b).position.x)<.00001,"Adjacent tiles meet without gap/overlap")
	var wall:=attach("WallWithDoor",Vector3.ZERO)
	var frame:=attach("DoorFrame",Vector3.ZERO)
	var door:=attach("Door",Vector3.ZERO)
	check(abs(world_bounds(frame).size.x-2.36)<.001,"Frame outer width fits 2.36 m rough opening")
	# Two normal segments at an outside corner: filler seals the 0.15 m square.
	var wa:=attach("WallSegment",Vector3(7.5,0,0),false)
	var wb:=attach("WallSegment",Vector3(8,0,.5),false)
	wb.rotation.y=-PI/2
	var corner:=attach("WallCorner",Vector3(8,0,0),false)
	check(abs(world_bounds(wa).end.x-world_bounds(corner).position.x)<.001,"Convex corner joins first wall")
	check(abs(world_bounds(wb).position.z-world_bounds(corner).end.z)<.001,"Convex corner joins second wall")
	# Concave NE outside quadrant: trim both incident starts, then insert same corner.
	var ca:=attach("WallSegment_StartTrim",Vector3(12.5,0,0),false)
	var cb:=attach("WallSegment_EndTrim",Vector3(12,0,-.5),false)
	cb.rotation.y=-PI/2
	var cc:=attach("WallCorner",Vector3(12,0,0),false)
	check(abs(world_bounds(ca).position.x-world_bounds(cc).end.x)<.001,"Concave trimmed horizontal wall meets corner")
	check(abs(world_bounds(cb).end.z-world_bounds(cc).position.z)<.001,"Concave trimmed vertical wall meets corner")
	avatar=CharacterBody3D.new();base.add_child(avatar)
	var capsule:=CapsuleShape3D.new();capsule.radius=.25;capsule.height=2.4
	var shape:=CollisionShape3D.new();shape.shape=capsule;shape.position.y=1.2;avatar.add_child(shape)
	await physics_frame
	await physics_frame
	var p:Vector3=await travel(Vector3(0,.02,1.5),Vector3(0,-.1,-2),55)
	check(p.z>.15 and p.z<.35,"Closed double door blocks player")
	var lh:=door.find_child("Door_Hinge_Left",true,false) as Node3D
	var rh:=door.find_child("Door_Hinge_Right",true,false) as Node3D
	lh.rotation.y=deg_to_rad(-100);rh.rotation.y=deg_to_rad(100)
	p=await travel(Vector3(0,.02,1.5),Vector3(0,0,-2),65)
	check(p.z<-.45,"Open doorway passes 2.40 m capsule with moving leaf collisions")
	p=await travel(Vector3(0,.02,1.5),Vector3(2,-.1,0),30)
	check(p.x>.9 and abs(p.y)<.03,"Player crosses floor-tile seam without snagging")
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(0,2.52,1),Vector3(0,2.52,-1))
	var hit=base.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty(),"Frame header blocks above 2.50 m clear height")
	for line in checks:print(line)
	var report:=FileAccess.open("E:/BlackHeartClinic/Clinic_Project/Modular/Validation/godot_assets_qa.txt",FileAccess.WRITE)
	report.store_string("Godot "+Engine.get_version_info().string+"\n"+"\n".join(checks)+"\n")
	quit(0 if failures.is_empty() else 1)
