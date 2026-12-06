extends CanvasLayer

const ZOOM_DURATION: float = 3.0
const ZOOM_FACTOR: float = 3.0

@export_file("*.tscn") var start_scene_path: String = ""

@onready var background: TextureRect = $Background
@onready var button_container: Control = $Button
@onready var title_container: Control = $Title
@onready var label: Control = get_node_or_null("Volume/Label") as Control

func _ready() -> void:
	visible = true
	get_tree().paused = false

func _on_start_pressed() -> void:
	$SFX_Click.play()

	if start_scene_path.is_empty():
		push_warning("MainMenu: start_scene_path belum diisi.")
		return

	button_container.visible = false
	title_container.visible = false
	_play_start_animation()

func _play_start_animation() -> void:
	background.pivot_offset = background.size / 2.0

	var tween := create_tween().set_parallel(true)
	tween.tween_property(background, "scale", background.scale * ZOOM_FACTOR, ZOOM_DURATION)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_IN_OUT)

	if is_instance_valid(label):
		label.pivot_offset = label.size / 2.0
		tween.tween_property(label, "scale", label.scale * ZOOM_FACTOR, ZOOM_DURATION)\
			.set_trans(Tween.TRANS_SINE)\
			.set_ease(Tween.EASE_IN_OUT)

	tween.chain().tween_callback(_change_to_start_scene)

func _change_to_start_scene() -> void:
	get_tree().change_scene_to_file(start_scene_path)

func _on_exit_pressed() -> void:
	$SFX_Click.play()
	get_tree().quit()
