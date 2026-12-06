extends RefCounted

const BRIDGE := "res://scripts/services/indexeddb_save.js"
const BRIDGE_BINDING := "globalThis.cozyHomeSaveBridge"

class Request extends RefCounted:
	signal replied(result: Dictionary)
	var callback: JavaScriptObject

	func receive(args: Array) -> void:
		var parsed: Variant = JSON.parse_string(args[0]) if args.size() == 1 else null
		replied.emit(parsed if parsed is Dictionary else {})


var _bridge: JavaScriptObject


func _init() -> void:
	if FileAccess.file_exists(BRIDGE):
		# eval returns primitive values. Keep the object through the engine's JS handle.
		JavaScriptBridge.eval(BRIDGE_BINDING + " = " + FileAccess.get_file_as_string(BRIDGE), true)
		_bridge = JavaScriptBridge.get_interface("cozyHomeSaveBridge")
		JavaScriptBridge.eval("delete " + BRIDGE_BINDING, true)


func read() -> Variant:
	if _bridge == null:
		return null
	var request := Request.new()
	request.callback = JavaScriptBridge.create_callback(request.receive)
	_bridge.read(request.callback)
	var result: Dictionary = await request.replied
	request.callback = null
	return result.get("slots")


func commit(expected: Dictionary, next: Dictionary) -> Error:
	if _bridge == null:
		return ERR_UNAVAILABLE
	var request := Request.new()
	request.callback = JavaScriptBridge.create_callback(request.receive)
	_bridge.commit(JSON.stringify(expected), JSON.stringify(next), request.callback)
	var result: Dictionary = await request.replied
	request.callback = null
	match result.get("code"):
		"ok":
			return OK
		"conflict":
			return ERR_BUSY
		_:
			return ERR_UNAVAILABLE
