extends Node

# ==========================================
# AudioManager.gd - Audio Controller & Crossfader
# ==========================================
# Manages independent audio buses for BGM, SFX, and Dialog Voices.
# Features a dual-player music crossfader using Godot 4 Tweens.

var _bgm_player_a: AudioStreamPlayer
var _bgm_player_b: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer

var _active_bgm_player: AudioStreamPlayer
var _current_bgm_track: String = ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS # Ensure audio plays while game is paused
	
	# Initialize AudioStreamPlayers
	_bgm_player_a = AudioStreamPlayer.new()
	_bgm_player_b = AudioStreamPlayer.new()
	_sfx_player = AudioStreamPlayer.new()
	_voice_player = AudioStreamPlayer.new()
	
	# Set up standard audio buses (can be created in Audio Tab at bottom of editor)
	_bgm_player_a.bus = &"Music"
	_bgm_player_b.bus = &"Music"
	_sfx_player.bus = &"SFX"
	_voice_player.bus = &"Voice"
	
	# Append nodes to this Autoload
	add_child(_bgm_player_a)
	add_child(_bgm_player_b)
	add_child(_sfx_player)
	add_child(_voice_player)
	
	_active_bgm_player = _bgm_player_a

# --- Play Background Music with Crossfading ---
func play_music(stream_path: String, fade_time: float = 1.0) -> void:
	if _current_bgm_track == stream_path:
		return # Already playing this track
		
	var stream = load(stream_path) as AudioStream
	if stream == null:
		print("[AudioManager] Error loading audio track: ", stream_path)
		return
		
	_current_bgm_track = stream_path
	
	# Identify active and inactive music channels
	var incoming_player = _bgm_player_b if _active_bgm_player == _bgm_player_a else _bgm_player_a
	var outgoing_player = _active_bgm_player
	
	_active_bgm_player = incoming_player
	incoming_player.stream = stream
	incoming_player.volume_db = -80.0 # Start completely silent
	incoming_player.play()
	
	# Create tween for smooth crossfade
	var tween = create_tween().set_parallel(true)
	tween.tween_property(incoming_player, "volume_db", 0.0, fade_time)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(outgoing_player, "volume_db", -80.0, fade_time)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		
	# Stop the outgoing stream when the transition finishes
	tween.chain().tween_callback(outgoing_player.stop)
	print("[AudioManager] Crossfading music to: ", stream_path)

# --- Stop Music ---
func stop_music(fade_time: float = 1.0) -> void:
	_current_bgm_track = ""
	var tween = create_tween()
	tween.tween_property(_active_bgm_player, "volume_db", -80.0, fade_time)\
		.set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_active_bgm_player.stop)

# --- Play Sound Effects ---
func play_sfx(stream_path: String, pitch_variance: float = 0.0) -> void:
	var stream = load(stream_path) as AudioStream
	if stream == null: return
	
	# Create temporary player for overlapping sound effects
	var temp_player = AudioStreamPlayer.new()
	temp_player.stream = stream
	temp_player.bus = &"SFX"
	
	if pitch_variance > 0.0:
		temp_player.pitch_scale = randf_range(1.0 - pitch_variance, 1.0 + pitch_variance)
		
	add_child(temp_player)
	temp_player.play()
	
	# Safely free the node when the sound is finished playing
	temp_player.finished.connect(func(): temp_player.queue_free())

# --- Play Dialogue Voice Overs ---
func play_voice(stream_path: String) -> void:
	var stream = load(stream_path) as AudioStream
	if stream == null: return
	
	_voice_player.stop()
	_voice_player.stream = stream
	_voice_player.play()
