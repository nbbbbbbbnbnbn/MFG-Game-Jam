extends Node

@export var player_path: NodePath
@export var camera_path: NodePath
@export var boss_path: NodePath
@export var throne_target_path: NodePath
@export var throne_boss_prop_path: NodePath
@export var pan_duration: float = 0.85
@export var hold_on_throne: float = 0.45
@export var land_offset_from_player: Vector2 = Vector2(1000.0, 0.0)

signal intro_finished

@onready var player: Node2D = get_node_or_null(player_path)
@onready var camera: Camera2D = get_node_or_null(camera_path)
@onready var boss: Node2D = get_node_or_null(boss_path)
@onready var throne_target: Node2D = get_node_or_null(throne_target_path)
@onready var throne_prop: Node2D = get_node_or_null(throne_boss_prop_path)
@onready var rat_king_health: Node2D = $"HUD/Rat King Health"
@onready var boss_land_sfx: AudioStreamPlayer = get_node_or_null("Boss Slam")
@onready var boss_jump_sfx: AudioStreamPlayer = get_node_or_null("Boss Jump")
@onready var bgm: AudioStreamPlayer = get_node_or_null("Boss Theme")

func _ready() -> void:
	if bgm and bgm.stream and not bgm.playing:
		bgm.play()
	if not player:
		player = get_tree().get_first_node_in_group("Player") as Node2D
	if not boss:
		boss = get_tree().get_first_node_in_group("Boss") as Node2D
	if not camera and player:
		camera = player.find_child("*Camera*", true, false) as Camera2D

	if throne_prop:
		throne_prop.visible = true
		
	if rat_king_health:
		rat_king_health.visible = false

	if boss:
		boss.visible = false
		boss.set_physics_process(false)
		boss.set_process(false)

	_play_intro_sequence()


func _play_intro_sequence() -> void:
	if not camera or not throne_target or not player or not boss:
		_start_fight()
		return

	player.set_process(false)
	player.set_physics_process(false)

	var original_pos := camera.global_position
	camera.top_level = true
	camera.global_position = original_pos

	var pan_up := create_tween()
	pan_up.tween_property(camera, "global_position", throne_target.global_position, pan_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await pan_up.finished
	await get_tree().create_timer(hold_on_throne).timeout

	if throne_prop:
		boss_jump_sfx.play()
		var leap := create_tween()
		leap.set_parallel(true)
		leap.tween_property(throne_prop, "global_position", throne_prop.global_position + Vector2(0.0, -450.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		leap.tween_property(throne_prop, "scale", throne_prop.scale * 1.25, 0.35)
		await leap.finished
		throne_prop.visible = false

	var pan_down := create_tween()
	pan_down.tween_property(camera, "global_position", player.global_position, pan_duration * 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await pan_down.finished

	camera.top_level = false
	camera.position = Vector2.ZERO

	var landing_pos := player.global_position + land_offset_from_player
	boss.global_position = landing_pos + Vector2(0.0, -650.0)
	boss.visible = true
	rat_king_health.visible = true

	boss_land_sfx.play()
	var slam := create_tween()
	slam.tween_property(boss, "global_position", landing_pos, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await slam.finished

	_start_fight()


func _start_fight() -> void:
	if player:
		player.set_process(true)
		player.set_physics_process(true)
	if boss:
		boss.visible = true
		boss.set_process(true)
		boss.set_physics_process(true)
	intro_finished.emit()
