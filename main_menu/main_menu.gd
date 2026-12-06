
extends CanvasLayer

const FADE_DURATION: float = 2.0

@export_file("*.tscn") var start_scene_path: String = ""

@onready var dark_overlay: ColorRect = $DarkOverlay/ColorRect
@onready var button_container: Control = $Button
@onready var title_container: Control = $Title
@onready var label: Control = get_node_or_null("Volume/Label") as Control
@onready var bgm: AudioStreamPlayer = $BGM


var is_transitioning: bool = false


func _ready() -> void:
	visible = true
	get_tree().paused = false

	# Pastikan overlay berada paling depan.
	dark_overlay.color = Color(0, 0, 0, 0)
	dark_overlay.visible = true
	dark_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Mulai musik Main Menu.
	AudioHelper.enable_loop(bgm)
	bgm.volume_db = 0.0
	bgm.play()


func _on_start_pressed() -> void:
	if is_transitioning:
		return

	if start_scene_path.is_empty():
		push_warning("MainMenu: start_scene_path belum diisi.")
		return

	is_transitioning = true

	$SFX_Click.play()

	# Mencegah tombol ditekan berulang kali.
	button_container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_play_start_animation()



func _play_start_animation() -> void:
	var tween := create_tween()

	# Musik fade out dan layar gelap fade in secara bersamaan.
	tween.set_parallel(true)

	tween.tween_property(
		bgm,
		"volume_db",
		-40.0,
		FADE_DURATION
	)

	tween.tween_property(
		dark_overlay,
		"color:a",
		1.0,
		FADE_DURATION
	)

	# Tunggu sampai transisi selesai.
	tween.set_parallel(false)

	tween.tween_callback(func():
		bgm.stop()
	)

	tween.tween_callback(_change_to_start_scene)


func _change_to_start_scene() -> void:
	get_tree().change_scene_to_file(start_scene_path)


func _on_exit_pressed() -> void:
	if is_transitioning:
		return

	$SFX_Click.play()
	get_tree().quit()
