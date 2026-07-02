class_name Interaction extends Area2D

# ==========================================
# InteractiveTrigger.gd - Scene Interaction Node
# ==========================================
# Manages area interactions, triggering dialog files,
# scene transitions, or picking up items.

@export_category("Narrative Target")
@export_file("*.json") var dialogue_file_path: String = ""
@export var dialogue_start_node: String = "start"

@export_category("Scene Switcher")
@export_file("*.tscn") var target_scene_path: String = ""

@export_category("Item Looting")
@export var loot_item_id: String = ""
@export var loot_sound_effect: String = "res://assets/audio/sfx/pickup.wav"

@export_category("UI Prompt")
@export var prompt_text: String = "Talk [E]"
@export var once_only: bool = false
@export var required_flag: String = ""

var _has_triggered: bool = false

func _ready() -> void:
	# Add node to group so ExplorationPlayer script can detect it
	add_to_group("interactable")
	
	# Hide if required flag was already cleared
	if required_flag != "" and GameManager.get_flag(required_flag, false) == true:
		if once_only:
			disable_trigger()

func interact(player: CharacterBody2D) -> void:
	if once_only and _has_triggered: return
	
	# If trigger requires a specific story flag to be false or true
	if required_flag != "" and GameManager.get_flag(required_flag, false) == true:
		return
		
	_has_triggered = true
	
	# Handle Dialogue execution
	if dialogue_file_path != "":
		DialogueManager.start_dialogue(dialogue_file_path, dialogue_start_node)
		
	# Handle Item pick-up
	elif loot_item_id != "":
		GameManager.add_item(loot_item_id)
		if loot_sound_effect != "":
			AudioManager.play_sfx(loot_sound_effect)
			
		# Disable trigger as item has been successfully picked up
		if once_only:
			GameManager.set_flag("picked_up_" + loot_item_id, true)
			disable_trigger()
			
	# Handle Map Level Transition
	elif target_scene_path != "":
		# Store player's target coordinates in GameState for loading in next map
		GameManager.player_position = Vector2(100.0, 100.0) # Reset or target coords
		SceneManager.fade_to_scene(target_scene_path)

func disable_trigger() -> void:
	monitoring = false
	monitorable = false
	visible = false
	# Clear collision shapes to prevent raycast collision
	for child in get_children():
		if child is CollisionShape2D:
			child.disabled = true
