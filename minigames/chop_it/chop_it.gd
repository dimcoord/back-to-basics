# minigames/chop_it/chop_it.gd
extends BaseMinigame

const CUT_GOOD_WINDOW: float = 0.12
const CUT_PERFECT_WINDOW: float = 0.05
const CUT_OFFBEAT_PENALTY: float = 8.0

## Jumlah ketukan berhasil yang harus dicapai saat latihan sebelum main.
const PRACTICE_REQUIRED_HITS: int = 4
## Jendela toleransi "tepat di beat" untuk latihan (lebih longgar dari gameplay).
const PRACTICE_BEAT_WINDOW: float = 0.1

@export var target_cuts: int = 6

var current_cuts: int = 0
var _practice_hits: int = 0
var _practice_misses: int = 0

@onready var knife_guide: Line2D = $KnifeGuide
@onready var ingredients: AnimatedSprite2D = $Ingredients
@onready var perfectionist_overlay: Control = $PerfectionistOverlay
@onready var dark_overlay: ColorRect = $DarkOverlay
@onready var theo: Sprite2D = $Theo
@onready var character: AnimatedSprite2D = $Character
@onready var knife: Sprite2D = $Knife

# Posisi dasar & skala untuk slide-in derau.
var _character_base_pos: Vector2
var _character_base_scale: Vector2

func _ready() -> void:
	super._ready()
	minigame_id = "chop_it"
	fundamental_name = "Cutting"
	habit_name = "Wasteful"
	habit_bark = "Buang saja yang tidak simetris... estetika itu segalanya!"

	$AudioStreamPlayer.volume_db = 0.0
	$AudioStreamPlayer.play()

	var legacy_rhythm := get_node_or_null("Rhythm")
	if legacy_rhythm:
		legacy_rhythm.queue_free()
	if perfectionist_overlay:
		perfectionist_overlay.visible = false

	# Theo & overlay gelap: default tersembunyi.
	if theo:
		theo.visible = false
	if dark_overlay:
		dark_overlay.visible = false

	# Simpan posisi dasar Character lalu sembunyikan sampai gameplay mulai.
	if character:
		_character_base_pos = character.position
		_character_base_scale = character.scale
		character.visible = false

	_tutorial_pending_run()

# ---------------------------------------------------------------- flow awal

func _tutorial_pending_run() -> void:
	prepare_minigame()
	_habit_timer.stop()

	if GameManager.has_seen_tutorial(minigame_id):
		_character_show_immediate()
		await run_countdown(3)
		_begin_play()
	else:
		await _run_tutorial()

func _run_tutorial() -> void:
	# 1) Theo membuka (tidak menyebut kebiasaan lama).
	await say("chop_intro_theo", true)

	# 2) Begitu Theo selesai bicara: Bianca (Character) masuk dengan slide.
	_character_slide_in()

	# 3) Jeda singkat supaya terasa beda pembicara, input terkunci.
	await wait(0.6)

	# 4) Panduan dari sistem/game.
	await say("chop_guide_board")
	await wait(0.4)
	await say("chop_guide_rhythm")

	# 5) Latihan "beat hitam": hitung 4 ketukan berhasil.
	await _practice_until_hits()

	# 6) Berhasil latihan: dialog apresiasi dari sistem, baru 3-2-1.
	await say("chop_practice_success")
	await wait(0.3)
	await say("chop_start_announce")
	await run_countdown(3)
	_begin_play()

## Latihan: pemain harus menekan SPASI tepat saat beat sebanyak 4 kali.
## Game dipause, hanya RhythmClock & metronome yang berjalan.
func _practice_until_hits() -> void:
	if hud:
		hud.show_practice_prompt("Tekan [SPASI] tepat saat TITIK BEAT menyala. (0/%d)" % PRACTICE_REQUIRED_HITS)

	_practice_hits = 0
	# Pause game; RhythmClock (PROCESS_MODE_ALWAYS) tetap berdetak.
	var tree := get_tree()
	if tree:
		tree.paused = true

	# Tunggu tiap beat dan cek apakah pemain menekan tepat waktu.
	while _practice_hits < PRACTICE_REQUIRED_HITS:
		if not is_inside_tree():
			if tree:
				tree.paused = false
			return
		await _wait_beat_cycle()

		if _practice_hits >= PRACTICE_REQUIRED_HITS:
			break

	if tree:
		tree.paused = false

	if hud:
		hud.hide_practice_prompt()

