class_name ScrollingRiver
extends Parallax2D

# 河流滚动效果
# 通过移动子节点位置实现无缝循环滚动

@export var scroll_speed: float = 0.0  # 滚动速度（像素/秒）
@export var tile_size: Vector2 = Vector2(16, 16)    # 瓦片大小
@export var tile_count_x: int = 50                   # 瓦片数量（水平方向）

var _total_scroll := 0.0
var _tile_map: TileMapLayer


func _ready() -> void:
	# 获取子节点 TileMapLayer
	_tile_map = get_child(0) as TileMapLayer


func _process(delta: float) -> void:
	# 累加滚动偏移
	_total_scroll += scroll_speed * delta

	# 计算周期
	var cycle := tile_size.x * tile_count_x

	# 循环处理
	if _total_scroll >= cycle:
		_total_scroll -= cycle

	# 直接移动子节点位置实现滚动效果
	if _tile_map:
		_tile_map.position.x = -_total_scroll
