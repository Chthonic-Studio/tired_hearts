extends CanvasLayer
# Parses dialogue JSON, animates typewriter text, shows character sprites,
# manages branching choice buttons, handles inventory/flag checks, and environmental triggers.

signal dialogue_started()
signal dialogue_ended()

@onready var textbox_panel: Panel = $Control/TextBoxPanel
@onready var speaker_label: Label = $Control/TextBoxPanel/SpeakerLabel
@onready var dialogue_label: RichTextLabel = $Control/TextBoxPanel/DialogueLabel
@onready var choices_container: VBoxContainer = $Control/ChoicesContainer
@onready var character_sprites_container: Control = $Control/CharacterSprites

# Speed of text rendering in characters/sec
@export var text_speed: float = 40.0

var _dialogue_data: Dictionary = {}
var _current_script_key: String = ""
var _current_node_key: String = ""
var _command_index: int = 0
var _is_active: bool = false
var _is_typing: bool = false

# Dictionary storing active visible character sprites in dialogue box
# Key: Character name, Value: TextureRect reference
var _active_sprites: Dictionary = {}

func _ready() -> void:
	$Control.visible = false
	textbox_panel.visible = false
	choices_container.visible = false
	
	# Connect to Global GameState signals if needed
	# e.g., to close dialogue on force load

# --- Start Dialogue Node Chain ---
func start_dialogue(script_file_path: String, start_node: String = "start") -> void:
	var json_file = FileAccess.open(script_file_path, FileAccess.READ)
	if json_file == null:
		print("[DialogueManager] Error loading dialogue file: ", script_file_path)
		return
		
	var json = JSON.new()
	var err = json.parse(json_file.get_as_text())
	if err != OK:
		print("[DialogueManager] Error parsing JSON file: ", json.get_error_message())
		return
		
	_dialogue_data = json.get_data()
	_current_script_key = script_file_path
	_is_active = true
	$Control.visible = true
	
	dialogue_started.emit()
	
	# Turn off player movement input in game scene
	get_tree().paused = true
	
	# Execute first dialogue node
	jump_to_node(start_node)

func jump_to_node(node_name: String) -> void:
	if not _dialogue_data.has(node_name):
		print("[DialogueManager] Missing dialogue node target: ", node_name)
		end_dialogue()
		return
		
	_current_node_key = node_name
	_command_index = 0
	execute_next_command()

# --- Dialogue Command Executor (Instruction Sequencer) ---
func _input(event: InputEvent) -> void:
	if not _is_active: return
	
	# Standard interaction triggers (Space bar, Enter key, or Left-click)
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		get_viewport().set_input_as_handled()
		
		if _is_typing:
			# Fast-forward typing effect (Skip typewriter)
			_is_typing = false
			dialogue_label.visible_characters = -1
		elif choices_container.visible:
			# Choice is present, player must click a choice button to proceed
			return
		else:
			_command_index += 1
			execute_next_command()

func execute_next_command() -> void:
	var commands: Array = _dialogue_data[_current_node_key]
	
	if _command_index >= commands.size():
		# Reached end of node without transition; close dialogue
		end_dialogue()
		return
		
	var cmd: Dictionary = commands[_command_index]
	var cmd_type: String = cmd.get("type", "")
	
	match cmd_type:
		"text":
			handle_text_command(cmd)
			
		"character":
			handle_character_command(cmd)
			
		"background":
			handle_background_command(cmd)
			
		"audio":
			handle_audio_command(cmd)
			
		"choice":
			handle_choice_command(cmd)
			
		"action":
			handle_action_command(cmd)
			
		"effect":
			handle_effect_command(cmd)
			
		"end":
			end_dialogue()

# --- Handlers for Dialogue Commands ---

func handle_text_command(cmd: Dictionary) -> void:
	textbox_panel.visible = true
	var speaker = cmd.get("speaker", "narrator")
	var raw_text = cmd.get("text", "")
	
	# Clean speaker label or make it anonymous for narrator
	if speaker == "narrator":
		speaker_label.text = ""
	else:
		speaker_label.text = speaker
		
	# RichTextLabel parsing tags (e.g. BBCode wave/shake/colors)
	dialogue_label.text = raw_text
	
	# Voice line playback
	if cmd.has("voice"):
		AudioManager.play_voice(cmd["voice"])
		
	# Trigger typewriter tweening effect
	animate_text()

func animate_text() -> void:
	_is_typing = true
	dialogue_label.visible_characters = 0
	
	var text_length = dialogue_label.get_total_character_count()
	var duration = text_length / text_speed
	
	var tween = create_tween()
	tween.tween_property(dialogue_label, "visible_characters", text_length, duration)
	tween.finished.connect(func(): _is_typing = false)

