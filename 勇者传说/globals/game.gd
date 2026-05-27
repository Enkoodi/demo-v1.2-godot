extends Node # 继承自基础 Node，说明它不需要物理身体或 2D 画面，只负责纯逻辑控制

signal camera_should_shake(amount: float) # 全局信号：通知相机执行震动（传入震动幅度）
signal coins_changed(amount: int)
signal key_changed(has_key: bool)

const SAVE_PATH := "user://data.sav"    # 常量：游戏存档文件的路径（user:// 指向系统自带的隐藏应用数据文件夹）
const CONFIG_PATH := "user://config.ini" # 常量：音量等游戏设置的配置文件路径

# 这是一个字典，用来在内存中临时记录各个关卡/地图的状态。
# 结构示例： { "forest": { 怪物血量、开启的宝箱等数据 }, "cave": {...} }
var world_states := {}
# 当前游玩流程是否已绑定磁盘存档（主动存档或从主菜单继续游戏后为 true）
var session_save_committed := false
var coins := 0:
	set(value):
		value = maxi(0, value)
		if coins == value:
			return
		coins = value
		coins_changed.emit(coins)

var has_key := false:
	set(value):
		if has_key == value:
			return
		has_key = value
		key_changed.emit(has_key)

@onready var player_stats: Stats = $PlayerStats # 引用玩家属性组件（生命值等）
@onready var color_rect: ColorRect = $ColorRect   # 引用一个全屏的纯色矩形（通常是黑色），用来做切场景的淡入淡出动画
@onready var default_player_stats := player_stats.to_dict() # 游戏刚启动时，把玩家的初始属性备份成字典，方便开新游戏时重置


func _ready() -> void:
	color_rect.color.a = 0 # 游戏一启动，先把全屏遮罩的透明度设为 0（完全透明），确保玩家能看见画面
	load_config()          # 自动加载音量等系统配置
	

# 核心函数：带有黑屏过渡效果的场景切换
# path: 目标场景路径； params: 可选参数字典（比如过渡时间、出生点位置等）
func change_scene(path: String, params := {}) -> void:
	var duration := params.get("duration", 0.2) as float # 获取传入的渐变时间，如果没有传，默认 0.2 秒
	
	var tree := get_tree() # 获取当前的场景树
	tree.paused = true     # 将整个游戏暂停，防止在黑屏过渡期间角色还能移动或受到伤害
	
	# 创建一个补间动画（Tween），用来控制全屏遮罩的透明度
	var tween := create_tween()
	# 设置 Tween 在游戏暂停时也能继续运行（否则画面变黑的动画会被上面的 tree.paused 卡住）
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	# 让 color_rect 的不透明度（color:a）在 duration 秒内平滑变成 1（实现黑屏渐暗效果）
	tween.tween_property(color_rect, "color:a", 1, duration)
	await tween.finished # 异步等待：直到黑屏动画播完了，才继续往下走
	
	# 如果当前正在运行的场景是游戏世界（World 类），则在离开前把它的当前状态打包存入内存
	if tree.current_scene is World:
		# 获取当前场景的文件名（例如把 "res://worlds/forest.tscn" 裁剪提取出 "forest"）
		var old_name = tree.current_scene.scene_file_path.get_file().get_basename()
		world_states[old_name] = tree.current_scene.to_dict() # 把这个世界的状态保存到字典
	
	# 正式让 Godot 切换到目标新场景
	tree.change_scene_to_file(path)
	
	# 如果传入的参数中包含初始化的匿名函数（init lambda），立刻在这里执行它
	if "init" in params:
		params.init.call()
	
	# 异步等待：直到场景树彻底完成了场景的替换和加载
	await tree.tree_changed
	
	# 此时新场景已经加载完毕。如果新场景是一个“游戏世界（World）”
	if tree.current_scene is World:
		var new_name := tree.current_scene.scene_file_path.get_file().get_basename()
		# 检查这个新世界以前有没有来过（内存里有没有它的状态记录）
		if new_name in world_states:
			# 如果以前来过，就把之前保存的数据重新塞给它（比如之前死掉的怪依然是死掉的）
			tree.current_scene.from_dict(world_states[new_name])
		
		# 处理玩家在地图上的出生点（如果指定了 entry_point 名字）
		if "entry_point" in params:
			# 遍历新场景中所有加入了 "entry_points" 组的节点
			for node in tree.get_nodes_in_group("entry_points"):
				if node.name == params.entry_point:
					# 找到了名字匹配的出生点，把玩家移动到该位置，并设置朝向
					tree.current_scene.update_player(node.global_position, node.direction)
					break # 找到了就跳出循环
		
		# 或者，也可以通过直接传入固定的坐标（position）和朝向（direction）来安置玩家
		if "position" in params and "direction" in params:
			tree.current_scene.update_player(params.position, params.direction)
	
	tree.paused = false # 场景数据全部加载安置妥当后，解除游戏暂停
	
	# 再次创建一个补间动画，让黑色遮罩的透明度平滑变回 0（实现黑屏变亮、淡出效果）
	tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(color_rect, "color:a", 0, duration)
	await tween.finished # 等待淡出动画完成后再返回
	
	# 如果参数中指定了切换后存档，则自动存档
	if params.get("save_after", false):
		if tree.current_scene is World:
			save_game()
	

