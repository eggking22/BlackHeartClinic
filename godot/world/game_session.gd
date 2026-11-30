extends Node
## Authoritative game-session cache for the 3D world.  The backend owns
## economy, patients and consultations; this node only keeps the last complete
## LoadGame response so scene code never has to reconstruct it from UI state.

var api: Node
var game_id := ""
var loaded: Dictionary = {}

func configure(api_node: Node, id: String, snapshot: Dictionary = {}) -> void:
	api = api_node
	game_id = id
	if not snapshot.is_empty(): loaded = snapshot

func refresh() -> bool:
	if api == null or game_id.is_empty(): return false
	var result: Variant = await api.call_api("game", "loadgame", {"gameId":game_id})
	if not result is Dictionary: return false
	loaded = result
	return true

func state() -> Dictionary:
	var value: Variant = loaded.get("state", {})
	return value if value is Dictionary else {}

func active_consultation() -> Dictionary:
	for snapshot in loaded.get("consultationSnapshots", []):
		if not snapshot is Dictionary: continue
		if bool(snapshot.get("active", false)): return snapshot
	return {}

func patient(patient_id: String) -> Dictionary:
	for record in loaded.get("patients", []):
		if record is Dictionary and str(record.get("id", "")) == patient_id: return record
	return {}

func consultation_snapshot(consultation_id: String) -> Dictionary:
	for snapshot in loaded.get("consultationSnapshots", []):
		if snapshot is Dictionary and str(snapshot.get("consultation", {}).get("id", "")) == consultation_id:
			return snapshot
	return {}

func patient_visit_ended(patient_id: String) -> bool:
	var ended := false
	for snapshot in loaded.get("consultationSnapshots", []):
		if not snapshot is Dictionary: continue
		if str(snapshot.get("consultation", {}).get("patientId", "")) != patient_id: continue
		if bool(snapshot.get("active", false)): return false
		if snapshot.has("active"): ended = true
	return ended

func active_medical_dispute() -> Dictionary:
	for event in loaded.get("events", []):
		if event is Dictionary and str(event.get("eventType", "")) == "MedicalDispute" and not bool(event.get("resolved", false)):
			return event
	return {}
