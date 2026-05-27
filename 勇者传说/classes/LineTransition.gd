class_name LineTransition
extends Area2D

# 区域触发传送器
# 当玩家进入指定矩形区域时，自动触发场景切换

@export_file("*.tscn") var path: String
@export var entry_point: String

@export var region_position: Vector2  # 区域中心位置
@export var region_size: Vector2    # 区域大小

var triggered := false  # 防止重复触发

func _ready() -> void:
	# 设置碰撞层和遮罩（始终设置）
	collision_layer = 0
	collision_mask = 0
	set_collision_mask_value(2, true)
	
	# 如果没有预创建的碰撞形状，则动态创建
	if get_child_count() == 0:
		var shape := RectangleShape2D.new()
		shape.size = region_size
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = region_position
		add_child(collision)
	
	# 连接玩家进入信号
	body_entered.connect(_on_body_entered)


func _on_body_entered(player: Player) -> void:
	if player is Player and not triggered:
		triggered = true
		trigger(player)


func trigger(player: Player) -> void:
	# 触发场景切换
	Game.change_scene(path, {entry_point = entry_point})
