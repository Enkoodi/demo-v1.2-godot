extends Control # 继承自 Control，说明这是一个全屏的 UI 界面节点

# 获取子节点 AnimationPlayer 的引用，用于播放游戏结束时的淡入、文字弹显等动画
@onready var animation_player: AnimationPlayer = $AnimationPlayer


# 当游戏启动、该节点首次加载完成时自动触发
func _ready() -> void:
	hide() # 游戏刚开始时，玩家还活着，必须先把这个“游戏结束”面板隐藏起来
	set_process_input(false) # 默认关闭输入监听。玩家活着时，按任何键都不应该触发这个面板的逻辑


# 核心函数：当面板激活后，监听玩家的按键操作
func _input(event: InputEvent) -> void:
	# 立刻告诉 Godot 系统：“这个按键已经被我（UI）处理并吃掉了！”
	# 阻止这个按键事件继续向下传递给游戏世界（比如防止后面死掉的角色还在原地出拳）
	get_window().set_input_as_handled()
	
	# 如果“游戏结束”的登场动画还没播完，直接无视按键，防止玩家误跳过
	if animation_player.is_playing():
		return
	
	# 判断玩家是不是按了键盘、鼠标或手柄的任意按键
	if (
		event is InputEventKey or 
		event is InputEventMouseButton or 
		event is InputEventJoypadButton
	):
		# 确保是“按下”的一瞬间，且排除长按连发
		if event.is_pressed() and not event.is_echo():
			if Game.can_respawn_from_save():
				Game.load_game() # 本局曾存档或从存档继续：从存档点复活
			else:
				Game.new_game() # 新游戏未存档：不读旧档，直接重新开始

# 公共函数：当玩家死亡时，由外部（比如 Player 脚本）来调用这个函数
func show_game_over() -> void:
	show() # 1. 把隐藏的面版显示出来
	set_process_input(true) # 2. 重新开启输入监听，开始接收玩家的重生/退回主菜单按键
	animation_player.play("enter") # 3. 播放名为 "enter" 的游戏结束登场动画
	
	
