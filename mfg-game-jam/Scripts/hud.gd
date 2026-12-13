extends CanvasLayer

const HIGH_SCORE_PATH := "user://highscore.cfg"

@export var player_path: NodePath
@export var reload_duration: float = 1.25
@export var run_duration: float = 60.0
@export var boss_mode: bool = false
@export var title_screen_scene_path: String = "res://Scenes/title_screen.tscn"
@export var combo_window: float = 2.5
@export var max_combo: int = 10
@export var combo_bonus_per_stack: int = 25
@export var combo_zoom_scale: float = 2.45
@export var combo_offset_below_high: Vector2 = Vector2(450.0, 75.0)

signal timer_finished
signal player_died
signal boss_won
signal restart_requested
signal score_changed(new_score: int, new_high_score: int)
signal combo_changed(combo_count: int, time_left: float)

@onready var ammo_label: Label = $AmmoLabel
@onready var reload_bar: ProgressBar = $ReloadBar
@onready var timer_label: Label = $TimerLabel
@onready var hp_bar: ProgressBar = get_node_or_null("HPBar")
@onready var score_label: Label = get_node_or_null("ScoreLabel") if get_node_or_null("ScoreLabel") else get_node_or_null("Score Mesh")
@onready var high_score_label: Label = get_node_or_null("HighScoreLabel") if get_node_or_null("HighScoreLabel") else get_node_or_null("High Score Mesh")
@onready var combo_label: Label = get_node_or_null("ComboLabel") if get_node_or_null("ComboLabel") else get_node_or_null("Combo Mesh")
@onready var game_over_background: CanvasItem = get_node_or_null("GameOverPanel")
@onready var game_over_label: Label = get_node_or_null("GameOverPanel/Status Label")
@onready var restart_button: Button = get_node_or_null("GameOverPanel/RestartButton")
@onready var button_click: AudioStreamPlayer = $"../Button Click"
@onready var game_over_sfx: AudioStreamPlayer = $"../Game Over SFX"
@onready var victory_sfx: AudioStreamPlayer = $"../Victory SFX"

var score: int = 0
var high_score: int = 0
var combo_multiplier: int = 1
var combo_time_left: float = 0.0
var last_points_gained: int = 0

var _player: Node = null
var _reload_elapsed: float = 0.0
var _was_reloading: bool = false
var _time_left: float = 0.0
var _timer_done: bool = false
var _is_dead: bool = false
var _run_ended: bool = false
var _combo_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	_load_high_score()
	_time_left = run_duration

	reload_bar.min_value = 0.0
	reload_bar.max_value = reload_duration
	reload_bar.value = 0.0
	reload_bar.visible = false

	if hp_bar:
		hp_bar.min_value = 0.0
		hp_bar.max_value = 100.0
		hp_bar.value = 100.0

	if game_over_background:
		game_over_background.visible = false

	if restart_button and not restart_button.pressed.is_connected(_on_restart_pressed):
		restart_button.pressed.connect(_on_restart_pressed)

	if timer_label:
		if boss_mode:
			timer_label.visible = false
		else:
			timer_label.visible = true
			timer_label.text = "TIME: %.1f" % _time_left

	_position_combo_label()
	_update_score_labels()
	_update_combo_label(false)
	_refresh_player()


func add_score(base_points: int) -> void:
	if base_points <= 0 or _run_ended or _is_dead or (not boss_mode and _timer_done):
		return

	if combo_time_left > 0.0:
		combo_multiplier = mini(combo_multiplier + 1, max_combo)
	else:
		combo_multiplier = 1

	combo_time_left = combo_window

	var gained: int = base_points * combo_multiplier + (combo_multiplier - 1) * combo_bonus_per_stack
	last_points_gained = gained
	score += gained

	if score > high_score:
		high_score = score
		_save_high_score()

	_position_combo_label()
	_update_score_labels()
	_update_combo_label(true)
	score_changed.emit(score, high_score)
	combo_changed.emit(combo_multiplier, combo_time_left)


