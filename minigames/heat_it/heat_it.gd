# minigames/heat_it/heat_it.gd
extends BaseMinigame

const PUMP_HEAT: float = 9.0
const HEAT_DECAY: float = 7.0
const ON_BEAT_BONUS: float = 4.0
const OFFBEAT_HEAT_PENALTY: float = 5.0
const TARGET_LOW: float = 60.0
const TARGET_HIGH: float = 85.0
const OVERHEAT: float = 100.0

var heat_level: float = 0.0
var round_time: float = 20.0
var time_left: float = 0.0

@onready var temp_bar: ProgressBar = $TempBar
@onready var temp_label: Label = $TempBar/Label
@onready var stove: AnimatedSprite2D = $Stove
@onready var pan: AnimatedSprite2D = $Pan
@onready var heat_slider: VSlider = $HSlider
@onready var timer_label: Label = $TimerLabel
@onready var impatience_meter: ProgressBar = $ImpatienceMeter
@onready var impatience_timer: Timer = $ImpatienceMeter/ImpatienceTimer
@onready var legacy_impatience: CanvasLayer = get_node_or_null("Impatience")

func _ready() -> void:
	super._ready()
	minigame_id = "heat_it"
	fundamental_name = "Temperature"
	habit_name = "Impatience"
	habit_bark = "Cepat! Naikkan api sekarang juga, tak perlu tunggu beat!"

	if legacy_impatience:
		legacy_impatience.queue_free()
	if impatience_meter:
		impatience_meter.visible = false
	if impatience_timer:
		impatience_timer.stop()
	if heat_slider:
		heat_slider.visible = false

	if temp_bar:
		temp_bar.min_value = 0
		temp_bar.max_value = 100
	if temp_label:
		temp_label.text = "0%"

	time_left = round_time

	if song_bpm <= 0.0:
		song_bpm = 60.0
	if beatmap_path.is_empty():
		beatmap_path = "res://assets/audio/bgm/track_3/bossanova3_chord.beatmap.json"
	sync_rhythm_to_bgm(get_node_or_null("AudioStreamPlayer") as AudioStreamPlayer)

	intro_cue = "heat_intro_theo"
	guide_cues = ["heat_guide_stove", "heat_guide_zone"]
	success_cues = ["heat_success"]
	start_announce_cue = "heat_start"
	habit_notice_cue = "heat_habit_notice"
	habit_mechanic_cue = "heat_habit_mechanic"
	practice_action = &"pump"

	run_intro_flow()

func begin_play() -> void:
	if _round_finished:
		return
	start_bgm_and_beats()
	time_left = round_time
	is_running = true
	_schedule_next_habit()

func _process(delta: float) -> void:
	if not is_running or _round_finished:
		return

	heat_level = maxf(heat_level - HEAT_DECAY * delta, 0.0)
	_update_temp_visual()

	time_left -= delta
	if timer_label:
		timer_label.text = "%d" % ceili(maxf(time_left, 0.0))

	if heat_level >= OVERHEAT:
		add_score(-15.0)
		hud.show_bark("Kepanasan! Sabar itu kunci.")
		heat_level = OVERHEAT - 25.0
		_update_temp_visual()

	if time_left <= 0.0:
		_finish_heat_round()

func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	if get_viewport().is_input_handled():
		return
	if not is_running or _round_finished:
		return
	if is_habit_active:
		return
	if event.is_action_pressed("pump"):
		get_viewport().set_input_as_handled()
		_pump()

func _pump() -> void:
	var on_beat := RhythmClock.is_on_beat(0.12)
	heat_level = minf(heat_level + PUMP_HEAT, OVERHEAT)
	if on_beat:
		add_score(ON_BEAT_BONUS)
	else:
		add_score(-OFFBEAT_HEAT_PENALTY)
		hud.show_bark("Pompa meleset dari beat — api jadi kacau.")
	_update_temp_visual()

func _update_temp_visual() -> void:
	if temp_bar:
		temp_bar.value = heat_level
	if temp_label:
		temp_label.text = "%d%%" % roundi(heat_level)
	if heat_slider and is_instance_valid(heat_slider):
		heat_slider.value = clampf(roundf(heat_level / 34.0), 0.0, 3.0)
	_apply_stove_animation()
	_apply_pan_animation()

func _apply_stove_animation() -> void:
	if stove == null or stove.sprite_frames == null:
		return
	var anim := &"off"
	if heat_level > 70.0:
		anim = &"large_fire"
	elif heat_level > 40.0:
		anim = &"medium_fire"
	elif heat_level > 8.0:
		anim = &"small_fire"
	if stove.animation != anim:
		stove.animation = anim
		stove.play()

func _apply_pan_animation() -> void:
	if pan == null or pan.sprite_frames == null:
		return
	var anim := &"cold"
	if heat_level > 70.0:
		anim = &"hot"
	elif heat_level > 35.0:
		anim = &"warm"
	if pan.animation != anim:
		pan.animation = anim
		pan.play()

func _finish_heat_round() -> void:
	var in_zone := heat_level >= TARGET_LOW and heat_level <= TARGET_HIGH
	if in_zone:
		add_score(10.0)
		hud.show_bark("Suhu sempurna! Kesabaran terbayar.")
	finish_minigame()

# ---------------------------------------------------------------- habit

var _stove_shake_tween: Tween
var _stove_base_pos: Vector2 = Vector2.ZERO
var _stove_shaking: bool = false

func on_habit_tease_begin() -> void:
	_set_visible("Character", false)
	_stove_shake(true)

func on_habit_tease_end() -> void:
	_stove_shake(false)

func on_habit_started() -> void:
	hud.show_bark("Impatience menggoda: 'Buang ritme, pompa brutal saja!' Tahan di beat.")

func on_habit_failed() -> void:
	_stove_shake(false)
	add_score(-10.0, false)

func _stove_shake(active: bool) -> void:
	if stove == null:
		return
	if active:
		if _stove_shaking:
			return
		_stove_shaking = true
		_stove_base_pos = stove.position
		_stove_shake_tween = create_tween().set_loops()
		_stove_shake_tween.tween_property(stove, "position", _stove_base_pos + Vector2(4, 0), 0.04)
		_stove_shake_tween.tween_property(stove, "position", _stove_base_pos + Vector2(-4, 1), 0.04)
	else:
		if not _stove_shaking:
			return
		_stove_shaking = false
		if _stove_shake_tween and _stove_shake_tween.is_valid():
			_stove_shake_tween.kill()
		stove.position = _stove_base_pos
