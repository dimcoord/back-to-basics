# minigames/time_it/time_it.gd
extends BaseMinigame

const STAGE_ANIMATIONS: Array[StringName] = [&"raw", &"half_done", &"well_done", &"burnt"]
const STAGE_WELL_DONE: int = 2
const STAGE_BURNT: int = 3

@onready var food: AnimatedSprite2D = $Food
@onready var pan: AnimatedSprite2D = $Pan
@onready var status_label: Label = $TimerLabel
@onready var auto_fail_timer: Timer = $Timer

var _stage_index: int = 0
var _round_over: bool = false
var _careless_prompt: Label
var _careless_triggered: bool = false

func _ready() -> void:
	super._ready()
	minigame_id = "time_it"
	fundamental_name = "Timing"
	habit_name = "Carelessness"

	# time_it memakai Carelessness, bukan Impatience: buang node skill-check impatience.
	var legacy_impatience := get_node_or_null("Impatience")
	if legacy_impatience:
		legacy_impatience.queue_free()

	auto_fail_timer.one_shot = true
	auto_fail_timer.timeout.connect(_on_auto_fail_timeout)

	_build_careless_prompt()

	if pan and pan.sprite_frames and pan.sprite_frames.has_animation(&"oiled"):
		pan.animation = &"oiled"
		pan.play()

	_apply_stage()
	start_minigame()

func start_minigame() -> void:
	super.start_minigame()
	# Carelessness dikendalikan oleh progres doneness, bukan timer acak.
	habit_timer.stop()
	if not RhythmClock.bar.is_connected(_on_bar):
		RhythmClock.bar.connect(_on_bar)

func _on_bar(_bar_index: int) -> void:
	if not is_running or _round_over:
		return
	_stage_index = mini(_stage_index + 1, STAGE_BURNT)
	_apply_stage()
	if _stage_index == STAGE_BURNT:
		# Beri satu bar grace sebelum dinyatakan hangus.
		auto_fail_timer.start(RhythmClock.seconds_per_beat() * RhythmClock.beats_per_bar)

func _apply_stage() -> void:
	if food:
		food.animation = STAGE_ANIMATIONS[_stage_index]
		food.play()
	if status_label:
		status_label.text = _stage_text()
	_update_careless_prompt()

func _stage_text() -> String:
	match _stage_index:
		0: return "Mentah"
		1: return "Setengah matang"
		2: return "Matang — angkat!"
		_: return "Gosong!"

func _update_careless_prompt() -> void:
	if _careless_prompt == null:
		return
	# Godaan Carelessness: dorongan mengangkat terlalu cepat saat belum matang.
	var tempting := _stage_index == 1 and not _round_over
	_careless_prompt.visible = tempting
	if tempting and not _careless_triggered:
		_careless_triggered = true
		EventBus.habit_triggered.emit(habit_name, 1.0)

func _input(event: InputEvent) -> void:
	if not is_running or _round_over:
		return
	if not event.is_action_pressed("lift"):
		return
	get_viewport().set_input_as_handled()
	_judge_lift()

func _judge_lift() -> void:
	if _round_over:
		return
	_round_over = true
	auto_fail_timer.stop()
	if RhythmClock.bar.is_connected(_on_bar):
		RhythmClock.bar.disconnect(_on_bar)
	_careless_prompt.visible = false

	match _stage_index:
		STAGE_WELL_DONE:
			fundamental_score = minf(fundamental_score + 10.0, 100.0)
			EventBus.habit_resisted.emit(habit_name)
		0:
			fundamental_score -= 40.0
		1:
			# Mengangkat terlalu cepat = gagal menahan Carelessness.
			fundamental_score -= 50.0
		_:
			fundamental_score -= 45.0

	finish_minigame()

func _on_auto_fail_timeout() -> void:
	if not _round_over:
		_judge_lift()

func _build_careless_prompt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	_careless_prompt = Label.new()
	_careless_prompt.text = "Angkat sekarang?!"
	_careless_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_careless_prompt.add_theme_font_size_override("font_size", 40)
	_careless_prompt.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	_careless_prompt.visible = false
	layer.add_child(_careless_prompt)
	_careless_prompt.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_careless_prompt.position.y = 40.0

func _exit_tree() -> void:
	if RhythmClock.bar.is_connected(_on_bar):
		RhythmClock.bar.disconnect(_on_bar)
