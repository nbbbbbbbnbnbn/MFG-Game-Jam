extends CharacterBody2D

@export_group("Recoil & Wall Physics")
@export var friction: float = 280.0
@export var wall_bounce: float = 0.75

@export_group("Mouse Aim & Recoil Kick")
@export var aim_turn_speed: float = 7.0
@export var aim_angular_drag: float = 5.0
@export var body_recoil_kick: float = 2.5

@export_group("ODM Grapple Swing")
@export var hook_max_range: float = 1200.0
@export var hook_spread_angle_deg: float = 8.0
@export var hook_pull_speed: float = 1350.0
@export var hook_reel_speed: float = 520.0
@export var hook_swing_boost: float = 560.0
@export var hook_recoil_multiplier: float = 1.9
@export var hook_recoil_grace_time: float = 0.16
@export var hook_stop_distance: float = 24.0
@export var hook_cooldown: float = 0.6
@export var hook_whiff_duration: float = 0.14
@export_flags_2d_physics var hook_collision_mask: int = 1

var aim_angular_velocity: float = 0.0
var max_hp: float = 100.0
var hp: float = 100.0

var _hook_active: bool = false
var _hook_target: Node2D = null
var _hook_point: Vector2 = Vector2.ZERO
var _hook_rope_length: float = 0.0
var _hook_cooldown_left: float = 0.0
var _hook_whiff_left: float = 0.0
var _hook_kick_grace_left: float = 0.0

@onready var gun_pivot: Node2D = $"Shotgun Pivot"
@onready var hook_line: Line2D = $"Shotgun Pivot/HookLine"
@onready var grapple_sfx: AudioStreamPlayer = $"Grapple sfx"

func _physics_process(delta: float) -> void:
	if _hook_cooldown_left > 0.0:
		_hook_cooldown_left = max(_hook_cooldown_left - delta, 0.0)

	if _hook_kick_grace_left > 0.0:
		_hook_kick_grace_left = max(_hook_kick_grace_left - delta, 0.0)

	if _hook_whiff_left > 0.0:
		_hook_whiff_left = max(_hook_whiff_left - delta, 0.0)
		if _hook_whiff_left <= 0.0 and not _hook_active:
			_hook_point = Vector2.ZERO

	if Input.is_action_just_pressed("grapple"):
		if not _hook_active and _hook_cooldown_left <= 0.0:
			_fire_hook()
	if not Input.is_action_pressed("grapple"):
		_release_hook()

	if _hook_active:
		if _hook_target != null:
			if not is_instance_valid(_hook_target) or ("dead" in _hook_target and _hook_target.dead):
				_release_hook()
		var anchor := _get_hook_anchor()
		if anchor == Vector2.INF:
			_release_hook()
		else:
			_hook_point = anchor
			var offset := global_position - anchor
			var dist := offset.length()
			if dist <= hook_stop_distance and _hook_kick_grace_left <= 0.0:
				velocity = Vector2.ZERO
			else:
				var safe_dist := maxf(dist, 0.001)
				var to_anchor := -offset / safe_dist
				var tangent := Vector2(-to_anchor.y, to_anchor.x)
				var tangent_speed := velocity.dot(tangent)
				if absf(tangent_speed) < 120.0:
					var sign_dir := 1.0 if tangent_speed >= 0.0 else -1.0
					velocity += tangent * sign_dir * hook_swing_boost * delta

				if _hook_kick_grace_left <= 0.0:
					_hook_rope_length = max(hook_stop_distance, min(_hook_rope_length, dist) - hook_reel_speed * delta)
					var radial_vel := velocity.dot(to_anchor)
					var desired_radial := maxf(radial_vel, hook_pull_speed * 0.65)
					velocity += to_anchor * (desired_radial - radial_vel)

					var next_offset := (global_position + velocity * delta) - anchor
					if next_offset.length() > _hook_rope_length:
						var rope_dir := next_offset.normalized()
						var outward_speed := velocity.dot(rope_dir)
						if outward_speed > 0.0:
							velocity -= rope_dir * outward_speed
				else:
					var next_dist := (global_position + velocity * delta - anchor).length()
					_hook_rope_length = clampf(next_dist, hook_stop_distance, hook_max_range * 1.5)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	if gun_pivot:
		var target_angle := (get_global_mouse_position() - gun_pivot.global_position).angle()
		var desired_angle := rotate_toward(gun_pivot.rotation, target_angle, aim_turn_speed * delta)
		gun_pivot.rotation = desired_angle + aim_angular_velocity * delta
		aim_angular_velocity = move_toward(aim_angular_velocity, 0.0, aim_angular_drag * delta)

	var collision := move_and_collide(velocity * delta)
	if collision and not _hook_active:
		velocity = velocity.bounce(collision.get_normal()) * wall_bounce

	_update_hook_line()


