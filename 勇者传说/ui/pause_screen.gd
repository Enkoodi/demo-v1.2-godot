extends Control # 继承自 Control，说明这是一个全屏的 UI 界面节点

# 获取子节点中“恢复游戏（Resume）”按钮的引用。
@onready var resume: Button = $V/Actions/H/Resume

# 当暂停菜单首次加载完成时自动触发
func _ready() -> void:
	hide() # 游戏一刚开始，玩家在正常游玩，必须先把暂停菜单隐藏起来
	
	# 为这个界面上的所有按钮自动配置点击、悬停等音效（调用了全局音效管理器）
	SoundManager.setup_ui_sounds(self)
	
	# 当这个界面的 visible（可见性）发生改变时（不管是显现还是隐藏），立刻触发后面的匿名函数
	visibility_changed.connect(func ():
		# 让整个游戏场景树的暂停状态（get_tree().paused）直接等于当前界面的可见状态（visible）
		# 也就是说：界面【显示(true)】，游戏就【暂停(true)】；界面【隐藏(false)】，游戏就【继续(false)】
		get_tree().paused = visible
	)

# 监听玩家的按键输入
func _input(event: InputEvent) -> void:
	# 如果玩家在游戏暂停时，再次按下了自定义的“pause（暂停）”键或者系统默认的“ui_cancel（通常是 Esc 键）”
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		hide() # 隐藏暂停菜单（由于上面绑定的信号，游戏会自动解除暂停！）
		get_window().set_input_as_handled() # 吃掉这个事件，防止按键穿透影响到后台游戏


# 当玩家在游戏正常进行中按下暂停键时，由外部调用此函数
func show_pause() -> void:
	show() # 1. 显示暂停菜单（触发上面的信号，游戏进入物理暂停）
	resume.grab_focus() # 2. 强行让“恢复游戏”按钮夺取当前的键盘/手柄焦点


# 信号连接函数：当玩家用鼠标点击、或用手柄/键盘确认了“恢复游戏”按钮时触发
func _on_resume_pressed() -> void:
	hide() # 隐藏自己（顺便解除游戏暂停）


# 信号连接函数：当玩家点击了“退出游戏”按钮时触发
func _on_quit_pressed() -> void:
	Game.back_to_title() # 调用全局单例 Game 里的方法，带黑屏渐变地退回主菜单
	
