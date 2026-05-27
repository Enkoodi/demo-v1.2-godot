extends Node # 继承自基础 Node，作为一个全局单例（Autoload）驻留在内存中

# 定义音频总线（Audio Bus）的枚举，默认顺序通常对应 Godot 音频混音器里的通道索引：0, 1, 2
enum BUS { MASTER, SFX, BGM }

@onready var sfx: Node = $SFX # 引用一个叫 SFX 的普通节点，它的子节点应该是一堆命名好的 AudioStreamPlayer（如 "Jump", "Attack"）
@onready var bgm_player: AudioStreamPlayer = $BGMPlayer # 专用背景音乐播放器节点


# 播放音效。只需要传入子节点的名称字符串即可
func play_sfx(name: String, time: float) -> void:
	# 动态获取对应的音效播放器节点
	var player := sfx.get_node(name) as AudioStreamPlayer
	if not player:
		return # 如果找不到这个名字的音效，直接安全返回防报错
	player.play(time) # 播放音效

# 播放背景音乐。传入一个音频资源
func play_bgm(stream: AudioStream) -> void:
	# 如果当前正在播放的音乐就是这一首，且正在播放，直接返回，避免音乐被切断从头重播
	if bgm_player.stream == stream and bgm_player.playing:
		return
	bgm_player.stream = stream # 换上新音乐
	bgm_player.play()          # 开始播放

# 函数：递归为传入的 UI 节点及其所有子节点自动绑定音效
func setup_ui_sounds(node: Node) -> void:
	# 检查这个节点是不是一个按钮（Button）
	var button := node as Button
	if button:
		# 当按钮被点击时，触发播放 "UIPress" 音效（.bind() 负责打包参数）
		button.pressed.connect(play_sfx.bind("UIPress", 0))
		# 当按钮通过手柄或键盘“获得焦点”时，触发播放 "UIFocus" 音效
		button.focus_entered.connect(play_sfx.bind("UIFocus", 0))
		# 当鼠标悬停在按钮上时，强行让按钮夺取焦点，从而完美兼容鼠标、键盘和手柄的三选一操作
		button.mouse_entered.connect(button.grab_focus)
		
	# 检查这个节点是不是一个滑动条（Slider）
	var slider := node as Slider
	if slider:
		# 滑动条数值改变信号 value_changed(value) 会自带一个 float 参数。
		# 但我们的 play_sfx 不需要这个参数，所以通过 .unbind(1) 强行“剥离”掉信号带出来的一个参数，防止参数不匹配崩溃
		slider.value_changed.connect(play_sfx.bind("UIPress", 0).unbind(1))
		slider.focus_entered.connect(play_sfx.bind("UIFocus", 0))
		slider.mouse_entered.connect(slider.grab_focus)
		
	# 遍历当前节点的所有子节点，让它们也进去跑一遍这个函数
	# 这意味着你只需要把 UI 的顶层根节点传进来，它就会像剥洋葱一样把下面千千万万个按钮全部绑好音效！
	for child in node.get_children():
		setup_ui_sounds(child)

# 获取某个通道的音量大小（返回 0.0 到 1.0 的值）
func get_volume(bus_index: int) -> float:
	# 从 Godot 底层音频服务器获取该通道的分贝值（dB）
	var db := AudioServer.get_bus_volume_db(bus_index)
	return db_to_linear(db) # 将分贝（对数）转换为适合 UI 滑动条显示的线性比例（0~1）
	
# 函数：设置某个通道的音量（传入 0.0 到 1.0 的值）
func set_volume(bus_index: int, v: float) -> void:
	var db := linear_to_db(v) # 将 UI 传过来的线性比例（0~1）转换为人耳听觉更适应的分贝值（dB）
	AudioServer.set_bus_volume_db(bus_index, db) # 将分贝值写入 Godot 音频总线
