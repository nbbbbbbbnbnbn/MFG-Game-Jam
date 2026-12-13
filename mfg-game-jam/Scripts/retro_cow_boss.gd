extends CharacterBody2D

@export_group("Mouse Summon")
@export var mouse_scene: PackedScene
@export var summon_interval: float = 6.5
@export var mice_per_summon: int = 3
@export var max_active_mice: int = 12

@export_group("Big Bullet Attack")
@export var big_bullet_scene: PackedScene
@export var bullet_interval: float = 4.2
@export var big_bullet_speed: float = 520.0
@export var big_bullet_damage: float = 25.0
@export var big_bullet_scale: Vector2 = Vector2(2.8, 2.8)

@export var speed: float = 1000.0
@export var charge_speed: float = 1500.0
@export var max_health: float = 2500.0
@export var health: float = max_health
@export var knockback_resistance: float = 0.25
@export var knockback_friction: float = 1100.0
@export var score_value: int = 1000
@export var contact_damage: float = 20.0
@export var hit_cooldown: float = 0.5
@export var charge_interval: float = 3.2
@export var charge_windup: float = 0.55
@export var charge_duration: float = 0.45

signal boss_defeated

@onready var hitbox: Area2D = get_node_or_null("Hitbox")
@onready var hit_cooldown_timer: Timer = get_node_or_null("Hitbox/Timer")
@onready var player_hit_sfx: AudioStreamPlayer = get_node_or_null("Player Hit SFX")
@onready var big_bullet_fire_sfx: AudioStreamPlayer = get_node_or_null("Big Bullet Fire SFX")
@onready var animations: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var boss_hit_sfx: AudioStreamPlayer = get_node_or_null("Boss Hit SFX")

enum State { CHASE, WINDUP, CHARGE }

var state: State = State.CHASE
var knockback_velocity: Vector2 = Vector2.ZERO
var player: CharacterBody2D
var touching_player: bool = false
var dead: bool = false
var _summon_timer: float = 3.5
var _bullet_timer: float = 2.5

var _can_damage_player: bool = true
var _dying: bool = false
var _is_shooting: bool = false
var _shoot_anim_id: int = 0
var _state_timer: float = 0.0
var _charge_dir: Vector2 = Vector2.RIGHT
var _base_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	add_to_group("Enemy")
	add_to_group("Boss")
	_base_scale = scale
	_state_timer = charge_interval
	_refresh_player_ref()

	if animations and not animations.animation_finished.is_connected(_on_animation_finished):
		animations.animation_finished.connect(_on_animation_finished)

	if hitbox:
		if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
			hitbox.body_entered.connect(_on_hitbox_body_entered)
		if not hitbox.body_exited.is_connected(_on_hitbox_body_exited):
			hitbox.body_exited.connect(_on_hitbox_body_exited)

	if hit_cooldown_timer:
		hit_cooldown_timer.one_shot = true
		if not hit_cooldown_timer.timeout.is_connected(_on_timer_timeout):
			hit_cooldown_timer.timeout.connect(_on_timer_timeout)


func _process(_delta: float) -> void:
	if player:
		if player.global_position.x < global_position.x and scale.x > 0:
			global_scale.x = absf(scale.x) * -1
		elif player.global_position.x >= global_position.x and scale.x < 0:
			global_scale.x = abs(scale.x)

	if dead or _dying:
		return

	if touching_player and _can_damage_player:
		if player_hit_sfx:
			player_hit_sfx.play()
		_can_damage_player = false
		damage_player(contact_damage)
		if hit_cooldown_timer:
			hit_cooldown_timer.start(hit_cooldown)


func _physics_process(delta: float) -> void:
	if _dying:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if health <= 0.0:
		_die()
		return

	if not player or not is_instance_valid(player):
		_refresh_player_ref()

	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	_state_timer = maxf(_state_timer - delta, 0.0)

	match state:
		State.CHASE:
			if animations and not _is_shooting:
				animations.play("Running")

			_summon_timer -= delta
			if _summon_timer <= 0.0:
				_summon_timer = summon_interval
				_summon_mice()

			_bullet_timer -= delta
			if _bullet_timer <= 0.0:
				_bullet_timer = bullet_interval
				_start_shooting()

			if player and is_instance_valid(player):
				var to_player := player.global_position - global_position
				look_at(player.global_position)
				velocity = to_player.normalized() * speed + knockback_velocity
			else:
				velocity = knockback_velocity

			if _state_timer <= 0.0 and player and is_instance_valid(player):
				_is_shooting = false
				state = State.WINDUP
				_state_timer = charge_windup
				_charge_dir = (player.global_position - global_position).normalized()
				look_at(global_position + _charge_dir)
				modulate = Color(1.6, 1.3, 0.4, 1.0)

		State.WINDUP:
			velocity = knockback_velocity * 0.4
			scale = _base_scale * 1.12
			if _state_timer <= 0.0:
				state = State.CHARGE
				_state_timer = charge_duration
				scale = _base_scale * Vector2(1.18, 0.9)
				modulate = Color(1.8, 0.6, 0.4, 1.0)

		State.CHARGE:
			if animations:
				animations.play("Spin")
			velocity = _charge_dir * charge_speed + knockback_velocity
			if _state_timer <= 0.0:
				state = State.CHASE
				_state_timer = charge_interval
				scale = _base_scale
				modulate = Color(1.0, 1.0, 1.0, 1.0)

	move_and_slide()


