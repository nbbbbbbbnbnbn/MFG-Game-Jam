extends CharacterBody2D

@export_group("Recoil & Wall Physics")
@export var friction: float = 280.0
@export var wall_bounce: float = 0.75

@export_group("Mouse Aim & Recoil Kick")
@export var aim_turn_speed: float = 7.0
@export var aim_angular_drag: float = 5.0
@export var body_recoil_kick: float = 2.5

var aim_angular_velocity: float = 0.0
var max_hp: float = 100.0
var hp: float = 100.0

@onready var gun_pivot: Node2D = $"Shotgun Pivot"


func _physics_process(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	if gun_pivot:
		var target_angle := (get_global_mouse_position() - gun_pivot.global_position).angle()
		var desired_angle := rotate_toward(gun_pivot.rotation, target_angle, aim_turn_speed * delta)
		gun_pivot.rotation = desired_angle + aim_angular_velocity * delta
		aim_angular_velocity = move_toward(aim_angular_velocity, 0.0, aim_angular_drag * delta)

	var collision := move_and_collide(velocity * delta)
	if collision:
		velocity = velocity.bounce(collision.get_normal()) * wall_bounce


func apply_recoil(recoil_force: float, aim_kick: float = 0.0) -> void:
	var aim_angle := gun_pivot.rotation if gun_pivot else rotation
	var backward_dir := -Vector2.RIGHT.rotated(aim_angle)

	velocity += backward_dir * recoil_force
	if aim_kick == 0.0:
		aim_kick = body_recoil_kick * (1.0 if randf() > 0.5 else -1.0)
	aim_angular_velocity += aim_kick
