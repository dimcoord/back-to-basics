class_name BaseMinigame
extends Node2D

signal minigame_finished(passed: bool)

const HABIT_START_METER: float = 40.0
const HABIT_RISE_PER_BEAT: float = 14.0
const HABIT_HIT_REDUCTION: float = 22.0
const HABIT_PERFECT_REDUCTION: float = 32.0
const HABIT_MISCLICK_PENALTY: float = 6.0

## Path dialog bersama untuk semua minigame.
const DIALOGUE_PATH := "res://narrative/generic_retries/levels/minigame_dialogue.dialogue"

@export var dialogue_resource: DialogueResource
@export var balloon_scene: PackedScene

@export var minigame_id: String = "base"
@export var fundamental_name: String = "Cutting"
@export var habit_name: String = "Perfectionist"
@export var habit_bark: String = ""
@export var habit_trigger_interval: Vector2 = Vector2(6.0, 9.0)

var fundamental_score: float = 100.0
var is_running: bool = false
var is_habit_active: bool = false

var hud: MinigameHUD
var _habit_gauge: float = 0.0
var _habit_timer: Timer
var _round_finished: bool = false
var _balloon: CanvasLayer

func _ready() -> void:
	_habit_timer = Timer.new()
	_habit_timer.one_shot = true
	_habit_timer.timeout.connect(_on_habit_timer_timeout)
	add_child(_habit_timer)

	hud = MinigameHUD.new()
	add_child(hud)

# ------------------------------------------------------------ dialogue helpers

## Tampilkan dialog (cue) sambil mem-pause gameplay, tunggu sampai selesai.
## with_character = true bila cue ini milik karakter (Theo), supaya turunan
## bisa menampilkan portrait + overlay gelap. Untuk narator/sistem, false.
func say(cue: String, with_character: bool = false) -> void:
	if cue.is_empty():
		return
	if not is_inside_tree():
		return
	var resource := load(DIALOGUE_PATH) as DialogueResource
	if resource == null:
		push_warning("BaseMinigame: dialogue tidak ditemukan di '%s'." % DIALOGUE_PATH)
		return

	_balloon = DialogueManager.show_dialogue_balloon(resource, cue) as CanvasLayer
	if _balloon == null:
		return
	# Balloon harus tetap jalan walau tree di-pause.
	_balloon.process_mode = Node.PROCESS_MODE_ALWAYS
	var tree := get_tree()
	if tree == null:
		return

	if with_character:
		dialogue_character_begin()

	# Jaga state pause sebelumnya: dialog selalu mem-pause, lalu dikembalikan.
	var was_paused: bool = tree.paused
	tree.paused = true
	await _balloon.tree_exited
	_balloon = null
	if is_instance_valid(tree):
		tree.paused = was_paused

	if with_character:
		dialogue_character_end()

## Hook: dipanggil saat dialog karakter (Theo) mulai / selesai.
func dialogue_character_begin() -> void:
	pass

func dialogue_character_end() -> void:
	pass

## Tampilkan dialog lalu jalankan countdown 3-2-1 sebelum lanjut.
func say_then_countdown(cue: String, from_value: int = 3) -> void:
	await say(cue)
	await run_countdown(from_value)

func run_countdown(from_value: int = 3) -> void:
	if hud:
		await hud.play_countdown(from_value)

## Jeda singkat (tetap berjalan walau tree di-pause).
func wait(seconds: float) -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(seconds, true).timeout

func start_minigame() -> void:
	prepare_minigame()
	is_running = true
	_schedule_next_habit()

## Siapkan HUD & skor tanpa mulai berjalan / menjadwalkan habit.
## Dipakai minigame yang punya alur tutorial sebelum gameplay benar-benar mulai.
func prepare_minigame() -> void:
	_round_finished = false
	fundamental_score = 100.0
	hud.setup(fundamental_name, habit_name)
	hud.set_score(fundamental_score)
	EventBus.minigame_started.emit(minigame_id)

# ------------------------------------------------------------ scoring

func add_score(amount: float, show_popup: bool = true) -> void:
	fundamental_score = clampf(fundamental_score + amount, 0.0, 100.0)
	if hud:
		hud.set_score(fundamental_score)
		if show_popup and absf(amount) >= 0.5:
			hud.show_score_delta(amount)