func complete_boss_victory() -> void:
	if _run_ended or _is_dead:
		return
	combo_time_left = 0.0
	combo_multiplier = 1
	last_points_gained = 0
	_update_combo_label(false)
	boss_won.emit()
	_show_end_panel("RETROCOW DEFEATED!\nSCORE: %d | HIGH: %d" % [score, high_score])
	victory_sfx.play()


func _process(delta: float) -> void:
	if _run_ended:
		return

	if combo_time_left > 0.0:
		combo_time_left = maxf(combo_time_left - delta, 0.0)
		if combo_time_left <= 0.0:
			combo_multiplier = 1
			last_points_gained = 0
			_update_combo_label(false)
			combo_changed.emit(combo_multiplier, 0.0)

	if not _player or not is_instance_valid(_player):
		_refresh_player()
		return

	var current_hp := 100.0
	var max_hp := 100.0
	if "hp" in _player:
		current_hp = float(_player.hp)
	if "max_hp" in _player:
		max_hp = float(_player.max_hp)

	if hp_bar:
		hp_bar.max_value = maxf(max_hp, 1.0)
		hp_bar.value = clampf(current_hp, 0.0, hp_bar.max_value)

	if current_hp <= 0.0 and not _is_dead:
		_is_dead = true
		combo_time_left = 0.0
		combo_multiplier = 1
		last_points_gained = 0
		_update_combo_label(false)
		player_died.emit()
		_show_end_panel("YOU DIED\nSCORE: %d | HIGH: %d" % [score, high_score])
		return

	if not boss_mode and not _is_dead and not _timer_done:
		_time_left = maxf(_time_left - delta, 0.0)
		if _time_left <= 0.0:
			_timer_done = true
			_mark_quick_play_beaten()
			combo_time_left = 0.0
			combo_multiplier = 1
			last_points_gained = 0
			_update_combo_label(false)
			timer_finished.emit()
			_show_end_panel("60s SURVIVED!\nSCORE: %d | HIGH: %d" % [score, high_score])
			victory_sfx.play()
			return

		if timer_label:
			timer_label.visible = true
			timer_label.text = "TIME: %.1f" % _time_left

	var shotgun := _player.get_node_or_null("Shotgun Pivot")
	if not shotgun:
		shotgun = _player.find_child("*Shotgun*", true, false)

	var current_ammo := 0
	var max_ammo := 6
	var is_reloading := false

	if shotgun:
		if "current_ammo" in shotgun:
			current_ammo = int(shotgun.current_ammo)
		elif "ammo" in shotgun:
			current_ammo = int(shotgun.ammo)

		if "max_ammo" in shotgun:
			max_ammo = int(shotgun.max_ammo)

		if "is_reloading" in shotgun:
			is_reloading = bool(shotgun.is_reloading)
		elif "reloading" in shotgun:
			is_reloading = bool(shotgun.reloading)
		elif "_is_reloading" in shotgun:
			is_reloading = bool(shotgun._is_reloading)

		if "reload_cooldown" in shotgun:
			reload_duration = float(shotgun.reload_cooldown)
		elif "reload_time" in shotgun:
			reload_duration = float(shotgun.reload_time)
		elif "reload_duration" in shotgun:
			reload_duration = float(shotgun.reload_duration)

	reload_bar.max_value = maxf(reload_duration, 0.01)
	ammo_label.text = "AMMO: %d / %d" % [current_ammo, max_ammo]

	if is_reloading:
		if not _was_reloading:
			_reload_elapsed = 0.0
		_reload_elapsed = minf(_reload_elapsed + delta, reload_bar.max_value)
		reload_bar.visible = true
		reload_bar.value = _reload_elapsed
	else:
		_reload_elapsed = 0.0
		reload_bar.visible = false
		reload_bar.value = 0.0

	_was_reloading = is_reloading


func show_boss_banner(text: String = "RETROCOW BOSS!") -> void:
	if timer_label:
		timer_label.visible = true
		timer_label.text = text


