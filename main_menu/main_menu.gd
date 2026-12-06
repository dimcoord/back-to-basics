
extends CanvasLayer

const FADE_DURATION: float = 0.8

@export_file("*.tscn") var start_scene_path: String = ""

@onready var background: TextureRect = $Background
@onready var dark_overlay: ColorRect = $DarkOverlay/ColorRect

@onready var button_container: Control = $Button
@onready var title_container: Control = $Title
@onready var label: Control = get_node_or_null("Volume/Label") as Control


func _ready() -> void:
	visible = true
	get_tree().paused = false


func _on_start_pressed() -> void:
	print("START BUTTON PRESSED")
	$SFX_Click.play()

	if start_scene_path.is_empty():
		push_warning("MainMenu: start_scene_path belum diisi.")
		return

	# Mencegah tombol ditekan berulang kali.
	button_container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_play_start_animation()


func _play_start_animation() -> void:

	var tween := create_tween()

	# Tahap 1: Fade out UI secara bersamaan.
	tween.set_parallel(true)

	tween.tween_property(
		button_container,
		"modulate:a",
		0.0,
		FADE_DURATION
	)

	tween.tween_property(
		title_container,
		"modulate:a",
		0.0,
		FADE_DURATION
	)

	if is_instance_valid(label):
		tween.tween_property(
			label,
			"modulate:a",
			0.0,
			FADE_DURATION
		)

	# Tahap 2: Fade out DarkOverlay.
	tween.set_parallel(false)

	tween.tween_property(
		dark_overlay,
		"color:a",
		0.0,
		FADE_DURATION
	)

	# Tahap 3: Pindah scene setelah semua animasi selesai.
	tween.tween_callback(_change_to_start_scene)

func _change_to_start_scene() -> void:
	get_tree().change_scene_to_file(start_scene_path)


func _on_exit_pressed() -> void:
	$SFX_Click.play()
	get_tree().quit()
