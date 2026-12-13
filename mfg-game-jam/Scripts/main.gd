extends Node2D

@onready var bgm: AudioStreamPlayer = get_node_or_null("BGM")

func _ready() -> void:
	if bgm and bgm.stream and not bgm.playing:
		bgm.play()
