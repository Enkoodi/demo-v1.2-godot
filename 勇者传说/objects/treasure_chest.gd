extends Node2D

# 宝箱脚本
# 受到玩家攻击后打开，爆出金币

@export var coin_count: int = 5

@onready var tile_map: TileMap = $TileMap
@onready var locked: TileMapLayer = $TileMap/locked
@onready var opened: TileMapLayer = $TileMap/opened

var is_opened := false


func _ready() -> void:
	add_to_group("treasure_chests")
	locked.visible = true
	opened.visible = false


func _on_hurtbox_hurt(_hitbox: Hitbox) -> void:
	if is_opened:
		return
	
	is_opened = true
	locked.visible = false
	opened.visible = true
	
	# 爆出金币
	spawn_coins()


func spawn_coins() -> void:
	call_deferred("_spawn_coins_deferred")


func _spawn_coins_deferred() -> void:
	for i in range(coin_count):
		var coin: ItemDrop = preload("res://gold_drop.tscn").instantiate()
		coin.global_position = global_position + Vector2(randf_range(-10, 10), -10)
		get_parent().add_child(coin)


func to_dict() -> Dictionary:
	return {"opened": is_opened}


func from_dict(dict: Dictionary) -> void:
	is_opened = dict.get("opened", false)
	if is_opened:
		locked.visible = false
		opened.visible = true
