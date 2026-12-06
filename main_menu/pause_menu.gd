extends CanvasLayer

signal game_paused
signal game_resumed
signal game_exited

var _in_settings: bool = false

@onready var _sfx_click: AudioStreamPlayer = get_node_or_null("SFX_Click") as AudioStreamPlayer
@onready var _main_panel: Control = $ColorRect/Main
@onready var _settings_panel: Control = get_node_or_null("Settings") as Control

func _ready() -> void:
	visible = false
	get_tree().paused = false

func toggle_pause() -> void:
	_play_click()

	if _in_settings:
		_close_settings()

	visible = not visible
	get_tree().paused = visible

	if visible:
		game_paused.emit()
	else:
		game_resumed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		toggle_pause()

func _on_resume_pressed() -> void:
	toggle_pause()

func _on_main_menu_pressed() -> void:
	_play_click()
	visible = false
	get_tree().paused = false
	game_exited.emit()

func _on_setting_pressed() -> void:
	if _settings_panel == null:
		return
	_play_click()
	_settings_panel.visible = true
	_main_panel.visible = false
	_in_settings = true

func _on_confirm_pressed() -> void:
	_play_click()
	_close_settings()

func _close_settings() -> void:
	_in_settings = false
	if _settings_panel == null:
		return
	_settings_panel.visible = false
	_main_panel.visible = true

func _play_click() -> void:
	if _sfx_click != null:
		_sfx_click.play()
