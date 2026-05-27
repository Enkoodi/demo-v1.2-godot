extends Control # 继承自 Control，说明这是一个 UI 界面节点

# 定义一个常量数组，存放要依次显示的文本内容
const LINES := [
	"体验版游戏结束",
	"感谢您的游玩",
	"敬请期待完整版",
]

var current_line := -1 # 记录当前正显示到第几行文字（-1 表示还没开始显示）
var tween: Tween       # 声明一个 Tween 变量，用来管理文字淡入淡出的补间动画

@onready var label: Label = $Label # 获取界面中用来显示文字的 Label 节点引用


func _ready() -> void:
	show_line(0) # 游戏一进入这个界面，立刻调用函数显示第一行文字（索引为 0）
	# 播放背景音乐。uid:// 路径是 Godot 4 独有的资源唯一标识符，能防止因更改文件名导致引用丢失
	SoundManager.play_bgm(preload("uid://b1x22buqtii7u"))


# 内置虚函数：监听玩家的任何输入事件
func _input(event: InputEvent) -> void:
	# 如果文字动画（淡入或淡出）还在播放中，直接拦截并无视本次按键，防止连续快速点击导致动画错乱
	if tween.is_running():
		return
	
	# 判断这次输入是不是以下三种之一：键盘按键、鼠标点击、手柄按键
	if (
		event is InputEventKey or 
		event is InputEventMouseButton or 
		event is InputEventJoypadButton
	):
		# 确保是“按下”的那一瞬间（is_pressed），且不是长按时系统自动触发的“连发/回显”事件（not is_echo）
		if event.is_pressed() and not event.is_echo():
			# 如果后面还有没播完的文字行
			if current_line + 1 < LINES.size():
				show_line(current_line + 1) # 切换到下一行
			else:
				# 如果已经是最后一行了，调用全局单例 Game 里的方法返回主菜单
				Game.back_to_title()

# 函数：负责播放“旧文字淡出 -> 换字 -> 新文字淡入”的连贯动画
func show_line(line: int) -> void:
	current_line = line # 更新当前行数记录
	
	tween = create_tween() # 创建一个新的动画器（Tween）
	# 设置动画的过渡曲线为正弦曲线（TRANS_SINE），让淡入淡出显得更柔和、有呼吸感（EASE_IN_OUT）
	tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	
	# 如果不是第一行字（意味着屏幕上已经有旧字了）
	if line > 0:
		# 用 1 秒钟的时间，将 Label 的透明度（modulate:a）平滑变成 0，实现旧字的淡出
		tween.tween_property(label, "modulate:a", 0, 1)
	else:
		# 如果是刚进界面的第一行字，屏幕本就是空的，直接瞬间把透明度设为 0 即可
		label.modulate.a = 0
		
	# 精妙之处在 Tween 动画队列中插入一个回调函数。
	# 当上面的“淡出”动画播完、文字完全隐形的一瞬间，触发 label.set_text() 修改文本内容
	# .bind() 的作用是将当前行的文字内容作为参数死死绑定并传给 set_text 函数
	tween.tween_callback(label.set_text.bind(LINES[line]))
	
	# 字换好后，紧接着用 1 秒钟的时间，将 Label 的透明度从 0 变回 1，实现新字的【淡入】
	tween.tween_property(label, "modulate:a", 1, 1)
	
	
