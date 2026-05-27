class_name Enemy       # 给这个类注册一个全局名字叫 Enemy，这样其他脚本就能通过 "is Enemy" 来识别它
extends CharacterBody2D # 继承自 Godot 的 2D 角色物理身体，自带速度（velocity）和移动方法

# 定义一个方向枚举：向左映射为 -1，向右映射为 1
enum Direction {
	LEFT = -1,
	RIGHT = +1,
}

signal died # 定义一个自定义信号：当敌人死亡时向外广播，可以通知关卡管理器或掉落系统

# @export 表示将变量暴露在 Godot 的属性面板中，方便在编辑器里直接修改
@export var direction := Direction.LEFT:
	set(v): # 这是一个 Setter（设置器），每当代码中修改 direction 的值时，会自动触发下面的逻辑
		direction = v
		if not is_node_ready(): # 如果节点还没有完全准备好（比如刚进入场景的一瞬间）
			await ready         # 就挂起等待，直到 ready 信号触发（防止找不到下面的 graphics 节点而报错）
		# 核心：通过修改缩放的 X 轴来实现图片的左右镜像翻转
		# 如果 direction 是 LEFT(-1)，-direction 就是 1（正常朝向）；如果是 RIGHT(1)，-direction 就是 -1（水平镜像）
		graphics.scale.x = - direction

@export var max_speed: float = 180 # 敌人的最大移动速度
@export var acceleration = 2000    # 移动的加速度（数值越大，起步和刹车越快）
@export var heal_on_kill: int = 0  # 被玩家击败后为玩家恢复的生命值（0 表示不回血）

@export_group("掉落物品")
@export var drop_scene: PackedScene # 死亡时实例化的掉落物场景（如 gold_drop.tscn）
@export_range(0.0, 1.0) var drop_chance := 1.0 # 掉落概率，1.0 为必定掉落

# 从项目全局设置（Project Settings）中获取默认的重力大小
var default_gravity := ProjectSettings.get("physics/2d/default_gravity") as float 

# 获取子节点的引用，以便后续控制它们
@onready var graphics: Node2D = $Graphics             # 视觉图形父节点（包含各种 Sprite）
@onready var animation_player: AnimationPlayer = $AnimationPlayer # 动画播放器节点
@onready var state_machine: StateMachine = $StateMachine # 状态机节点
@onready var stats: Stats = $Stats                     # 属性节点（通常里面存着生命值 health 等）


# 函数：处理移动的核心逻辑，供子类（具体敌人）调用
func move(speed: float, delta: float) -> void:
	# 使用 move_toward 让当前 X 轴速度平滑地向目标速度（方向 * 期望速度）靠拢，实现有惯性的加速/减速
	velocity.x = move_toward(velocity.x, direction * speed, acceleration * delta)
	
	# 应用重力：每帧给 Y 轴速度加上重力值（注意要乘以 delta 确保帧率同步）
	velocity.y += default_gravity * delta
	
	move_and_slide() # Godot 内置的物理移动函数，它会根据当前的 velocity 自动处理碰撞、滑行和爬坡
	
# 函数：处理死亡
func die() -> void:
	_spawn_drop()
	died.emit()   # 触发死亡信号，告诉所有监听这个信号的其他节点（比如 UI、关卡逻辑）
	if heal_on_kill > 0:
		Game.player_stats.health += heal_on_kill # Stats 会自动限制在 max_health 以内
	queue_free()  # 安全地将当前敌人节点从游戏场景中删除


func _spawn_drop() -> void:
	if drop_scene == null or drop_chance <= 0.0:
		return
	if randf() > drop_chance:
		return
	
	var drop := drop_scene.instantiate()
	if not drop is Node2D:
		drop.queue_free()
		return
	
	var parent := get_parent()
	if not parent:
		return
	
	parent.add_child(drop)
	var drop_node := drop as Node2D
	drop_node.global_position = global_position + Vector2(0, -6)
