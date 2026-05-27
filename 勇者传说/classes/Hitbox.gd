class_name Hitbox 
extends Area2D    # 继承自 Area2D（2D区域），用来检测物理物体的重叠和碰撞

#攻击箱


# 定义一个自定义信号：当成功打到东西时发出
signal hit(hurtbox) 

# _init() 是 Godot 节点的构造函数，在节点刚被创建、还没进入场景树时就会最先执行
func _init() -> void:
	# 将 Godot 内置的信号 area_entered（当有另一个 Area2D 进入我的范围时触发）
	# 连接到下面写的 _on_area_entered 函数上
	area_entered.connect(_on_area_entered)


# 回调函数：当有另一个 Area2D 撞进来时自动触发
# 这里使用了类型提示 (hurtbox : Hurtbox)，限定了只有当对方是 Hurtbox（受伤判定区）类时才处理
func _on_area_entered(hurtbox : Hurtbox) -> void:
#	print("[Hit] %s => %s" % [owner.name, hurtbox.owner.name])
	
	# 触发自己的 hit 信号，把挨打的那个 hurtbox 对象传出去
	# 这样攻击者（比如玩家）就能收到通知，从而触发“攻击成功”的逻辑（比如吸血、加能量、震屏）
	hit.emit(hurtbox)
	
	# 直接强行触发对方（Hurtbox）的 hurt 信号，并把自己（self，即这个 Hitbox）作为参数传给它
	# 这样受击者就能立马知道：“我被这个攻击区打到了”，然后去走扣血、播受击动画、算击退的逻辑
	hurtbox.hurt.emit(self)
