class_name RiverZone
extends Area2D

# 河流区域检测器
# 当玩家进入河流时，减少移动速度并禁止滑铲

signal player_entered_river
signal player_exited_river

var players_in_zone := []


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	set_collision_mask_value(2, true)
	
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		players_in_zone.append(body)
		player_entered_river.emit()
		body.enter_river()
		SoundManager.play_sfx("into_river", 1.5)  # 进入河流音效


func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		players_in_zone.erase(body)
		if players_in_zone.is_empty():
			player_exited_river.emit()
		body.exit_river()
		SoundManager.play_sfx("into_river", 1.5)  # 离开河流音效
