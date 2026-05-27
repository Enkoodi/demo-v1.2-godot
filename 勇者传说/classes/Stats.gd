class_name Stats
extends Node

signal health_changed
signal energy_changed

const HEAL_ENERGY_COST := 3.0
const HEAL_AMOUNT := 1

@export var max_health: int = 5
@export var max_energy: float = 10
@export var energy_regen: float = 0
@export var energy_per_hit: float = 1.0

@onready var health: int = max_health:
	set(v):
		v = clampi(v, 0, max_health)
		if health == v:
			return
		health = v
		health_changed.emit()

@onready var energy: float = 0.0:
	set(v):
		v = clampf(v, 0, max_energy)
		if energy == v:
			return
		energy = v
		energy_changed.emit()


func _process(delta: float) -> void:
	energy += energy_regen * delta


func add_energy_from_hit(amount: float = -1.0) -> void:
	if amount < 0.0:
		amount = energy_per_hit
	energy += amount


func try_heal_with_energy() -> bool:
	if health >= max_health:
		return false
	if energy < HEAL_ENERGY_COST:
		return false
	energy -= HEAL_ENERGY_COST
	health += HEAL_AMOUNT
	return true


func to_dict() -> Dictionary:
	return {
		"max_energy": max_energy,
		"max_health": max_health,
		"health": health,
		"energy": energy,
	}

func from_dict(dict: Dictionary) -> void:
	max_energy = dict.get("max_energy", max_energy)
	max_health = dict.get("max_health", max_health)
	health = dict.get("health", health)
	energy = dict.get("energy", 0.0)
