extends SceneTree
func _initialize() -> void:
	for asset in ["MedicineCabinet","DoctorDesk","DoctorChair","PatientChair"]:
		var scene=load("res://assets/clinic_furniture/"+asset+".glb").instantiate()
		root.add_child(scene)
		scene.print_tree_pretty()
	quit()
