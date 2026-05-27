extends HBoxContainer

@export var stats: Stats

@onready var health_bar: TextureProgressBar = $V/HealthBar
@onready var eased_health_bar: TextureProgressBar = $V/HealthBar/EasedHealthBar
@onready var energy_bar: TextureProgressBar = $V/EnergyBar
@onready var coin_amount: Label = $V/Resources/Coin/Amount
@onready var key_row: HBoxContainer = $V/Resources/Key


func _ready() -> void:
	if not stats:
		stats = Game.player_stats
	
	stats.health_changed.connect(update_health)
	update_health(true)
	
	stats.energy_changed.connect(update_energy)
	update_energy()
	
	Game.coins_changed.connect(update_coins)
	Game.key_changed.connect(update_key)
	update_coins(Game.coins)
	update_key(Game.has_key)
	
	tree_exited.connect(func ():
		stats.health_changed.disconnect(update_health)
		stats.energy_changed.disconnect(update_energy)
		if Game.coins_changed.is_connected(update_coins):
			Game.coins_changed.disconnect(update_coins)
		if Game.key_changed.is_connected(update_key):
			Game.key_changed.disconnect(update_key)
	)


func update_health(skip_anim := false) -> void:
	var percentage := stats.health / float(stats.max_health)
	health_bar.value = percentage
	
	if skip_anim:
		eased_health_bar.value = percentage
	else:
		create_tween().tween_property(eased_health_bar, "value", percentage, 0.3)


func update_energy() -> void:
	var percentage := stats.energy / stats.max_energy
	energy_bar.value = percentage


func update_coins(amount: int) -> void:
	coin_amount.text = str(amount)


func update_key(has_key: bool) -> void:
	key_row.visible = has_key