## Tunggu satu siklus beat, memantau apakah SPASI ditekan saat beat.
func _wait_beat_cycle() -> void:
	# Tunggu sampai mendekati beat berikutnya.
	var guard := 0.0
	while not RhythmClock.is_on_beat(PRACTICE_BEAT_WINDOW) and guard < 5.0:
		if not is_inside_tree():
			return
		await get_tree().process_frame
		guard += get_process_delta_time()

	# Sekarang di jendela beat: beri sedikit waktu input.
	var window := 0.0
	var pressed := false
	while window < 0.35:
		if not is_inside_tree():
			return
		await get_tree().process_frame
		window += get_process_delta_time()
		if Input.is_action_just_pressed("chop"):
			pressed = true
			break

	# Tunggu sampai di luar jendela beat agar tidak double-count.
	while RhythmClock.is_on_beat(PRACTICE_BEAT_WINDOW):
		if not is_inside_tree():
			return
		await get_tree().process_frame

	if pressed:
		_practice_hits += 1
		_practice_misses = 0
		if hud:
			hud.show_bark("Bagus! %d/%d" % [_practice_hits, PRACTICE_REQUIRED_HITS])
	else:
		_practice_misses += 1
		if hud:
			hud.show_bark("Meleset—ikuti nyala titik beat. (%d/%d)" % [_practice_hits, PRACTICE_REQUIRED_HITS])
		# 4x meleset berturut-turut: munculkan pengingat (tetap dalam pause).
		if _practice_misses >= 4:
			_practice_misses = 0
			await say("chop_practice_reminder")
			if hud:
				hud.show_practice_prompt("Tekan [SPASI] tepat saat TITIK BEAT menyala. (%d/%d)" % [_practice_hits, PRACTICE_REQUIRED_HITS])

# ---------------------------------------------------------------- character slide

func _character_show_immediate() -> void:
	if character:
		character.position = _character_base_pos
		character.scale = _character_base_scale
		character.visible = true

func _character_slide_in() -> void:
	if character == null:
		return
	if not is_inside_tree():
		_character_show_immediate()
		return
	var width := get_viewport_rect().size.x
	character.position = _character_base_pos + Vector2(-width * 0.6, 0)
	character.visible = true
	var tw := create_tween()
	tw.tween_property(character, "position", _character_base_pos, 0.6)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- dialogue hooks

## Saat Theo bicara: tampilkan portrait + overlay gelap, sembunyikan knife.
func dialogue_character_begin() -> void:
	if theo:
		theo.visible = true
	if dark_overlay:
		dark_overlay.visible = true
	if character:
		character.visible = false
	if knife:
		knife.visible = false

func dialogue_character_end() -> void:
	if theo:
		theo.visible = false
	if dark_overlay:
		dark_overlay.visible = false
	# Character & knife akan dimunculkan lagi oleh alur (slide / gameplay).

# ---------------------------------------------------------------- gameplay

## Mulai gameplay sesungguhnya (habit mulai dijadwalkan).
func _begin_play() -> void:
	if _round_finished:
		return
	if knife:
		knife.visible = true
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

# ---------------------------------------------------------------- habit

## Habit muncul: pause, Theo baru menyadari kebiasaan lama masih ada,
## narator menjelaskan mekanik, 3-2-1, baru gauge aktif.
func trigger_old_habit() -> void:
	if is_habit_active or _round_finished:
		return
	is_habit_active = true

	# Pisau bergetar cepat pertanda tangan mulai gelisah.
	_knife_shake(true)

	await say("wasteful_theo_notice", true)
	await wait(0.4)
	await say("wasteful_narrator_mechanic")

	await run_countdown(3)

	_knife_shake(false)

	_habit_gauge = HABIT_START_METER
	hud.show_habit(habit_name, habit_bark)
	hud.set_habit_meter(_habit_gauge)
	EventBus.habit_triggered.emit(habit_name, 1.0)
	if not RhythmClock.beat.is_connected(_on_habit_beat):
		RhythmClock.beat.connect(_on_habit_beat)

	on_habit_started()

var _knife_shake_tween: Tween
var _knife_base_pos: Vector2 = Vector2.ZERO
var _knife_shaking: bool = false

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