func _show_end_panel(status_text: String) -> void:
	if _run_ended:
		return
	_run_ended = true
	if score_label:
		score_label.visible = false
	if high_score_label:
		high_score_label.visible = false
	if combo_label:
		combo_label.visible = false
	if game_over_label:
		game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		game_over_label.text = status_text
		game_over_label.visible = true
	if game_over_background:
		game_over_background.visible = true
	get_tree().paused = true
	if _is_dead:
		game_over_sfx.play()


func _position_combo_label() -> void:
	if not combo_label:
		return
	if high_score_label:
		combo_label.global_position = high_score_label.global_position + combo_offset_below_high
	combo_label.pivot_offset = combo_label.size * 0.5


func _combo_color_for_streak(streak: int) -> Color:
	if streak >= 6:
		return Color(1.0, 0.22, 0.18, 1.0)
	if streak >= 4:
		return Color(1.0, 0.55, 0.1, 1.0)
	if streak >= 2:
		return Color(1.0, 0.9, 0.2, 1.0)
	return Color(0.95, 0.95, 0.95, 1.0)


func _update_score_labels() -> void:
	if score_label:
		score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		score_label.text = "SCORE: %d" % score
	if high_score_label:
		high_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		high_score_label.text = "HIGH: %d" % high_score


func _update_combo_label(punch_zoom: bool) -> void:
	if not combo_label:
		return

	if combo_time_left <= 0.0 or last_points_gained <= 0:
		combo_label.visible = false
		combo_label.scale = Vector2.ONE
		return

	combo_label.visible = true
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.text = "+%d x%d" % [last_points_gained, combo_multiplier]
	combo_label.pivot_offset = combo_label.size * 0.5

	var target_color := _combo_color_for_streak(combo_multiplier)
	combo_label.modulate = target_color.lightened(0.4) if punch_zoom else target_color

	if _combo_tween and _combo_tween.is_valid():
		_combo_tween.kill()

	if punch_zoom:
		combo_label.scale = Vector2(2, 2) * combo_zoom_scale
		_combo_tween = create_tween()
		_combo_tween.set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
		_combo_tween.set_parallel(true)
		_combo_tween.tween_property(combo_label, "scale", Vector2(2, 2), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_combo_tween.tween_property(combo_label, "modulate", target_color, 0.2)


func _high_score_key() -> String:
	return "boss_high_score" if boss_mode else "quick_play_high_score"


func _load_high_score() -> void:
	var config := ConfigFile.new()
	if config.load(HIGH_SCORE_PATH) == OK:
		if boss_mode:
			high_score = int(config.get_value("stats", "boss_high_score", 0))
		else:
			var legacy_high := int(config.get_value("stats", "high_score", 0))
			high_score = int(config.get_value("stats", "quick_play_high_score", legacy_high))


func _save_high_score() -> void:
	var config := ConfigFile.new()
	config.load(HIGH_SCORE_PATH)
	config.set_value("stats", _high_score_key(), high_score)
	if not boss_mode:
		config.set_value("stats", "high_score", high_score)
	config.save(HIGH_SCORE_PATH)


func _mark_quick_play_beaten() -> void:
	var config := ConfigFile.new()
	config.load(HIGH_SCORE_PATH)
	config.set_value("stats", "quick_play_high_score", high_score)
	config.set_value("stats", "high_score", high_score)
	config.set_value("progress", "quick_play_beaten", true)
	config.save(HIGH_SCORE_PATH)


func _on_restart_pressed() -> void:
	_run_ended = false
	get_tree().paused = false
	button_click.play()
	restart_requested.emit()
	get_tree().reload_current_scene()


func _refresh_player() -> void:
	if player_path != NodePath():
		_player = get_node_or_null(player_path)
	if not _player:
		_player = get_tree().get_first_node_in_group("Player")


func _on_return_to_title_screen_pressed() -> void:
	button_click.play()
	_run_ended = false
	get_tree().paused = false
	get_tree().change_scene_to_file(title_screen_scene_path)
