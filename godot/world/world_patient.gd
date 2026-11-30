extends Node3D
## A lightweight visual patient. It deliberately has no body collider so a queue
## never blocks the first-person player in the narrow entrance area.
const MODEL := preload("res://assets/characters/Male_Casual.glb")
const SPEED := 1.25

var world
var patient_id := ""
var patient_name := ""
var stage := "queue"
var visual: Node3D
var animator: AnimationPlayer
var skeleton: Skeleton3D
var arrived := false

func setup(owner, data: Dictionary) -> void:
	world = owner
	patient_id = str(data.get("id", "patient-local"))
	patient_name = str(data.get("name", "居民"))
	stage = str(data.get("stage", "queue"))

func _ready() -> void:
	visual = MODEL.instantiate()
	add_child(visual)
	visual.scale = Vector3.ONE * .375
	var players := visual.find_children("*", "AnimationPlayer", true, false)
	var skeletons := visual.find_children("*", "Skeleton3D", true, false)
	if not players.is_empty():
		animator = players[0]
		for clip in ["Man_Walk", "Man_Idle"]:
			if animator.has_animation(clip): animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if not skeletons.is_empty(): skeleton = skeletons[0]
	if stage == "seated":
		call_deferred("sit")
	else:
		play_walk()

func play_walk() -> void:
	if animator and animator.has_animation("Man_Walk"): animator.play("Man_Walk")

func wait_at(position_target: Vector3) -> void:
	stage = "queue"
	arrived = false
	global_position = position_target
	play_walk()

func begin_visit() -> void:
	stage = "walking"
	arrived = false
	play_walk()

func _process(delta: float) -> void:
	if world == null or world.game_paused: return
	if stage == "queue" or stage == "seated": return
	if stage == "walking":
		if move_to(world.patient_door_point(), delta):
			world.open_door_for_patient()
			stage = "entering"
	elif stage == "entering":
		world.open_door_for_patient()
		if move_to(world.patient_chair_point(), delta): sit()
	elif stage == "leaving":
		if move_to(world.patient_exit_point(), delta): queue_free()

func move_to(target: Vector3, delta: float) -> bool:
	var flat_target := Vector3(target.x, global_position.y, target.z)
	var delta_position := flat_target - global_position
	if delta_position.length() < .06:
		global_position = flat_target
		return true
	var direction := delta_position.normalized()
	global_position += direction * SPEED * delta
	rotation.y = atan2(direction.x, direction.z)
	return false

func sit() -> void:
	stage = "seated"
	var anchor: Node3D = world.patient_seat_anchor()
	if anchor == null:
		world.patient_seated(self)
		return
	global_position = anchor.global_position
	rotation.y = anchor.global_rotation.y
	if animator and animator.has_animation("Man_SeatedPatient"):
		animator.play("Man_SeatedPatient")
		animator.seek(1.0, true)
		animator.pause()
	if skeleton:
		skeleton.force_update_all_bone_transforms()
		var hip := skeleton.find_bone("Hips")
		if hip >= 0:
			var world_hip := skeleton.to_global(skeleton.get_bone_global_pose(hip).origin)
			global_position += anchor.global_position + Vector3.UP * .07 - world_hip
	world.patient_seated(self)

func leave() -> void:
	stage = "leaving"
	play_walk()