# 函数：保存游戏进度到本地硬盘
func save_game() -> void:
	var scene := get_tree().current_scene
	var scene_name := scene.scene_file_path.get_file().get_basename()
	# 1. 离开前，把当前地图最新的状态存入字典
	if scene is World:
		world_states[scene_name] = scene.to_dict()
	
	# 2. 整合所有需要写进硬盘的数据包
	var data := {
		world_states = world_states,         # 所有去过的地图的状态
		stats = player_stats.to_dict(),      # 玩家当前的属性数据
		coins = coins,
		has_key = has_key,
		scene = scene.scene_file_path,       # 玩家当前所在的地图文件路径
		player = {                           # 玩家的具体位置和朝向
			direction = scene.player.direction if scene is World else Vector2.RIGHT,
			position ={
				x = scene.player.global_position.x if scene is World else 0,
				y = scene.player.global_position.y if scene is World else 0,
			},
		},
	}

	# 3. 将 Dictionary 字典数据转换为一串 JSON 文本字符串
	var json := JSON.stringify(data)
	# 4. 打开本地硬盘文件（准备写入数据）
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not file:
		return # 如果文件因为意外打不开，直接中断防崩溃
	file.store_string(json) # 将 JSON 字符串写入文件，保存成功
	session_save_committed = true
	
# 函数：从本地硬盘读取游戏进度
func load_game() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ) # 以读取模式打开文件
	if not file:
		print("无存档")
		return
	
	var json := file.get_as_text()             # 把文件里的文本全部读出来
	var data := JSON.parse_string(json) as Dictionary # 将文本重新解析回 Dictionary 字典数据
	
	# 调用上面的换场景函数，前往存档里记录的地图，并利用 init 闭包恢复数据，最后把玩家摆到对应坐标
	change_scene(data.scene, {
		direction = data.player.direction,
		position = Vector2(
			data.player.position.x,
			data.player.position.y
		),
		init=func(): # 这里的 init 匿名函数会在场景树切换完毕前执行
			world_states = data.world_states
			player_stats.from_dict(data.stats)
			coins = data.get("coins", 0)
			has_key = data.get("has_key", false)
			session_save_committed = true
	})

# 函数：开启新游戏
func new_game() -> void:
	# 强行切换到第一张初始地图（比如森林）
	change_scene("res://worlds/forest.tscn", {
		duration = 1, # 设定长达 1 秒的黑屏黑透时间，更有仪式感
		init=func():
			world_states = {} # 清空以前的世界数据
			player_stats.from_dict(default_player_stats) # 玩家属性恢复
			coins = 0
			has_key = false
			session_save_committed = false
	})

# 函数：返回主菜单
func back_to_title() -> void:
	change_scene("res://ui/title_screen.tscn",{
		duration = 1,
	})

# 函数：检查是否存在本地存档（用于主菜单“继续游戏”按钮的变亮或变灰）
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


# 函数：当前流程死亡后是否应从磁盘复活（本局曾主动存档或从存档继续）
func can_respawn_from_save() -> bool:
	return session_save_committed and FileAccess.file_exists(SAVE_PATH)
	

# 函数：保存音量设置（使用 ini 格式，更适合保存简单的配置项）
func save_config() -> void:
	var config := ConfigFile.new() # 实例化 Godot 专用的配置文件对象
	
	# 分别获取 主音量、音效音量、背景音乐音量 并写入配置文件的 "audio" 节点下
	config.set_value("audio", "master", SoundManager.get_volume(SoundManager.BUS.MASTER))
	config.set_value("audio", "sfx", SoundManager.get_volume(SoundManager.BUS.SFX))
	config.set_value("audio", "bgm", SoundManager.get_volume(SoundManager.BUS.BGM))
	
	config.save(CONFIG_PATH) # 保存到本地 .ini 文件
	
# 函数：加载音量设置
func load_config() -> void:
	var config := ConfigFile.new()
	config.load(CONFIG_PATH) # 加载本地 .ini 文件
	
	# 从配置文件中读取对应的音量。第三个参数（如 0.5, 1.0）是“默认值”：如果本地没有这个配置文件，就按默认值给
	SoundManager.set_volume(
		SoundManager.BUS.MASTER,
		config.get_value("audio", "master", 0.5)
	)
	SoundManager.set_volume(
		SoundManager.BUS.SFX,
		config.get_value("audio", "sfx", 1.0)
	)
	SoundManager.set_volume(
		SoundManager.BUS.BGM,
		config.get_value("audio", "bgm", 1.0)
	)
	

# 函数：转发震屏请求。当玩家受到攻击、产生爆炸时，任何地方只要调用这个函数，就可以让全场相机震动
func shake_camera(amount: float) -> void:
	camera_should_shake.emit(amount) # 引发信号的广播
