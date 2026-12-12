extends CharacterBody2D

@export var speed: float = 600.0
@export var health: float = 200.0
@export var knockback_friction: float = 900.0
@export var dead: bool = false
@export var score_value: int = 100

@onready var hitbox: Area2D = get_node_or_null("Hitbox")
@onready var hit_cooldown_timer: Timer = get_node_or_null("Hitbox/Timer")
@onready var animation: AnimatedSprite2D = $AnimatedSprite2D
@onready var squeak_sfx: AudioStreamPlayer = $"Squeak sfx"
@onready var player_hit_sfx: AudioStreamPlayer = $"Player hit sfx"

var knockback_velocity: Vector2 = Vector2.ZERO
var player: CharacterBody2D = null
var hit_cooldown: float = 0.5
var dmg: float = 10.0
var touching_player: bool = false

var _can_damage_player: bool = true
var _dying: bool = false


func _ready() -> void:
	animation.play("default")
	add_to_group("Enemy")
	_refresh_player_ref()

	if hitbox:
		if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
			hitbox.body_entered.connect(_on_hitbox_body_entered)
		if not hitbox.body_exited.is_connected(_on_hitbox_body_exited):
			hitbox.body_exited.connect(_on_hitbox_body_exited)

	if hit_cooldown_timer:
		hit_cooldown_timer.one_shot = true
		if not hit_cooldown_timer.timeout.is_connected(_on_hit_cooldown_timer_timeout):
			hit_cooldown_timer.timeout.connect(_on_hit_cooldown_timer_timeout)


func _process(_delta: float) -> void:
	if dead or _dying:
		return

	if touching_player and _can_damage_player:
		_can_damage_player = false
		print("damaging player")
		damage_player(dmg)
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

	if player and is_instance_valid(player):
		var direction := (player.global_position - global_position).normalized()
		look_at(player.global_position)
		velocity = direction * speed + knockback_velocity
	else:
		velocity = knockback_velocity

	move_and_slide()


func take_damage(damage: float) -> void:
	if dead or _dying:
		return

	health -= damage
	squeak_sfx.play()
	if health <= 0.0:
		_die()
		return

	modulate = Color(5.0, 5.0, 5.0, 1.0)
	await get_tree().create_timer(0.15).timeout
	if is_instance_valid(self) and not _dying:
		modulate = Color(1.0, 1.0, 1.0, 1.0)


func apply_knockback(force: Vector2) -> void:
	knockback_velocity += force


func damage_player(damage: float) -> void:
	if not player or not is_instance_valid(player):
		_refresh_player_ref()
	if not player or not is_instance_valid(player):
		return
		
	player_hit_sfx.play()

	if "hp" in player:
		player.hp = maxf(float(player.hp) - damage, 0.0)

	player.modulate = Color(4.0, 4.0, 4.0, 1.0)
	await get_tree().create_timer(0.15).timeout
	if is_instance_valid(player):
		player.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _die() -> void:
	if _dying:
		return
	var hud := get_tree().get_first_node_in_group("HUD")
	if not hud and get_tree().current_scene:
		hud = get_tree().current_scene.find_child("*HUD*", true, false)
	if hud and hud.has_method("add_score"):
		hud.add_score(score_value)
	_dying = true
	dead = true
	if hitbox:
		hitbox.set_deferred("monitoring", false)
	modulate = Color(1.0, 0.0, 0.0, 1.0)
	await get_tree().create_timer(0.15).timeout
	if is_instance_valid(self):
		queue_free()


func _refresh_player_ref() -> void:
	player = get_tree().get_first_node_in_group("Player") as CharacterBody2D
	if not player:
		var found := get_tree().current_scene.find_child("Player", true, false) if get_tree().current_scene else null
		if found is CharacterBody2D:
			player = found


func _on_hitbox_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player") or (body is CharacterBody2D and body.name == "Player"):
		print("damage player")
		if body is CharacterBody2D:
			player = body
		touching_player = true


func _on_hitbox_body_exited(body: Node2D) -> void:
	if body == player or body.is_in_group("Player") or body.name == "Player":
		touching_player = false


func _on_hit_cooldown_timer_timeout() -> void:
	_can_damage_player = true
