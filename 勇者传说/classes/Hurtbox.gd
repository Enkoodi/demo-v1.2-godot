class_name Hurtbox
extends Area2D

#受击箱

signal hurt(hitbox)


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	hurt.emit(body)
