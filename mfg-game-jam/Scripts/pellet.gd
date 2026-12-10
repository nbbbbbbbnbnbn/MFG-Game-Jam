extends Area2D

@export var speed: float = 950.0
@export var damage: float = 10.0
@export var knockback_force: float = 180.0

var velocity: Vector2 = Vector2.ZERO


func _ready() -> void:
	if velocity == Vector2.ZERO:
		velocity = Vector2.RIGHT.rotated(rotation) * speed
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	if has_node("LifeTimer"):
		$LifeTimer.timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	position += velocity * delta

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") or body is CharacterBody2D and body.name == "Player":
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
	if body.has_method("apply_knockback"):
		body.apply_knockback(velocity.normalized() * knockback_force)
	queue_free()

func _on_area_entered(area: Area2D) -> void:
	if area is Area2D and "knockback_force" in area:
		return
	if area.get_parent() and area.get_parent().has_method("take_damage"):
		area.get_parent().take_damage(damage)
	if area.get_parent() and area.get_parent().has_method("apply_knockback"):
		area.get_parent().apply_knockback(velocity.normalized() * knockback_force)
	queue_free()
