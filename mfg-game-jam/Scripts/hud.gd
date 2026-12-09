extends CanvasLayer

@export var player_path: NodePath
@export var reload_duration: float = 1.25
@export var run_duration: float = 60.0

signal timer_finished

@onready var ammo_label: Label = $AmmoLabel
@onready var reload_bar: ProgressBar = $ReloadBar
@onready var timer_label: Label = $TimerLabel

var _player: Node = null
var _reload_elapsed: float = 0.0
var _was_reloading: bool = false
var _time_left: float = 0.0
var _timer_done: bool = false


func _ready() -> void:
	_time_left = run_duration
	reload_bar.min_value = 0.0
	reload_bar.max_value = reload_duration
	reload_bar.value = 0.0
	reload_bar.visible = false

	if timer_label:
		timer_label.text = "TIME: %.1f" % _time_left

	if player_path != NodePath():
		_player = get_node_or_null(player_path)
	if not _player:
		_player = get_tree().get_first_node_in_group("Player")


func _process(delta: float) -> void:
	if not _timer_done:
		_time_left = maxf(_time_left - delta, 0.0)
		if _time_left <= 0.0:
			_timer_done = true
			timer_finished.emit()

	if timer_label:
		timer_label.text = "TIME  %.1f" % _time_left

	if not _player or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("Player")
		return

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
