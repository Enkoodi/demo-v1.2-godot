class_name LockedMineGate
extends Interactable

@export_file("*.tscn") var path: String
@export var entry_point: String

@onready var locked_visual: Sprite2D = $LockedVisual
@onready var unlocked_visual: Sprite2D = $UnlockedVisual

var is_opened := false


func _ready() -> void:
	add_to_group("locked_mine_gates")
	Game.key_changed.connect(_on_key_changed)
	set_opened(is_opened, false)


func wants_interaction() -> bool:
	return is_opened or Game.has_key


func _on_body_entered(player: Player) -> void:
	if wants_interaction():
		player.register_interactable(self)


func _on_body_exited(player: Player) -> void:
	player.unregister_interactable(self)


func _on_key_changed(_has_key: bool) -> void:
	if is_opened or not is_inside_tree():
		return
	for body in get_overlapping_bodies():
		if body is Player:
			if wants_interaction():
				body.register_interactable(self)
			else:
				body.unregister_interactable(self)


func interact() -> void:
	if is_opened:
		super()
		Game.change_scene(path, {entry_point = entry_point})
		return
	if not Game.has_key:
		return
	
	super()
	Game.has_key = false
	set_opened(true, true)
	Game.change_scene(path, {entry_point = entry_point, save_after = true})


func set_opened(value: bool, _animate := false) -> void:
	is_opened = value
	locked_visual.visible = not is_opened
	unlocked_visual.visible = is_opened


func to_dict() -> Dictionary:
	return {"opened": is_opened}


func from_dict(dict: Dictionary) -> void:
	set_opened(dict.get("opened", false), false)
