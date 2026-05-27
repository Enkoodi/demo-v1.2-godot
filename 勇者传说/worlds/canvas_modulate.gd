class_name WorldCanvasModulate
extends CanvasModulate


func to_dict() -> Dictionary:
	var c := color
	return {
		"r": c.r,
		"g": c.g,
		"b": c.b,
		"a": c.a,
	}


func from_dict(dict: Dictionary) -> void:
	if dict.is_empty():
		return
	color = Color(
		dict.get("r", color.r),
		dict.get("g", color.g),
		dict.get("b", color.b),
		dict.get("a", color.a),
	)
