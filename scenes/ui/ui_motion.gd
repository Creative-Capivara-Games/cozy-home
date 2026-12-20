extends RefCounted


static func is_reduced() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	return OS.has_feature("web") and JavaScriptBridge.eval(
		"window.matchMedia('(prefers-reduced-motion: reduce)').matches", true
	) == true