func _fire_hook() -> void:
	grapple_sfx.play()
	_hook_cooldown_left = hook_cooldown
	var aim_angle := gun_pivot.global_rotation if gun_pivot else rotation
	var origin := hook_line.global_position if hook_line else global_position
	var spread_rad := deg_to_rad(hook_spread_angle_deg)
	var angles := [aim_angle, aim_angle - spread_rad, aim_angle + spread_rad]

	var space_state := get_world_2d().direct_space_state
	var fallback_wall_hit: Dictionary = {}

	for angle in angles:
		var dir := Vector2.RIGHT.rotated(angle)
		var end_pos := origin + dir * hook_max_range
		var query := PhysicsRayQueryParameters2D.create(origin, end_pos, hook_collision_mask, [self])
		var hit := space_state.intersect_ray(query)
		if hit:
			var collider: Object = hit.collider
			var enemy_node := _find_enemy_node(collider)
			if enemy_node:
				_hook_active = true
				_hook_target = enemy_node
				_hook_point = enemy_node.global_position
				_hook_rope_length = global_position.distance_to(_hook_point)
				_hook_whiff_left = 0.0
				return
			if fallback_wall_hit.is_empty() and collider is Node2D:
				fallback_wall_hit = hit

	if not fallback_wall_hit.is_empty():
		_hook_active = true
		_hook_target = null
		_hook_point = fallback_wall_hit.position
		_hook_rope_length = global_position.distance_to(_hook_point)
		_hook_whiff_left = 0.0
		return

	_hook_active = false
	_hook_target = null
	_hook_point = origin + Vector2.RIGHT.rotated(aim_angle) * hook_max_range
	_hook_whiff_left = hook_whiff_duration


func _find_enemy_node(node: Object) -> Node2D:
	var current := node
	while current:
		if current is Node2D and current.is_in_group("Enemy"):
			return current as Node2D
		current = current.get_parent()
	return null


func _get_hook_anchor() -> Vector2:
	if _hook_target != null:
		if not is_instance_valid(_hook_target) or _hook_target.is_queued_for_deletion():
			_release_hook()
			return Vector2.INF
		return _hook_target.global_position
	return _hook_point


func _release_hook() -> void:
	_hook_active = false
	_hook_target = null
	_hook_kick_grace_left = 0.0
	if _hook_whiff_left <= 0.0:
		_hook_point = Vector2.ZERO


func _update_hook_line() -> void:
	if not hook_line:
		return
	if _hook_active or _hook_whiff_left > 0.0:
		var anchor := _get_hook_anchor()
		if anchor == Vector2.INF:
			hook_line.visible = false
			return
		hook_line.visible = true
		hook_line.clear_points()
		hook_line.add_point(Vector2.ZERO)
		hook_line.add_point(hook_line.to_local(anchor))
	else:
		hook_line.visible = false


func apply_recoil(recoil_force: float, aim_kick: float = 0.0) -> void:
	var aim_angle := gun_pivot.rotation if gun_pivot else rotation
	var backward_dir := -Vector2.RIGHT.rotated(aim_angle)
	var mult := hook_recoil_multiplier if _hook_active else 1.0

	if _hook_active:
		_hook_kick_grace_left = hook_recoil_grace_time

	velocity += backward_dir * recoil_force * mult
	if aim_kick == 0.0:
		aim_kick = body_recoil_kick * (1.0 if randf() > 0.5 else -1.0)
	aim_angular_velocity += aim_kick
