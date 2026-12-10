extends CharacterBody2D

@export var speed: float = 600.0
@export var health: float = 200.0
@export var knockback_friction: float = 900.0
@export var dead = false

@onready var hitbox : Area2D = $Hitbox
@onready var hit_cooldown_timer : Timer = $Hitbox/Timer

var knockback_velocity: Vector2 = Vector2.ZERO
var player: CharacterBody2D
var hit_cooldown = 0.5
var dmg = 10
var touching_player = false

func _ready() -> void:
	player = get_tree().get_first_node_in_group("Player") as CharacterBody2D
	add_to_group("Enemy")

func _process(_delta: float) -> void:
	if touching_player:
		print("damaging player")
		damage_player(dmg)
		hit_cooldown_timer.start(hit_cooldown)

func _physics_process(delta: float) -> void:
	if health <= 0.0:
		dead = true
		modulate = Color(1.0, 0.0, 0.0, 1.0)
		await  get_tree().create_timer(0.15).timeout
		modulate = Color(1.0, 1.0, 1.0)
		queue_free()
		return

	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)

	if player:
		var direction := (player.global_position - global_position).normalized()
		look_at(player.global_position)
		velocity = direction * speed + knockback_velocity
	else:
		velocity = knockback_velocity

	move_and_slide()


func take_damage(damage: float) -> void:
	health -= damage
	modulate = Color(5.0, 5.0, 5.0) 
		
	await get_tree().create_timer(0.15).timeout
	modulate = Color(1.0, 1.0, 1.0)
	

func apply_knockback(force: Vector2) -> void:
	knockback_velocity += force

func damage_player(damage: float) -> void:
	player.hp -= damage
	player.modulate = Color(4.0, 4.0, 4.0)
	await get_tree().create_timer(0.15).timeout
	player.modulate = Color(1.0, 1.0, 1.0)


func _on_hitbox_body_entered(body: Node2D) -> void:\
	if body.is_in_group("Player") or body is CharacterBody2D and body.name == "Player":
		print("damage player")
		touching_player = true


func _on_hitbox_body_exited(body: Node2D) -> void:
	if body.is_in_group("Player") or body is CharacterBody2D and body.name == "Player":
		touching_player = false
