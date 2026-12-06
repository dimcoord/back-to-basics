# minigames/chop_it/chop_it.gd
extends BaseMinigame

const CUT_GOOD_WINDOW: float = 0.12
const CUT_PERFECT_WINDOW: float = 0.05
const CUT_OFFBEAT_PENALTY: float = 8.0

## Total potongan bila tidak ada beatmap (fallback).
@export var target_cuts: int = 6
## Jumlah bawang yang harus dihabiskan. Total potongan dibagi rata ke bawang ini.
@export var onion_count: int = 3

var current_cuts: int = 0
var total_cuts: int = 6
var _cuts_per_onion: int = 3
var _current_onion: int = 0
var _cuts_on_onion: int = 0

@onready var ingredients: AnimatedSprite2D = $Ingredients
@onready var perfectionist_overlay: Control = $PerfectionistOverlay
@onready var knife: Sprite2D = $Knife

func _ready() -> void:
	super._ready()
	minigame_id = "chop_it"
	fundamental_name = "Cutting"
	habit_name = "Wasteful"
	habit_bark = "Buang saja yang tidak simetris... estetika itu segalanya!"

	beatmap_path = "res://assets/audio/bgm/track_1/track_1.beatmap.json"
	sync_rhythm_to_bgm($AudioStreamPlayer)

	# Total potongan mengikuti jumlah ketukan di beatmap (fallback ke target_cuts).
	if not _chart_data.is_empty():
		total_cuts = _chart_data.size()
	else:
		total_cuts = target_cuts
	_cuts_per_onion = maxi(1, int(ceil(float(total_cuts) / float(maxi(onion_count, 1)))))

	var legacy_rhythm := get_node_or_null("Rhythm")
	if legacy_rhythm:
		legacy_rhythm.queue_free()
	if perfectionist_overlay:
		perfectionist_overlay.visible = false

	# Cue dialog untuk alur generik.
	intro_cue = "chop_intro_theo"
	guide_cues = ["chop_guide_board", "chop_guide_rhythm"]
	success_cues = ["chop_success"]
	start_announce_cue = "chop_start"
	habit_notice_cue = "chop_habit_notice"
	habit_mechanic_cue = "chop_habit_mechanic"

	run_intro_flow()

# ---------------------------------------------------------------- gameplay

func begin_play() -> void:
	if _round_finished:
		return
	start_bgm_and_beats()
	if knife:
		knife.visible = true
	# Mulai dari bawang pertama.
	current_cuts = 0
	_current_onion = 0
	_cuts_on_onion = 0
	_advance_ingredient()
	is_running = true
	_schedule_next_habit()

func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	if get_viewport().is_input_handled():
		return
	if not is_running or _round_finished:
		return
	if is_habit_active:
		return
	if event.is_action_pressed("chop"):
		get_viewport().set_input_as_handled()
		_perform_cut()

func _perform_cut() -> void:
	var good := RhythmClock.is_on_beat(CUT_GOOD_WINDOW)
	var perfect := RhythmClock.is_on_beat(CUT_PERFECT_WINDOW)

	if perfect:
		add_score(4.0)
		hud.show_bark("Potongan sempurna!")
	elif good:
		add_score(1.0)
	else:
		add_score(-CUT_OFFBEAT_PENALTY)
		hud.show_bark("Meleset dari irama! Sisa potongan berantakan.")

	current_cuts += 1
	_cuts_on_onion += 1

	# Bawang terkikis habis? Ganti ke bawang berikutnya (§ new onion starts fresh).
	if _cuts_on_onion >= _cuts_per_onion and current_cuts < total_cuts:
		_cuts_on_onion = 0
		_current_onion += 1
		hud.show_bark("Bawang %d/%d" % [_current_onion + 1, onion_count])

	_advance_ingredient()

	if current_cuts >= total_cuts:
		finish_minigame()

func _advance_ingredient() -> void:
	if ingredients == null or ingredients.sprite_frames == null:
		return
	if not ingredients.sprite_frames.has_animation(&"leek"):
		return
	var count := ingredients.sprite_frames.get_frame_count(&"leek")
	if count <= 0:
		return
	ingredients.animation = &"leek"
	ingredients.stop()
	# Frame dalam satu bawang: 0..count-1 sesuai potongan pada bawang ini.
	var frame := mini(_cuts_on_onion, count - 1)
	ingredients.frame = frame

# ---------------------------------------------------------------- habit

var _knife_shake_tween: Tween
var _knife_base_pos: Vector2 = Vector2.ZERO
var _knife_shaking: bool = false

## Habit muncul: pisau bergetar.
func on_habit_tease_begin() -> void:
	_set_visible("Character", false)
	_knife_shake(true)

func on_habit_tease_end() -> void:
	_knife_shake(false)

func on_habit_started() -> void:
	if perfectionist_overlay:
		perfectionist_overlay.visible = true
	hud.show_bark("Tahan godaan! Tekan SPASI tepat di beat untuk melawan.")

func on_habit_resisted() -> void:
	_knife_shake(false)
	if perfectionist_overlay:
		perfectionist_overlay.visible = false

func on_habit_failed() -> void:
	_knife_shake(false)
	if perfectionist_overlay:
		perfectionist_overlay.visible = false
	hud.show_bark("Kamu membuang bahan yang masih layak. Boros!")

func _knife_shake(active: bool) -> void:
	if knife == null:
		return
	if active:
		if _knife_shaking:
			return
		_knife_shaking = true
		_knife_base_pos = knife.position
		_knife_shake_tween = create_tween().set_loops()
		_knife_shake_tween.tween_property(knife, "position", _knife_base_pos + Vector2(3, -2), 0.04)
		_knife_shake_tween.tween_property(knife, "position", _knife_base_pos + Vector2(-3, 2), 0.04)
	else:
		if not _knife_shaking:
			return
		_knife_shaking = false
		if _knife_shake_tween and _knife_shake_tween.is_valid():
			_knife_shake_tween.kill()
		knife.position = _knife_base_pos