# ------------------------------------------------------------ habit lifecycle

func _schedule_next_habit() -> void:
	if not is_running or _round_finished:
		return
	_habit_timer.start(randf_range(habit_trigger_interval.x, habit_trigger_interval.y))

func _on_habit_timer_timeout() -> void:
	if is_running and not is_habit_active and not _round_finished:
		trigger_old_habit()

func trigger_old_habit() -> void:
	if is_habit_active:
		return
	is_habit_active = true
	_habit_gauge = HABIT_START_METER
	hud.show_habit(habit_name, habit_bark)
	hud.set_habit_meter(_habit_gauge)
	EventBus.habit_triggered.emit(habit_name, 1.0)
	if not RhythmClock.beat.is_connected(_on_habit_beat):
		RhythmClock.beat.connect(_on_habit_beat)
	on_habit_started()

func _on_habit_beat(_beat_index: int) -> void:
	if not is_habit_active:
		return
	_habit_gauge += HABIT_RISE_PER_BEAT
	_push_habit_gauge()

func _unhandled_input(event: InputEvent) -> void:
	if not is_habit_active or not is_running:
		return
	if event.is_action_pressed("resist_habit"):
		get_viewport().set_input_as_handled()
		_resist_habit_press()

func _resist_habit_press() -> void:
	if RhythmClock.is_on_beat(0.12):
		var perfect := RhythmClock.is_on_beat(0.06)
		_habit_gauge -= HABIT_PERFECT_REDUCTION if perfect else HABIT_HIT_REDUCTION
		hud.flash_habit_hit("SEMPRONA" if perfect else "BAGUS")
		_push_habit_gauge()
		if _habit_gauge <= 0.0:
			resolve_old_habit()
	else:
		_habit_gauge += HABIT_MISCLICK_PENALTY
		hud.flash_habit_fail()
		_push_habit_gauge()

func _push_habit_gauge() -> void:
	hud.set_habit_meter(_habit_gauge)
	if _habit_gauge >= 100.0:
		_fail_habit()

func _fail_habit() -> void:
	# Habit menang: gagal melawan, dapat penalti dan distraksi berhenti.
	is_habit_active = false
	if RhythmClock.beat.is_connected(_on_habit_beat):
		RhythmClock.beat.disconnect(_on_habit_beat)
	hud.hide_habit()
	hud.show_bark("Terkalah oleh %s..." % habit_name)
	add_score(-12.0)
	on_habit_failed()
	_schedule_next_habit()

func resolve_old_habit() -> void:
	# Berhasil melawan habit.
	is_habit_active = false
	if RhythmClock.beat.is_connected(_on_habit_beat):
		RhythmClock.beat.disconnect(_on_habit_beat)
	hud.hide_habit()
	EventBus.habit_resisted.emit(habit_name)
	hud.show_bark("Berhasil melawan %s!" % habit_name)
	add_score(8.0)
	on_habit_resisted()
	_schedule_next_habit()

# Hook untuk minigame turunan
func on_habit_started() -> void:
	pass

func on_habit_resisted() -> void:
	pass

func on_habit_failed() -> void:
	pass

# ------------------------------------------------------------ finish

func finish_minigame() -> void:
	if _round_finished:
		return
	_round_finished = true
	is_running = false
	is_habit_active = false
	if _habit_timer:
		_habit_timer.stop()
	if RhythmClock.beat.is_connected(_on_habit_beat):
		RhythmClock.beat.disconnect(_on_habit_beat)
	if hud:
		hud.hide_habit()

	var grade := "C"
	if fundamental_score >= 90: grade = "S"
	elif fundamental_score >= 75: grade = "A"
	elif fundamental_score >= 50: grade = "B"

	GameManager.complete_fundamental(fundamental_name.to_lower(), fundamental_score)
	# Tandai stasiun selesai bila pemain lulus (skor >= 50 / grade B ke atas),
	# agar urutan di dapur maju ke stasiun berikutnya.
	if fundamental_score >= 50.0 and minigame_id != "base":
		GameManager.mark_station_completed(minigame_id)
	if hud:
		hud.set_score(fundamental_score)
		hud.show_result(fundamental_score, grade, true)
	EventBus.minigame_completed.emit(minigame_id, fundamental_score, grade)
	minigame_finished.emit(fundamental_score >= 50.0)
