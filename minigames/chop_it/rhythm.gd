extends CanvasLayer

signal impatience_resolved(success: bool)

const SPIN_DURATION: float = 1.2
const JUDGMENT_DURATION: float = 0.5

@export var prompt_pattern_degrees: Array[float] = [270.0, 130.0, 335.0, 225.0, 80.0, 325.0, 185.0]
@export var ingredients_path: NodePath

@onready var prompt: Node2D = $Prompt
@onready var prompt_area: Area2D = $Prompt/Area2D
@onready var arrow: Node2D = $Arrow
@onready var arrow_body: Area2D = $Arrow/Area2D
@onready var delay: Timer = $Delay
@onready var judgment_label: Label = $JudgmentLabel
@onready var ingredients: AnimatedSprite2D = _resolve_ingredients()

var _is_spinning: bool = false
var _is_inside: bool = false
var _pattern_index: int = 0
var _judgment_tween: Tween

func _ready() -> void:
	_apply_prompt_angle()
	prompt.visible = false
	delay.start()


func _process(delta: float) -> void:
	if not _is_spinning:
		return

	arrow.rotation = fmod(arrow.rotation + (TAU / SPIN_DURATION) * delta, TAU)


func _input(event: InputEvent) -> void:
	if not prompt.visible:
		return
	if not event.is_action_pressed("resist_impatience"):
		return
	_log_press()
	if not _is_inside:
		return
	get_viewport().set_input_as_handled()
	impatience_resolved.emit(true)
	_show_judgment()
	_advance_prompt()
	_step_ingredients()


func _resolve_ingredients() -> AnimatedSprite2D:
	var path := ingredients_path
	if path.is_empty():
		path = ^"../Ingredients"
	var node := get_node_or_null(path)
	return node as AnimatedSprite2D


func _step_ingredients() -> void:
	if ingredients == null or ingredients.sprite_frames == null:
		return
	var frames := ingredients.sprite_frames
	if not frames.has_animation(&"leek"):
		return
	var frame_count := frames.get_frame_count(&"leek")
	if frame_count <= 0:
		return
	ingredients.stop()
	ingredients.animation = &"leek"
	ingredients.frame_progress = 0.0
	var next_frame := ingredients.frame + 1
	if next_frame >= frame_count:
		next_frame = 0
	ingredients.frame = next_frame


func _log_press() -> void:
	print("[Rhythm] arrow=%.1f° prompt=%.1f° inside=%s" % [
		fposmod(rad_to_deg(arrow.rotation), 360.0),
		fposmod(rad_to_deg(prompt.rotation), 360.0),
		_is_inside,
	])


func _apply_prompt_angle() -> void:
	if prompt_pattern_degrees.is_empty():
		return
	prompt.rotation = deg_to_rad(prompt_pattern_degrees[_pattern_index])


func _advance_prompt() -> void:
	if prompt_pattern_degrees.is_empty():
		return
	_pattern_index = (_pattern_index + 1) % prompt_pattern_degrees.size()
	_apply_prompt_angle()


func _show_judgment() -> void:
	if _judgment_tween and _judgment_tween.is_valid():
		_judgment_tween.kill()
	judgment_label.visible = true
	_judgment_tween = create_tween()
	_judgment_tween.tween_interval(JUDGMENT_DURATION)
	_judgment_tween.tween_callback(func() -> void: judgment_label.visible = false)


func _on_delay_timeout() -> void:
	arrow.rotation = 0.0
	prompt.visible = true
	_is_spinning = true


func _on_area_2d_area_entered(area: Area2D) -> void:
	_is_inside = true


func _on_area_2d_area_exited(area: Area2D) -> void:
	_is_inside = false
