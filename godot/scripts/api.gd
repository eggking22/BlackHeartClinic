extends Node
## The existing Scala service remains authoritative during migration.
var base_url: String = "http://127.0.0.1:18080"
var last_error: String = ""

func call_api(service: String, method: String, body: Dictionary = {}) -> Variant:
	last_error = ""
	var request := HTTPRequest.new()
	request.timeout = 60.0
	add_child(request)
	var error := request.request(base_url + "/api/messages/" + service + "/requests/" + method.to_lower() + "api", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if error != OK:
		last_error = "无法发送请求（%s）" % error
		request.queue_free()
		return null
	var result: Array = await request.request_completed
	request.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		last_error = "无法连接后端，或请求超时。请启动服务后重试；已提交的操作请先刷新存档确认结果。"
		return null
	var payload: Variant = JSON.parse_string(result[3].get_string_from_utf8())
	if result[1] < 200 or result[1] >= 300:
		last_error = str(payload.get("error", "请求失败 HTTP %s" % result[1])) if payload is Dictionary else "请求失败 HTTP %s" % result[1]
		return null
	return payload
