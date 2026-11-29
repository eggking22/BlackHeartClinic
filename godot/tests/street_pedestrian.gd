extends Node3D
## Single ambient actor. Route is independent of the player's activity limits.
const MODEL = preload("res://assets/characters/Male_Casual.glb")
const SPEED := 1.25
var visual: Node3D
var animator: AnimationPlayer
var skeleton: Skeleton3D
var route := Curve3D.new()
var distance := 0.0
var mode := "walk"
var delay := 0.0
var seat: Node3D
var scene: Node3D
var seat_index := -1

func _ready() -> void:
	visual = MODEL.instantiate()
	add_child(visual)
	visual.scale = Vector3.ONE * .375
	animator = visual.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = visual.find_children("*", "Skeleton3D", true, false)[0]
	for clip in ["Man_Walk", "Man_Idle"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# Polyline samples round both bends without overshooting the sidewalk.
	route.add_point(Vector3(-40, 0, -18))
	route.add_point(Vector3(-40, 0, -1.5))
	for i in range(1, 13):
		var angle := PI - i * PI / 24.0
		route.add_point(Vector3(-39.25 + .75 * cos(angle), 0, -1.5 + .75 * sin(angle)))
	route.add_point(Vector3(39.25, 0, -.75))
	for i in range(1, 13):
		var angle := PI / 2.0 - i * PI / 24.0
		route.add_point(Vector3(39.25 + .75 * cos(angle), 0, -1.5 + .75 * sin(angle)))
	route.add_point(Vector3(40, 0, -22.5))
	route.add_point(Vector3(39.5, 0, -23))
	route.add_point(Vector3(33.4, 0, -23))
	route.add_point(Vector3(32, 0, -22.7))
	route.add_point(Vector3(32, 0, -20))
	restart()

func restart() -> void:
	mode = "walk"
	distance = 15.0
	visible = true
	animator.play("Man_Walk")
	update_route()

func update_route() -> void:
	position = route.sample_baked(distance)
	var direction := route.sample_baked(minf(distance + .03, route.get_baked_length())) - route.sample_baked(maxf(0, distance - .03))
	# Source character faces Blender -Y, which imports as Godot +Z.
	rotation.y = atan2(direction.x, direction.z)

func _process(delta: float) -> void:
	if mode == "walk":
		distance = minf(distance + SPEED * delta, route.get_baked_length())
		update_route()
		if distance >= route.get_baked_length():
			visible = false
			mode = "away"
			delay = 8.0
	elif mode == "away":
		delay -= delta
		if delay <= 0: restart()

func sit_on(anchor: Node3D) -> void:
	seat = anchor
	mode = "seated"
	visible = true
	rotation.y = anchor.global_rotation.y
	position = anchor.global_position
	animator.play("Man_SeatedDoctor" if "Doctor" in str(anchor.name) else "Man_SeatedPatient")
	animator.seek(1.0, true)
	animator.pause()
	# Position the rig's pelvis at the authored seat anchor.
	skeleton.force_update_all_bone_transforms()
	var hip := skeleton.find_bone("Hips")
	var world_hip := skeleton.to_global(skeleton.get_bone_global_pose(hip).origin)
	global_position += anchor.global_position + Vector3.UP * .07 - world_hip

func cycle_seat() -> void:
	seat_index = (seat_index + 1) % 3
	if seat_index == 2:
		restart()
		return
	var key := "DoctorChair_SeatAnchor" if seat_index == 0 else "PatientChair_SeatAnchor"
	for node in scene.model.find_children("*", "Node3D", true, false):
		if key in str(node.name):
			sit_on(node)
			return
