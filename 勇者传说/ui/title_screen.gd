extends Control # 继承自 Control，说明这是一个全屏的 UI 界面

# 标题页面

# 使用 @onready 并在游戏刚加载时，精准抓取垂直布局容器以及三大核心功能按钮的引用
@onready var v: VBoxContainer = $V
@onready var new_game: Button = $V/NewGame
@onready var load_game: Button = $V/LoadGame
@onready var exit_game: Button = $V/ExitGame


# 当主菜单场景加载完成并进入场景树时触发
func _ready() -> void:
	# 检查全局存档状态：如果 Game 单例判定没有找到任何合法的本地存档文件，
	# 则直接将“加载游戏（继续游戏）”按钮设为禁用（变灰且无法点击），防止玩家误触引发空数据报错
	load_game.disabled = not Game.has_save()
	
	# 开局立刻让“新游戏”按钮强行夺取焦点。
	new_game.grab_focus()
	
	# 调用你之前写的全局音效，批量为这个界面下的所有按钮绑定“悬停夺焦”和“点击”音效
	SoundManager.setup_ui_sounds(self)
	
	# 标题界面BGM
	SoundManager.play_bgm(preload("uid://c24c0x64gl1cn"))


# 当点击“新游戏”时触发
func _on_new_game_pressed() -> void:
	Game.new_game() 

# 当点击“加载游戏”时触发
func _on_load_game_pressed() -> void:
	Game.load_game() 

# 当点击“退出游戏”时触发
func _on_exit_game_pressed() -> void:
	get_tree().quit() 
