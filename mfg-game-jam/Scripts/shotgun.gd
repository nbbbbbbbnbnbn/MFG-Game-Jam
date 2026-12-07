extends Node2D

@export_group("Shotgun Stats")
@export var pellet_count: int = 7
@export var spread_degrees: float = 22.0
@export var pellet_speed: float = 950.0
@export var pellet_damage: float = 15.0
@export var fire_cooldown: float = 0.45

@export_group("Recoil+++")
@export var recoil_force: float = 1250.0
@export var aim_kick: float = 4.5
@export var barrel_kickback: float = 8.0

@export var pellet_scene: PackedScene

var _cooldown_left: float = 0.0
var _sprite_rest_x: float = 0.0

@onready var player: CharacterBody2D = get_parent() as CharacterBody2D
@onready var muzzle: Marker2D = $Muzzle
@onready var gun_sprite: Node2D = $"Shotgun Sprite"


func _ready() -> void:
	if gun_sprite:
		_sprite_rest_x = gun_sprite.position.x


func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = max(_cooldown_left - delta, 0.0)

	if gun_sprite:
		gun_sprite.position.x = lerpf(gun_sprite.position.x, _sprite_rest_x, 18.0 * delta)

	if gun_sprite:
		var facing_left := cos(global_rotation) < 0.0
		gun_sprite.scale.y = -abs(gun_sprite.scale.y) if facing_left else abs(gun_sprite.scale.y)

	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _cooldown_left <= 0.0:
		fire()


func fire() -> void:
	_cooldown_left = fire_cooldown

	var spawn_pos := muzzle.global_position if muzzle else global_position
	var base_angle := global_rotation
	var half_spread_rad := deg_to_rad(spread_degrees * 0.5)

	for i in range(pellet_count):
		var t := 0.5 if pellet_count == 1 else float(i) / float(pellet_count - 1)
		var offset_angle := lerpf(-half_spread_rad, half_spread_rad, t)
		offset_angle += randf_range(-0.03, 0.03)
		_spawn_pellet(spawn_pos, base_angle + offset_angle)

	if gun_sprite:
		gun_sprite.position.x = _sprite_rest_x - barrel_kickback

	if player and player.has_method("apply_recoil"):
		var kick_dir := 1.0 if randf() > 0.5 else -1.0
		player.apply_recoil(recoil_force, aim_kick * kick_dir)


func _spawn_pellet(pos: Vector2, angle: float) -> void:
	if not pellet_scene:
		return
	var pellet := pellet_scene.instantiate()
	get_tree().current_scene.add_child(pellet)
	pellet.global_position = pos
	pellet.rotation = angle
	if "velocity" in pellet:
		pellet.velocity = Vector2.RIGHT.rotated(angle) * pellet_speed
	if "damage" in pellet:
		pellet.damage = pellet_damage