func _start_shooting() -> void:
	_shoot_anim_id += 1
	var current_id := _shoot_anim_id
	_is_shooting = true

	if animations and animations.sprite_frames and animations.sprite_frames.has_animation("Shooting"):
		animations.play("Shooting")

	_fire_big_bullet()

	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(self) and _shoot_anim_id == current_id and _is_shooting:
		_is_shooting = false
		if state == State.CHASE and animations and not _dying and not dead:
			animations.play("Running")


func _on_animation_finished() -> void:
	if animations and animations.animation == "Shooting":
		_shoot_anim_id += 1
		_is_shooting = false
		if state == State.CHASE and not _dying and not dead:
			animations.play("Running")


func _fire_big_bullet() -> void:
	if not big_bullet_scene or not player or not is_instance_valid(player):
		return

	var parent_node := get_tree().current_scene if get_tree().current_scene else get_parent()
	var bullet := big_bullet_scene.instantiate() as Node2D
	if not bullet:
		return
		
	big_bullet_fire_sfx.play()

	parent_node.add_child(bullet)
	bullet.global_position = global_position
	bullet.scale = big_bullet_scale

	var dir := (player.global_position - global_position).normalized()
	bullet.rotation = dir.angle()
	if "velocity" in bullet:
		bullet.velocity = dir * big_bullet_speed
	if "damage" in bullet:
		bullet.damage = big_bullet_damage


func take_damage(damage: float) -> void:
	if dead or _dying:
		return

	health -= damage
	boss_hit_sfx.play()
	if health <= 0.0:
		_die()
		return

	modulate = Color(4.0, 4.0, 4.0, 1.0)
	await get_tree().create_timer(0.12).timeout
	if is_instance_valid(self) and not _dying and state != State.WINDUP:
		modulate = Color(1.8, 0.6, 0.4, 1.0) if state == State.CHARGE else Color.WHITE


func _summon_mice() -> void:
	if not mouse_scene or not get_tree().current_scene:
		return

	var existing := get_tree().get_nodes_in_group("Enemy").size() - 1 # exclude boss
	var to_spawn := mini(mice_per_summon, max_active_mice - existing)
	if to_spawn <= 0:
		return

	for i in range(to_spawn):
		var mouse := mouse_scene.instantiate()
		get_tree().current_scene.add_child(mouse)
		var angle := (TAU / float(to_spawn)) * float(i) + randf_range(-0.3, 0.3)
		mouse.global_position = global_position + Vector2.RIGHT.rotated(angle) * 110.0


func apply_knockback(force: Vector2) -> void:
	knockback_velocity += force * knockback_resistance


func damage_player(damage: float) -> void:
	if not player or not is_instance_valid(player):
		_refresh_player_ref()
	if not player or not is_instance_valid(player):
		return

	if "hp" in player:
		player.hp = maxf(float(player.hp) - damage, 0.0)

	player.modulate = Color(4.0, 4.0, 4.0, 1.0)
	await get_tree().create_timer(0.15).timeout
	if is_instance_valid(player):
		player.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _die() -> void:
	if _dying:
		return
	_dying = true
	dead = true

	var hud := get_tree().get_first_node_in_group("HUD")
	if not hud and get_tree().current_scene:
		hud = get_tree().current_scene.find_child("*HUD*", true, false)
	if hud:
		if hud.has_method("add_score"):
			hud.add_score(score_value)
		if hud.has_method("complete_boss_victory"):
			hud.complete_boss_victory()

	boss_defeated.emit()
	if hitbox:
		hitbox.set_deferred("monitoring", false)
	scale = _base_scale
	modulate = Color(1.0, 0.0, 0.0, 1.0)
	await get_tree().create_timer(0.25).timeout
	if is_instance_valid(self):
		queue_free()


func _refresh_player_ref() -> void:
	player = get_tree().get_first_node_in_group("Player") as CharacterBody2D
	if not player and get_tree().current_scene:
		var found := get_tree().current_scene.find_child("Player", true, false)
		if found is CharacterBody2D:
			player = found


func _on_hitbox_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player") or (body is CharacterBody2D and body.name == "Player"):
		if body is CharacterBody2D:
			player = body
		touching_player = true


func _on_hitbox_body_exited(body: Node2D) -> void:
	if body == player or body.is_in_group("Player") or body.name == "Player":
		touching_player = false


func _on_timer_timeout() -> void:
	_can_damage_player = true
