extends Node2D

@export var arena_min := Vector2(-4700, -4700)
@export var arena_max := Vector2(4700, 4700)

@onready var enemy = preload("res://Scenes/enemy.tscn")
@onready var timer : Timer = $Timer

var player : CharacterBody2D


func _ready() -> void:
	player = get_tree().get_first_node_in_group("Player") as CharacterBody2D


func _on_timer_timeout() -> void:
	if not player:
		return
	timer.wait_time = randf_range(3, 10)
	var ene = enemy.instantiate()
	var spawn_pos = player.global_position + Vector2.RIGHT.rotated(randf() * TAU) * 1500.0
	ene.global_position = spawn_pos.clamp(arena_min, arena_max)
	get_parent().add_child(ene)
