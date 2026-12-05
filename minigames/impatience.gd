extends CanvasLayer

signal impatience_resolved(success: bool)

const SPIN_DURATION: float = 1.2

@onready var prompt: Node2D = $Prompt
@onready var prompt_area: Area2D = $Prompt/Area2D
@onready var arrow: Node2D = $Arrow
@onready var arrow_body: Area2D = $Arrow/Area2D
@onready var delay: Timer = $Delay

var _is_spinning: bool = false
var _is_inside: bool = false

func _ready() -> void:
	prompt.rotation = randf_range(155.0, 235.0)
	delay.start()


func _process(delta: float) -> void:
	if not _is_spinning:
		return

	arrow.rotation += (TAU / SPIN_DURATION) * delta
	if arrow.rotation >= TAU:
		arrow.rotation = 0.0
		_finish_skill_check(false)


func _input(event: InputEvent) -> void:
	if not _is_spinning:
		return
	if not event.is_action_pressed("resist_impatience"):
		return
	get_viewport().set_input_as_handled()
	_finish_skill_check(_is_inside)


func _finish_skill_check(success: bool) -> void:
	_is_spinning = false
	arrow.rotation = 0.0
	impatience_resolved.emit(success)
	if success:
		print("ambatukam")


func _on_delay_timeout() -> void:
	arrow.rotation = 0.0
	_is_spinning = true


func _on_area_2d_area_entered(area: Area2D) -> void:
	_is_inside = true


func _on_area_2d_area_exited(area: Area2D) -> void:
	_is_inside = false
