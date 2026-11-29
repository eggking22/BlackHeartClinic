extends SceneTree
## Asset-independent checks only. Does not certify animation or seated fitting.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://tests/clinic_neighborhood.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	scene.pedestrian.set_process(false)
	var route: PackedVector3Array = scene.pedestrian.route.get_baked_points()
	var misses := 0
	var obstructions := 0
	var samples := 0
	var ignored: Array[RID] = []
	for barrier in get_nodes_in_group("activity_boundary"):
		ignored.append(barrier.get_rid())
	var shape := CapsuleShape3D.new()
	shape.radius = .25
	shape.height = 1.8
	for segment in range(route.size() - 1):
		var steps := ceili(route[segment].distance_to(route[segment + 1]) / .2)
		for step in range(steps + 1):
			var p: Vector3 = route[segment].lerp(route[segment + 1], float(step) / steps)
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * .4, p - Vector3.UP * .5, 1)
			ray.exclude = ignored
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y) > .04:
				misses += 1
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = shape
			query.transform.origin = p + Vector3.UP * .93
			query.collision_mask = 1
			query.exclude = ignored
			if not space.intersect_shape(query, 1).is_empty():
				obstructions += 1
				if obstructions < 6: print("OBSTRUCTION ", p)
			samples += 1
	var lines := "Route samples=%d ground_misses=%d obstructions=%d\n" % [samples, misses, obstructions]
	for key in ["DoctorChair_SeatAnchor", "PatientChair_SeatAnchor"]:
		var found := false
		for node in scene.model.find_children("*", "Node3D", true, false):
			if key in str(node.name):
				lines += "%s world=%s\n" % [node.name, node.global_position]
				found = true
		if not found: lines += key + " MISSING\n"
	lines += "Route geometry only. See qa.txt for animation and chair checks.\n"
	print(lines)
	var report := FileAccess.open("E:/BlackHeartClinic/Clinic_Project/Characters/Quaternius/route_probe.txt", FileAccess.WRITE)
	report.store_string(lines)
	quit(0 if misses == 0 and obstructions == 0 else 1)
