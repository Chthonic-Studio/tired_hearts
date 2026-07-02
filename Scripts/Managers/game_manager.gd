extends Node

# ==========================================
# GameState.gd - Global Save/Load & State Manager
# ==========================================
# Manages inventory, narrative flags, active chapter scene paths,
# and player coordinates. Fully saves and loads states to/from disk.

# Signals to notify the rest of the game when states change
signal inventory_changed(new_inventory: Array)
signal flag_changed(flag_name: String, value)
signal game_loaded()

const SAVE_DIR := "user://saves/"
const SAVE_FILE_NAME := "save_slot_%d.sav"

# --- Persistent Data Schema ---
var inventory: Array[String] = []
var flags: Dictionary = {}
var current_scene_path: String = "res://scenes/chapter_1_sanctuary.tscn"
var player_position: Vector2 = Vector2.ZERO

func _ready() -> void:
	# Ensure the save directory exists on the user's OS filesystem
	var dir = DirAccess.open("user://")
	if not dir.dir_exists(SAVE_DIR):
		dir.make_dir(SAVE_DIR)

# --- Inventory Utilities ---
func add_item(item_id: String) -> void:
	if not inventory.has(item_id):
		inventory.append(item_id)
		inventory_changed.emit(inventory)
		print("[GameState] Added item: ", item_id)

func remove_item(item_id: String) -> void:
	if inventory.has(item_id):
		inventory.erase(item_id)
		inventory_changed.emit(inventory)
		print("[GameState] Removed item: ", item_id)

func has_item(item_id: String) -> bool:
	return inventory.has(item_id)

# --- Flag Utilities ---
func set_flag(flag_name: String, value) -> void:
	flags[flag_name] = value
	flag_changed.emit(flag_name, value)
	print("[GameState] Flag set: ", flag_name, " = ", value)

func get_flag(flag_name: String, default_value = null):
	if flags.has(flag_name):
		return flags[flag_name]
	return default_value

func remove_flag(flag_name: String) -> void:
	if flags.has(flag_name):
		flags.erase(flag_name)
		flag_changed.emit(flag_name, null)

# --- Save & Load System (JSON Serialization) ---
func save_game(slot_id: int) -> bool:
	var save_path = SAVE_DIR + (SAVE_FILE_NAME % slot_id)
	
	# Structure the data dictionary
	var save_data := {
		"inventory": inventory,
		"flags": flags,
		"current_scene_path": current_scene_path,
		"player_position": {
			"x": player_position.x,
			"y": player_position.y
		},
		"timestamp": Time.get_datetime_string_from_system()
	}
	
	# Convert dictionary to JSON string
	var json_string = JSON.stringify(save_data)
	if json_string == "":
		print("[GameState] Error: Could not stringify save dictionary!")
		return false
		
	# Write to disk
	var file = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		print("[GameState] Save failed with file error: ", FileAccess.get_open_error())
		return false
		
	file.store_line(json_string)
	file.close()
	print("[GameState] Game successfully saved to slot: ", slot_id)
	return true

func load_game(slot_id: int) -> bool:
	var save_path = SAVE_DIR + (SAVE_FILE_NAME % slot_id)
	
	if not FileAccess.file_exists(save_path):
		print("[GameState] Load failed: File does not exist: ", save_path)
		return false
		
	var file = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		print("[GameState] Load failed with file error: ", FileAccess.get_open_error())
		return false
		
	var json_string = file.get_as_text()
	file.close()
	
	# Parse JSON data
	var json = JSON.new()
	var error = json.parse(json_string)
	if error != OK:
		print("[GameState] JSON Parse Error: ", json.get_error_message(), " on line ", json.get_error_line())
		return false
		
	var data = json.get_data()
	if typeof(data) != TYPE_DICTIONARY:
		print("[GameState] Loaded data is not a valid dictionary structure")
		return false
		
	# Restore states safely
	inventory.clear()
	for item in data.get("inventory", []):
		inventory.append(String(item))
		
	flags = data.get("flags", {})
	current_scene_path = data.get("current_scene_path", "res://scenes/chapter_1_sanctuary.tscn")
	
	var pos_dict = data.get("player_position", {"x": 0.0, "y": 0.0})
	player_position = Vector2(pos_dict.get("x", 0.0), pos_dict.get("y", 0.0))
	
	# Emit notification signals
	inventory_changed.emit(inventory)
	game_loaded.emit()
	print("[Game Manager] Game successfully loaded from slot: ", slot_id)
	
	# Trigger the actual scene transition to the loaded scene
	if Engine.get_main_loop().current_scene.scene_file_path != current_scene_path:
		SceneManager.fade_to_scene(current_scene_path)
		
	return true

func get_save_details(slot_id: int) -> Dictionary:
	var save_path = SAVE_DIR + (SAVE_FILE_NAME % slot_id)
	if not FileAccess.file_exists(save_path):
		return {}
		
	var file = FileAccess.open(save_path, FileAccess.READ)
	if file == null: return {}
	
	var json = JSON.new()
	if json.parse(file.get_as_text()) == OK:
		var data = json.get_data()
		if typeof(data) == TYPE_DICTIONARY:
			return {
				"exists": true,
				"timestamp": data.get("timestamp", "Unknown"),
				"scene": data.get("current_scene_path", "Unknown Scene"),
				"items_count": data.get("inventory", []).size()
			}
	return {}
