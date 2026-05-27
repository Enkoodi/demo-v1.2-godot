class_name ItemDrop
extends Area2D

enum ItemType {
	COIN,
	HEALTH,
	ENERGY,
	KEY,
}

signal picked_up(who: Node2D)

const ENVIRONMENT_MASK := 1 # 物理层 Environment

@export var item_type: ItemType = ItemType.COIN
@export var pickup_radius: float = 40.0
@export var auto_pickup: bool = true

@export_group("爆出动画")
@export var burst_speed_min := 200.0
@export var burst_speed_max := 250.0
@export var burst_horizontal_min := 50.0
@export var burst_horizontal_max := 110.0
@export var floor_probe_distance := 8.0
@export var max_drop_time := 2.0

var is_active := true
var can_pickup := false
var player: Player

var _is_dropping := false
var _drop_velocity := Vector2.ZERO
var _drop_time := 0.0
var _gravity: float

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_gravity = ProjectSettings.get("physics/2d/default_gravity") as float
	
	if collision and collision.shape:
		(collision.shape as CircleShape2D).radius = pickup_radius
	
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	
	monitoring = false
	monitorable = false
	can_pickup = false
	
	_begin_burst_drop()


func _physics_process(delta: float) -> void:
	if _is_dropping:
		_drop_time += delta
		_drop_velocity.y += _gravity * delta
		global_position += _drop_velocity * delta
		
		if sprite:
			sprite.rotation += delta * 10.0 * signf(_drop_velocity.x)
		
		if _drop_time >= max_drop_time or _check_landed():
			_on_landed()
		return
	
	if not is_active or not can_pickup or not auto_pickup:
		return
	
	if not player:
		var world = get_parent() as World
		if world:
			player = world.get_player()
	
	if player:
		var dist := global_position.distance_to(player.global_position)
		if dist < pickup_radius:
			do_pickup(player)


func _begin_burst_drop() -> void:
	_is_dropping = true
	_drop_time = 0.0
	
	if sprite:
		sprite.modulate.a = 1.0
		sprite.rotation = 0.0
	
	var h_sign := -1.0 if randf() > 0.5 else 1.0
	var h_speed := randf_range(burst_horizontal_min, burst_horizontal_max) * h_sign
	var v_speed := -randf_range(burst_speed_min, burst_speed_max)
	_drop_velocity = Vector2(h_speed, v_speed)


func _check_landed() -> bool:
	if _drop_velocity.y < 0.0:
		return false
	
	var space := get_world_2d().direct_space_state
	var from := global_position
	var to := from + Vector2(0, floor_probe_distance)
	var query := PhysicsRayQueryParameters2D.create(from, to)
	query.collision_mask = ENVIRONMENT_MASK
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	
	global_position.y = hit.position.y
	return true


func _on_landed() -> void:
	_is_dropping = false
	_drop_velocity = Vector2.ZERO
	can_pickup = true
	monitoring = true
	monitorable = true
	
	if not sprite:
		return
	
	sprite.rotation = 0.0
	var tween := create_tween()
	tween.tween_property(sprite, "position:y", -5, 0.07).as_relative().set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "position:y", 0, 0.14).as_relative().set_ease(Tween.EASE_IN)


func _on_body_entered(body: Node2D) -> void:
	if not _can_be_picked_up():
		return
	if body is Player:
		do_pickup(body)


func _on_area_entered(area: Area2D) -> void:
	if not _can_be_picked_up():
		return
	if area.owner and area.owner is Player:
		do_pickup(area.owner as Player)
	elif area.get_parent() and area.get_parent() is Player:
		do_pickup(area.get_parent() as Player)


func _can_be_picked_up() -> bool:
	return is_active and can_pickup and not _is_dropping


func do_pickup(who: Node2D) -> void:
	if not _can_be_picked_up():
		return
	
	is_active = false
	can_pickup = false
	
	if collision:
		collision.set_deferred("monitorable", false)
		collision.set_deferred("monitoring", false)
	
	match item_type:
		ItemType.COIN:
			Game.coins += 1
			if SoundManager:
				SoundManager.play_sfx("Attack", 0)
		ItemType.KEY:
			Game.has_key = true
			if SoundManager:
				SoundManager.play_sfx("Attack2", 0)
		ItemType.HEALTH:
			Game.player_stats.health += 1
			if SoundManager:
				SoundManager.play_sfx("Attack2", 0.02)
		ItemType.ENERGY:
			Game.player_stats.energy = minf(Game.player_stats.energy + 2, Game.player_stats.max_energy)
			if SoundManager:
				SoundManager.play_sfx("Attack3", 0)
	
	picked_up.emit(who)
	
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2.ZERO, 0.15)
	tween.tween_callback(queue_free)
