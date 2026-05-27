extends HSlider

#音量界面


@export var bus: StringName = "Master"

@onready var bus_index := AudioServer.get_bus_index(bus)


func _ready() -> void:
	value = SoundManager.get_volume(bus_index)
	
	value_changed.connect(func (v: float):
		# 设置音量
		SoundManager.set_volume(bus_index, v)
		# 保持设置
		Game.save_config()
	)
	
	# 测试播放BGM
	SoundManager.play_bgm(preload("uid://c24c0x64gl1cn"))
