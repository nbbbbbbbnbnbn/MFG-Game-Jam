extends Area2D

@export var velocity: Vector2 = Vector2.ZERO
@export var damage: float = 25.0
@export var lifetime: float = 5.0

var _has_hit: bool = false
var speed = 2

@onready var player_hit_sfx: AudioStreamPlayer = $"Player Hit SFX"

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

	var timer := get_tree().create_timer(lifetime)
	timer.timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	position += velocity * delta * speed


func _on_body_entered(body: Node) -> void:
	if _has_hit or not body:
		return

	if body.is_in_group("Player"):
		_has_hit = true
		if body.has_method("take_damage"):
			player_hit_sfx.play()
			body.take_damage(damage)
		elif "hp" in body:
			body.hp = maxf(float(body.hp) - damage, 0.0)
		queue_free()
