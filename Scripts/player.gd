class_name Player extends CharacterBody2D

# ==========================================
# ExplorationPlayer.gd - Topdown RPG Controller
# ==========================================
# Manages smooth 2D movement and interactive prompt detection.
# Stops inputs when dialogue is running.

@export var move_speed: float = 180.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var raycast: RayCast2D = $RayCast2D
@onready var interaction_prompt: Label = $InteractionPrompt # Floating key label

var _input_direction := Vector2.ZERO
var _facing_direction := Vector2.DOWN
var _active_trigger: Area2D = null

func _ready() -> void:
	interaction_prompt.visible = false
	
	# Save starting coordinates into persistent state
	GameManager.player_position = global_position
	
	# Connect to save loading notifier to update positions
	GameManager.game_loaded.connect(_on_game_loaded)

func _on_game_loaded() -> void:
	global_position = GameManager.player_position

func _physics_process(_delta: float) -> void:
	# Avoid movement processing while dialogue UI is focused (Tree paused)
	if get_tree().paused:
		velocity = Vector2.ZERO
		return
		
	# Gather directional inputs
	_input_direction = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down").normalized()
	
	# Apply velocities and move
	velocity = _input_direction * move_speed
	move_and_slide()
	
	# Update player position tracking in save state
	GameManager.player_position = global_position
	
	# Manage facing direction and animation state
	update_animations()
	
	# Update Raycast checking direction to match face direction
	if _input_direction != Vector2.ZERO:
		_facing_direction = _input_direction.round()
		raycast.target_position = _facing_direction * 24.0
		
	check_interactions()

func update_animations() -> void:
	if velocity == Vector2.ZERO:
		sprite.play("idle_" + get_direction_string(_facing_direction))
	else:
		sprite.play("walk_" + get_direction_string(_facing_direction))

func get_direction_string(dir: Vector2) -> String:
	if abs(dir.x) > abs(dir.y):
		return "right" if dir.x > 0 else "left"
	else:
		return "down" if dir.y > 0 else "up"

# --- Runic Interactivity Sweeper ---
func check_interactions() -> void:
	if raycast.is_colliding():
		var collider = raycast.get_collider()
		# Check if colliding with an interactive trigger node
		if collider and collider.is_in_group("interactable"):
			_active_trigger = collider as Area2D
			interaction_prompt.text = _active_trigger.prompt_text
			interaction_prompt.visible = true
			return
			
	# If no collider is hit, hide floating interaction label
	_active_trigger = null
	interaction_prompt.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused: return
	
	# Trigger interaction on keypress (e.g. 'E' key or 'ui_accept')
	if event.is_action_pressed("interact") and _active_trigger != null:
		if _active_trigger.has_method("interact"):
			_active_trigger.interact(self)
			get_viewport().set_input_as_handled()
