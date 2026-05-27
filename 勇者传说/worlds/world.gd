class_name World
extends Node2D

@export var bgm: AudioStream

@onready var camera_2d: Camera2D = $Player/Camera2D
@onready var tile_map_layer: TileMapLayer = $TileMapLayer
@onready var player: Player = $Player
@onready var canvas_modulate: WorldCanvasModulate = $CanvasModulate


func _ready() -> void:
#	print("=== World 脚本正常运行 ===")
	
	if not camera_2d or not tile_map_layer:
#		print("错误：节点引用失败！")
		return
	
	var used = tile_map_layer.get_used_rect().grow(-1)
	var ts = tile_map_layer.tile_set.tile_size
	
	camera_2d.limit_left = used.position.x * ts.x
#	camera_2d.limit_top = used.position.y * ts.y
	camera_2d.limit_right = used.end.x * ts.x
	camera_2d.limit_bottom = used.end.y * ts.y
	
	camera_2d.make_current()        # ← 让这个相机生效
	camera_2d.reset_smoothing()
	
#	print("相机限制设置完成！边界：", used)
	
	if bgm:
		SoundManager.play_bgm(bgm)


func update_player(pos: Vector2, direction: Player.Direction) -> void:
	player.global_position = pos
	player.fall_from_y = pos.y
	player.direction = direction
	camera_2d.reset_smoothing()
	camera_2d.force_update_scroll()


func get_player() -> Player:
	return player


func to_dict() -> Dictionary:
	var enemies_alive := []
	for node in get_tree().get_nodes_in_group("enemies"):
		var path := get_path_to(node) as String
		enemies_alive.append(path)
	
	var save_stones := {}
	for node in get_tree().get_nodes_in_group("save_stones"):
		if node is SaveStone:
			var path := get_path_to(node) as String
			save_stones[path] = node.to_dict()
	
	var locked_mine_gates := {}
	for node in get_tree().get_nodes_in_group("locked_mine_gates"):
		if node is LockedMineGate:
			var gate_path := get_path_to(node) as String
			locked_mine_gates[gate_path] = node.to_dict()
	
	var treasure_chests := {}
	for node in get_tree().get_nodes_in_group("treasure_chests"):
		var chest_path := get_path_to(node) as String
		treasure_chests[chest_path] = node.to_dict()
	
	return {
		enemies_alive = enemies_alive,
		save_stones = save_stones,
		locked_mine_gates = locked_mine_gates,
		treasure_chests = treasure_chests,
		canvas_modulate = canvas_modulate.to_dict(),
	}

func from_dict(dict: Dictionary) -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		var path := get_path_to(node) as String
		if path not in dict.get("enemies_alive", []):
			node.queue_free()
	
	if canvas_modulate and dict.has("canvas_modulate"):
		canvas_modulate.from_dict(dict.canvas_modulate)
	
	for node in get_tree().get_nodes_in_group("save_stones"):
		if node is SaveStone:
			var path := get_path_to(node) as String
			var stone_data: Dictionary = dict.get("save_stones", {}).get(path, {})
			node.from_dict(stone_data)
	
	for node in get_tree().get_nodes_in_group("locked_mine_gates"):
		if node is LockedMineGate:
			var gate_path := get_path_to(node) as String
			var gate_data: Dictionary = dict.get("locked_mine_gates", {}).get(gate_path, {})
			node.from_dict(gate_data)
	
	for node in get_tree().get_nodes_in_group("treasure_chests"):
		var chest_path := get_path_to(node) as String
		var chest_data: Dictionary = dict.get("treasure_chests", {}).get(chest_path, {})
		node.from_dict(chest_data)
			
