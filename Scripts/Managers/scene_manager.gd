extends Node

var _canvas_layer: CanvasLayer
var _color_rect: ColorRect

func _ready() -> void:
	# Since this Autoload extends Node, we dynamically add a CanvasLayer 
	# to hold our full screen overlay and control its sorting layer.
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.layer = 100 # Put on top of all visual scenes
	add_child(_canvas_layer)
	
	_color_rect = ColorRect.new()
	_color_rect.color = Color.BLACK
	_color_rect.anchors_preset = Control.PRESET_FULL_RECT
	_color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_color_rect.modulate.a = 0.0 # Initially invisible
	
	_canvas_layer.add_child(_color_rect)

func fade_to_scene(target_scene_path: String, fade_time: float = 0.8) -> void:
	# Ignore input events during transition
	_color_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# Fade out
	var tween = create_tween()
	tween.tween_property(_color_rect, "modulate:a", 1.0, fade_time)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		
	# Change scene while blacked out
	tween.tween_callback(func():
		var err = get_tree().change_scene_to_file(target_scene_path)
		if err != OK:
			print("[SceneManager] Error loading target scene: ", err)
		else:
			GameManager.current_scene_path = target_scene_path
	)
	
	# Fade in
	tween.tween_property(_color_rect, "modulate:a", 0.0, fade_time)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		
	# Restore inputs
	tween.chain().tween_callback(func():
		_color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	)