func handle_character_command(cmd: Dictionary) -> void:
	var char_name = cmd.get("name", "")
	var action = cmd.get("action", "show")
	
	if action == "hide":
		if _active_sprites.has(char_name):
			var sprite_rect = _active_sprites[char_name]
			# Smooth slide down and fade out transition
			var tween = create_tween().set_parallel(true)
			tween.tween_property(sprite_rect, "modulate:a", 0.0, 0.4)
			tween.tween_property(sprite_rect, "position:y", sprite_rect.position.y + 100, 0.4)
			tween.chain().tween_callback(func():
				sprite_rect.queue_free()
				_active_sprites.erase(char_name)
				_command_index += 1
				execute_next_command()
			)
		else:
			_command_index += 1
			execute_next_command()
			
	elif action == "show":
		var sprite_path = cmd.get("sprite", "")
		var position = cmd.get("position", "center") # left, right, center
		
		var sprite_rect: TextureRect
		if _active_sprites.has(char_name):
			sprite_rect = _active_sprites[char_name]
			sprite_rect.texture = load(sprite_path) as Texture
			# Fade trigger
			var tween = create_tween()
			tween.tween_property(sprite_rect, "modulate:a", 1.0, 0.2)
			_command_index += 1
			execute_next_command()
		else:
			sprite_rect = TextureRect.new()
			sprite_rect.texture = load(sprite_path) as Texture
			sprite_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
			sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sprite_rect.modulate.a = 0.0 # start transparent
			
			character_sprites_container.add_child(sprite_rect)
			_active_sprites[char_name] = sprite_rect
			
			# Calculate anchor screen positions
			var screen_width = character_sprites_container.size.x
			var target_x = screen_width / 2.0
			
			if position == "left":
				target_x = screen_width * 0.25
			elif position == "right":
				target_x = screen_width * 0.75
				
			sprite_rect.position = Vector2(target_x - (sprite_rect.size.x / 2.0), 150.0)
			
			var tween = create_tween().set_parallel(true)
			tween.tween_property(sprite_rect, "modulate:a", 1.0, 0.4)
			tween.tween_property(sprite_rect, "position:y", 50.0, 0.4)\
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				
			tween.chain().tween_callback(func():
				_command_index += 1
				execute_next_command()
			)

func handle_background_command(cmd: Dictionary) -> void:
	# Usually hooks into a 2D Background node in the level
	var bg_path = cmd.get("path", "")
	var transition = cmd.get("transition", "fade")
	
	# If background node is present, update texture.
	# Simplified transition callback here:
	_command_index += 1
	execute_next_command()

func handle_audio_command(cmd: Dictionary) -> void:
	var track = cmd.get("track", "")
	var action = cmd.get("action", "play_music")
	var fade_time = cmd.get("fade_time", 1.0)
	
	if action == "play_music" and track != "":
		AudioManager.play_music(track, fade_time)
	elif action == "play_sfx" and track != "":
		AudioManager.play_sfx(track)
	elif action == "stop_music":
		AudioManager.stop_music(fade_time)
		
	_command_index += 1
	execute_next_command()

func handle_choice_command(cmd: Dictionary) -> void:
	# Clean choices layout
	for child in choices_container.get_children():
		child.queue_free()
		
	choices_container.visible = true
	var prompt = cmd.get("prompt", "")
	textbox_panel.visible = true
	speaker_label.text = ""
	dialogue_label.text = prompt
	
	var options: Array = cmd.get("options", [])
	
	for opt in options:
		var btn = Button.new()
		btn.text = opt.get("text", "...")
		btn.theme_type_variation = "FlatButton" # Custom theme styles
		
		# Hook selection signal
		btn.pressed.connect(func():
			choices_container.visible = false
			evaluate_choice_branch(opt)
		)
		
		choices_container.add_child(btn)

func evaluate_choice_branch(opt: Dictionary) -> void:
	var condition = opt.get("condition", "")
	var target_node = opt.get("target", "")
	var fallback_node = opt.get("fallback", "")
	
	if condition != "":
		var validated = false
		if condition.begins_with("has_item:"):
			var item_id = condition.split(":")[1]
			validated = GameManager.has_item(item_id)
		elif condition.begins_with("flag_true:"):
			var flag_name = condition.split(":")[1]
			validated = GameManager.get_flag(flag_name, false) == true
			
		if validated:
			jump_to_node(target_node)
		else:
			if fallback_node != "":
				jump_to_node(fallback_node)
			else:
				_command_index += 1
				execute_next_command()
	else:
		jump_to_node(target_node)

func handle_action_command(cmd: Dictionary) -> void:
	var command = cmd.get("command", "")
	var args: Array = cmd.get("args", [])
	
	match command:
		"add_item":
			if args.size() > 0:
				GameManager.add_item(args[0])
		"remove_item":
			if args.size() > 0:
				GameManager.remove_item(args[0])
		"set_flag":
			if args.size() > 1:
				GameManager.set_flag(args[0], args[1])
		"remove_flag":
			if args.size() > 0:
				GameManager.remove_flag(args[0])
		"trigger_transition":
			if args.size() > 0:
				SceneManager.fade_to_scene(args[0])
				end_dialogue()
				return
				
	_command_index += 1
	execute_next_command()

func handle_effect_command(cmd: Dictionary) -> void:
	var style = cmd.get("style", "")
	var duration = cmd.get("duration", 0.5)
	
	if style == "camera_shake":
		# Trigger standard camera shake on the game camera
		var cam = get_viewport().get_camera_2d()
		if cam and cam.has_method("shake"):
			cam.shake(duration)
	elif style == "screen_flash":
		# Create flash canvas layer overlay
		var flash = ColorRect.new()
		flash.color = Color.WHITE
		flash.anchors_preset = Control.PRESET_FULL_RECT
		add_child(flash)
		
		var tween = create_tween()
		tween.tween_property(flash, "modulate:a", 0.0, duration)
		tween.finished.connect(flash.queue_free)
		
	# Proceed along dialogue chain
	_command_index += 1
	execute_next_command()

# --- Close Dialogue Scene ---
func end_dialogue() -> void:
	_is_active = false
	$Control.visible = false
	textbox_panel.visible = false
	choices_container.visible = false
	
	# Safely clear visual character assets
	for key in _active_sprites:
		_active_sprites[key].queue_free()
	_active_sprites.clear()
	
	# Resume game node loops
	get_tree().paused = false
	
	dialogue_ended.emit()
