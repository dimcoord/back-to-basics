# minigames/chop_it/chop_it.gd
extends BaseMinigame

const CUT_GOOD_WINDOW: float = 0.12
const CUT_PERFECT_WINDOW: float = 0.05
const CUT_OFFBEAT_PENALTY: float = 8.0
const CHOP_BEAT_LOCK: float = 0.28

@export var target_cuts: int = 6

var current_cuts: int = 0

@onready var knife_guide: Line2D = $KnifeGuide
@onready var ingredients: AnimatedSprite2D = $Ingredients
@onready var perfectionist_overlay: Control = $PerfectionistOverlay

func _ready() -> void:
	super._ready()
	minigame_id = "chop_it"
	fundamental_name = "Cutting"
	habit_name = "Wasteful"
	habit_bark = "Buang saja yang tidak simetris... estetika itu segalanya!"

	# Matikan sistem skill-check bawaan; rhythm sekarang lewat HUD bersama.
	var legacy_rhythm := get_node_or_null("Rhythm")
	if legacy_rhythm:
		legacy_rhythm.queue_free()
	if perfectionist_overlay:
		perfectionist_overlay.visible = false

	start_minigame()

func start_minigame() -> void:
	super.start_minigame()
	hud.show_bark("Potong bawang TEPAT di beat. Jangan buang yang masih bagus!")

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
	_advance_ingredient()

	if current_cuts >= target_cuts:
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
	ingredients.frame = mini(current_cuts, count - 1)

func on_habit_started() -> void:
	if perfectionist_overlay:
		perfectionist_overlay.visible = true
	hud.show_bark("Tangan ragu mengejar potongan 'sempurna'... lawan dengan tap di beat!")

func on_habit_resisted() -> void:
	if perfectionist_overlay:
		perfectionist_overlay.visible = false

func on_habit_failed() -> void:
	if perfectionist_overlay:
		perfectionist_overlay.visible = false
	hud.show_bark("Kamu membuang bahan yang masih layak. Boros!")
