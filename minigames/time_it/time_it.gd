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
var _habit_triggered_this_round: bool = false

func _ready() -> void:
	super._ready()
	minigame_id = "time_it"
	fundamental_name = "Timing"
	habit_name = "Carelessness"
	habit_bark = "Angkat sekarang! Yakin matang? Ah, tak usah dicek."

	var legacy_impatience := get_node_or_null("Impatience")
	if legacy_impatience:
		legacy_impatience.queue_free()

	auto_fail_timer.one_shot = true
	auto_fail_timer.timeout.connect(_on_auto_fail_timeout)

	if pan and pan.sprite_frames and pan.sprite_frames.has_animation(&"oiled"):
		pan.animation = &"oiled"
		pan.play()

	_apply_stage()

	if beatmap_path.is_empty():
		beatmap_path = "res://assets/audio/bgm/track_2/track_2.beatmap.json"
	sync_rhythm_to_bgm(get_node_or_null("AudioStreamPlayer") as AudioStreamPlayer)

	intro_cue = "time_intro_theo"
	guide_cues = ["time_guide_stage", "time_guide_lift"]
	success_cues = ["time_success"]
	start_announce_cue = "time_start"
	habit_notice_cue = "time_habit_notice"
	habit_mechanic_cue = "time_habit_mechanic"

	run_intro_flow()

func begin_play() -> void:
	if _round_finished:
		return
	start_bgm_and_beats()
	is_running = true
	# Carelessness dipicu oleh progres doneness, bukan timer habit acak.
	_habit_timer.stop()
	if not RhythmClock.bar.is_connected(_on_bar):
		RhythmClock.bar.connect(_on_bar)

func _on_bar(_bar_index: int) -> void:
	# Jangan maju saat dialog/pause, saat habit aktif, atau sebelum mulai.
	if not is_running or _round_finished or is_habit_active:
		return
	_stage_index = mini(_stage_index + 1, STAGE_BURNT)
	_apply_stage()
	if _stage_index == STAGE_WELL_DONE and not _habit_triggered_this_round:
		_habit_triggered_this_round = true
		trigger_old_habit()
	if _stage_index == STAGE_BURNT:
		auto_fail_timer.start(RhythmClock.seconds_per_beat() * RhythmClock.beats_per_bar)

func _apply_stage() -> void:
	if food:
		food.animation = STAGE_ANIMATIONS[_stage_index]
		food.play()
	if status_label:
		status_label.text = _stage_text()

func _stage_text() -> String:
	match _stage_index:
		0: return "Mentah"
		1: return "Setengah matang"
		2: return "Matang — angkat!"
		_: return "Gosong!"

func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	if get_viewport().is_input_handled():
		return
	if not is_running or _round_finished:
		return
	if is_habit_active:
		return
	if event.is_action_pressed("lift"):
		get_viewport().set_input_as_handled()
		_judge_lift()

func _judge_lift() -> void:
	if _round_finished:
		return

	var on_beat := RhythmClock.is_on_beat(0.12)
	match _stage_index:
		STAGE_WELL_DONE:
			# Angkat di momen matang -> ronde selesai (baik).
			_finish_round()
			add_score(10.0 if on_beat else 4.0)
			hud.show_bark("Angkat tepat waktu!" if on_beat else "Matang, tapi meleset dari beat.")
		0:
			# Mentah: penalti, tapi jangan langsung selesai—lanjutkan memasak.
			add_score(-12.0)
			hud.show_bark("Mentah! Sabar—tunggu sampai matang.")
		1:
			add_score(-12.0)
			hud.show_bark("Setengah matang — kamu tidak sabar mengecek.")
		_:
			# Gosong: ronde berakhir buruk.
			_finish_round()
			add_score(-45.0)
			hud.show_bark("Gosong! Telat mengangkat.")

func _finish_round() -> void:
	auto_fail_timer.stop()
	if RhythmClock.bar.is_connected(_on_bar):
		RhythmClock.bar.disconnect(_on_bar)
	finish_minigame()

func _on_auto_fail_timeout() -> void:
	if not _round_finished:
		_judge_lift()

# ---------------------------------------------------------------- habit

var _pan_shake_tween: Tween
var _pan_base_pos: Vector2 = Vector2.ZERO
var _pan_shaking: bool = false

func on_habit_tease_begin() -> void:
	_set_visible("Character", false)
	_pan_shake(true)

func on_habit_tease_end() -> void:
	_pan_shake(false)

func on_habit_started() -> void:
	hud.show_bark("Carelessness: 'Sudah matang kok, angkat saja!' Tap di beat untuk menahan diri.")

func on_habit_failed() -> void:
	_pan_shake(false)

func _pan_shake(active: bool) -> void:
	if pan == null:
		return
	if active:
		if _pan_shaking:
			return
		_pan_shaking = true
		_pan_base_pos = pan.position
		_pan_shake_tween = create_tween().set_loops()
		_pan_shake_tween.tween_property(pan, "position", _pan_base_pos + Vector2(3, -2), 0.04)
		_pan_shake_tween.tween_property(pan, "position", _pan_base_pos + Vector2(-3, 2), 0.04)
	else:
		if not _pan_shaking:
			return
		_pan_shaking = false
		if _pan_shake_tween and _pan_shake_tween.is_valid():
			_pan_shake_tween.kill()
		pan.position = _pan_base_pos

func _exit_tree() -> void:
	if RhythmClock.bar.is_connected(_on_bar):
		RhythmClock.bar.disconnect(_on_bar)
