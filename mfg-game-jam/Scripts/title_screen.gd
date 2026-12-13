extends CanvasLayer

const HIGH_SCORE_PATH := "user://highscore.cfg"

@export var quick_play_scene_path: String = "res://Scenes/main.tscn"
@export var boss_mode_scene_path: String = "res://Scenes/boss_mode.tscn"

@onready var quick_play_button: Button = get_node_or_null("Play60Button")
@onready var boss_mode_button: Button = get_node_or_null("Boss Mode Button")
@onready var chains_mesh: CanvasItem = get_node_or_null("Boss Mode Button/Chain Mesh")
@onready var high_score_label: Label = get_node_or_null("HighScoreLabel")
@onready var boss_high_score_label: Label = get_node_or_null("BossHighScoreLabel")
@onready var button_click_sfx: AudioStreamPlayer = $"Button Click"
@onready var bgm: AudioStreamPlayer = get_node_or_null("BGM")

var boss_unlocked: bool = false


func _ready() -> void:
	if bgm and bgm.stream and not bgm.playing:
		bgm.play()
	
	if quick_play_button and not quick_play_button.pressed.is_connected(_on_quick_play_pressed):
		quick_play_button.pressed.connect(_on_quick_play_pressed)

	if boss_mode_button and not boss_mode_button.pressed.is_connected(_on_boss_mode_pressed):
		boss_mode_button.pressed.connect(_on_boss_mode_pressed)

	_load_progress_and_refresh()


func _load_progress_and_refresh() -> void:
	var quick_high := 0
	var boss_high := 0

	var config := ConfigFile.new()
	if config.load(HIGH_SCORE_PATH) == OK:
		var legacy_high := int(config.get_value("stats", "high_score", 0))
		quick_high = int(config.get_value("stats", "quick_play_high_score", legacy_high))
		boss_high = int(config.get_value("stats", "boss_high_score", 0))
		boss_unlocked = bool(config.get_value("progress", "quick_play_beaten", false))

	if boss_high_score_label:
		if high_score_label:
			high_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			high_score_label.text = "HIGH SCORE: %d" % quick_high
		boss_high_score_label.visible = boss_unlocked
		boss_high_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		boss_high_score_label.text = "BOSS HIGH: %d" % boss_high
	elif high_score_label:
		high_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if boss_unlocked:
			high_score_label.text = "HIGH: %d | BOSS: %d" % [quick_high, boss_high]
		else:
			high_score_label.text = "HIGH: %d" % quick_high

	if boss_mode_button:
		boss_mode_button.disabled = not boss_unlocked

	if chains_mesh:
		chains_mesh.visible = not boss_unlocked


func _on_quick_play_pressed() -> void:
	button_click_sfx.play()
	get_tree().change_scene_to_file(quick_play_scene_path)


func _on_boss_mode_pressed() -> void:
	button_click_sfx.play()
	if not boss_unlocked:
		return
	get_tree().change_scene_to_file(boss_mode_scene_path)
