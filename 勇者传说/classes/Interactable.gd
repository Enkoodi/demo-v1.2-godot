class_name Interactable # 将这个类注册为全局类，名字叫 Interactable（可交互物）。任何想被玩家“按键互动”的东西都可以继承它
extends Area2D          # 继承自 Area2D，利用区域检测来判断玩家是否走到了跟前

signal interacted # 定义一个信号：当交互真正发生（玩家按了键）时发出，用来通知具体的物品


# _init() 构造函数：在节点进入场景树前，最先进行代码层面的初始化配置
func _init() -> void:
	# 先把默认的碰撞层（Layer）和遮罩（Mask）全部清空（设为 0）
	collision_layer = 0
	collision_mask = 0
	# 强制将物理遮罩（Collision Mask）的第 2 个通道设为 true。
	# 这意味着这个交互区域只对处于第 2 层的物理对象（通常就是玩家 Player）产生反应，无视怪物或子弹
	set_collision_mask_value(2, true)
	
	# 将 Godot 内置的物理身体进入/离开信号，连接到我们下面自己写的函数上
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	
# 虚函数：供玩家（Player）脚本调用。当玩家站在物品前并按下了交互键（如 E 键）时，玩家会调用这个方法
func interact() -> void:
#	print("[Interact] %s" % name) # 在控制台打印交互日志（例如：[Interact] TreasureChest）
	interacted.emit()             # 触发交互信号。具体挂载了此脚本的物品（如门）监听到这个信号后就会开门
	
	
# 回调函数：当有物理身体（限定为 Player 类型）走进交互范围时触发
func _on_body_entered(player: Player) -> void:
	# 主动向走进来的玩家“递名片”，把自己（self）注册到玩家的“可交互物品列表”中
	player.register_interactable(self)

# 回调函数：当玩家转身走开，离开交互范围时触发
func _on_body_exited(player: Player) -> void:
	# 告诉玩家：“我已经离你太远了”，从玩家的“可交互物品列表”中把自己注销掉
	player.unregister_interactable(self)
