extends CanvasLayer

const HIGH_SCORE_PATH := "user://highscore.cfg"

@export var game_scene_path: String = "res://Scenes/main.tscn"

@onready var play_60_button: Button = get_node_or_null("Play60Button")
@onready var high_score_label: Label = get_node_or_null("HighScoreLabel")


func _ready() -> void:
	if play_60_button and not play_60_button.pressed.is_connected(_on_play_60_pressed):
		play_60_button.pressed.connect(_on_play_60_pressed)

	_update_high_score_label()


func _update_high_score_label() -> void:
	if not high_score_label:
		return

	var high_score := 0
	var config := ConfigFile.new()
	if config.load(HIGH_SCORE_PATH) == OK:
		high_score = int(config.get_value("stats", "high_score", 0))

	high_score_label.text = "HIGH SCORE: %d" % high_score


func _on_play_60_pressed() -> void:
	get_tree().change_scene_to_file(game_scene_path)
