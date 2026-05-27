class_name SaveStone
extends Interactable

# 存档石

var activated := false

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var canvas_modulate: WorldCanvasModulate = $"../../CanvasModulate"




func _ready() -> void:
	add_to_group("save_stones")


func interact() -> void:
	super()
	set_activated(true, true)
	SoundManager.play_sfx("Save", 0)
	Game.save_game()


func set_activated(value: bool, animate_canvas: bool = false) -> void:
	activated = value
	if not is_node_ready():
		await ready
	if activated:
		animation_player.play("activated")
		# 读档/恢复时直接显示点亮后的最终帧，不重新播 2 秒动画
		animation_player.seek(animation_player.current_animation_length, true)
		_apply_canvas_color(Color.WHITE, animate_canvas)
	else:
		animation_player.play("ready")


func _apply_canvas_color(target: Color, animate: bool) -> void:
	if not canvas_modulate:
		return
	if animate:
		create_tween().tween_property(canvas_modulate, "color", target, 2.0)
	else:
		canvas_modulate.color = target


func to_dict() -> Dictionary:
	return {"activated": activated}


func from_dict(dict: Dictionary) -> void:
	# 画布颜色由 World.from_dict 统一恢复；此处只恢复存档石动画状态
	set_activated(dict.get("activated", false))
