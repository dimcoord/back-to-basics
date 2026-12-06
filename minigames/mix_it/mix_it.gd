# minigames/mix_it/mix_it.gd
extends BaseMinigame

const TARGET_ROTATIONS: float = 3.0
const BEATS_PER_ROTATION: float = 4.0
const RING_RADIUS_FACTOR: float = 0.18
const RADIAL_TOLERANCE: float = 0.45
const TRACING_PENALTY_RATE: float = 8.0
const IDLE_PENALTY_RATE: float = 6.0
const DECOY_PENALTY: float = 12.0

const DECOY_INGREDIENTS: Array[String] = [
	"Garam ekstra", "Saus tiram", "Truffle oil", "Parmesan", "Merica",
]

@onready var ladle_cursor: LadleCursor = $LadleCursor

var _center: Vector2
var _radius: float
var _target_angle: float = 0.0
var _total_advanced: float = 0.0
var _engaged: bool = false
var _player_angle: float = 0.0

var _overlay: CircleOverlay
var _decoy_layer: CanvasLayer
var _decoy_button: Button
var _decoy_timer: Timer

class CircleOverlay extends Control:
	var center: Vector2
	var radius: float
	var target_angle: float
	var player_angle: float
	var engaged: bool
	var progress: float

	func _draw() -> void:
		draw_arc(center, radius, 0.0, TAU, 96, Color(1, 1, 1, 0.15), 2.0)
		var target_dir := Vector2.from_angle(target_angle)
		draw_line(center, center + target_dir * radius, Color(1.0, 0.85, 0.2, 0.9), 3.0)
		draw_circle(center + target_dir * radius, 10.0, Color(1.0, 0.85, 0.2, 0.9))
		if engaged:
			var player_dir := Vector2.from_angle(player_angle)
			draw_circle(center + player_dir * radius, 8.0, Color(0.3, 0.9, 1.0, 0.9))
		draw_arc(center, radius + 14.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 96, Color(0.3, 1.0, 0.5, 0.9), 4.0)

func _ready() -> void:
	super._ready()
	minigame_id = "mix_it"
	fundamental_name = "Proportion"
	habit_name = "Impulsiveness"
	habit_bark = "Tambah sedikit bumbu lagi... yang berani bereksperimen itu hebat!"

	var viewport_size := get_viewport_rect().size
	_center = viewport_size * 0.5
	_radius = minf(viewport_size.x, viewport_size.y) * RING_RADIUS_FACTOR
	_target_angle = -PI / 2.0

	_build_overlay()
	_build_decoy_timer()

	if beatmap_path.is_empty():
		beatmap_path = "res://assets/audio/bgm/track_4/track_4.beatmap.json"
	sync_rhythm_to_bgm(get_node_or_null("AudioStreamPlayer") as AudioStreamPlayer)

	intro_cue = "mix_intro_theo"
	guide_cues = ["mix_guide_circle", "mix_guide_temptation"]
	success_cues = ["mix_success"]
	start_announce_cue = "mix_start"
	habit_notice_cue = "mix_habit_notice"
	habit_mechanic_cue = "mix_habit_mechanic"

	run_intro_flow()

func begin_play() -> void:
	if _round_finished:
		return
	start_bgm_and_beats()
	is_running = true
	ladle_cursor.set_hover_cursor()
	# Impulsiveness dimunculkan lewat bumbu liar, bukan gauge habit generik.
	_habit_timer.stop()
	_schedule_decoy()

func _process(delta: float) -> void:
	if not is_running or _round_finished or is_habit_active:
		return
	_update_tracing(delta)
	_update_overlay()

func _update_tracing(delta: float) -> void:
	var mouse := get_viewport().get_mouse_position()
	var offset := mouse - _center
	var dist := offset.length()
	_player_angle = offset.angle()
	_engaged = absf(dist - _radius) <= _radius * RADIAL_TOLERANCE

	var angular_speed := TAU / (BEATS_PER_ROTATION * RhythmClock.seconds_per_beat())
	_target_angle = wrapf(_target_angle + angular_speed * delta, -PI, TAU - PI)
	_total_advanced += angular_speed * delta

	if _engaged:
		var error := absf(wrapf(_player_angle - _target_angle, -PI, PI))
		var error_ratio := clampf(error / PI, 0.0, 1.0)
		add_score(-error_ratio * TRACING_PENALTY_RATE * delta, false)
	else:
		add_score(-IDLE_PENALTY_RATE * delta, false)

	if _total_advanced >= TARGET_ROTATIONS * TAU:
		finish_minigame()

func _update_overlay() -> void:
	_overlay.target_angle = _target_angle
	_overlay.player_angle = _player_angle
	_overlay.engaged = _engaged
	_overlay.progress = clampf(_total_advanced / (TARGET_ROTATIONS * TAU), 0.0, 1.0)
	_overlay.queue_redraw()

# ---------------------------------------------------------------- decoy habit

func _schedule_decoy() -> void:
	if _round_finished:
		return
	_decoy_timer.start(randf_range(3.5, 5.5))

func _on_decoy_timer_timeout_habit() -> void:
	if not is_running or _round_finished or is_habit_active:
		return
	# Habit Impulsiveness: Theo & narator menjelaskan, lalu tombol liar muncul.
	trigger_old_habit()

## Habit mix_it: dialog Theo + narator + countdown, lalu tombol liar muncul.
## (Tidak memakai gauge otomatis; ini model berbasis "jangan klik".)
func trigger_old_habit() -> void:
	if is_habit_active or _round_finished:
		return
	is_habit_active = true

	# Hentikan musik & kotak selama dialog ganggu + countdown.
	_hold_bgm = true
	pause_bgm_and_beats()

	if not habit_notice_cue.is_empty():
		await say(habit_notice_cue, true)
		await wait(0.4)
	if not habit_mechanic_cue.is_empty():
		await say(habit_mechanic_cue)

	await run_countdown(3)

	# Mulai lagi musik & kotak untuk fase melawan habit.
	_hold_bgm = false
	if _bgm_player and is_instance_valid(_bgm_player):
		if _bgm_player.playing and _bgm_player.stream_paused:
			_bgm_player.stream_paused = false
		elif not _bgm_player.playing:
			play_bgm()
	if hud:
		hud.set_beat_visuals_enabled(true)

	_spawn_decoy()
	on_habit_started()

	# Beri waktu pemain untuk bertahan; bila tidak diklik, habit berhasil dilawan.
	await wait(5.0)
	if is_habit_active and _decoy_button != null:
		# Masih ada tombol liar & tidak diklik -> berhasil menahan.
		is_habit_active = false
		_clear_decoy()
		EventBus.habit_resisted.emit(habit_name)
		hud.show_bark("Berhasil menahan godaan!")
		add_score(8.0)
		on_habit_resisted()

func _spawn_decoy() -> void:
	if _decoy_button != null:
		return
	var viewport_size := get_viewport_rect().size
	_decoy_button = Button.new()
	_decoy_button.text = DECOY_INGREDIENTS.pick_random()
	_decoy_button.add_theme_font_size_override("font_size", 24)
	_decoy_button.position = Vector2(
		randf_range(viewport_size.x * 0.1, viewport_size.x * 0.8),
		randf_range(viewport_size.y * 0.1, viewport_size.y * 0.8),
	)
	_decoy_button.pressed.connect(_on_decoy_pressed)
	_decoy_layer.add_child(_decoy_button)

func _on_decoy_pressed() -> void:
	add_score(-DECOY_PENALTY)
	hud.show_bark("Menambah bumbu tanpa rencana — impulsif!")
	_clear_decoy()
	# Menuruti godaan = kebiasaan menang.
	if is_habit_active:
		_fail_habit()

func _clear_decoy() -> void:
	if _decoy_button != null:
		if is_instance_valid(_decoy_button):
			_decoy_button.queue_free()
		_decoy_button = null

func _build_overlay() -> void:
	_overlay = CircleOverlay.new()
	_overlay.center = _center
	_overlay.radius = _radius
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.position = Vector2.ZERO
	_overlay.size = get_viewport_rect().size
	add_child(_overlay)

func _build_decoy_timer() -> void:
	_decoy_layer = CanvasLayer.new()
	_decoy_layer.layer = 5
	add_child(_decoy_layer)
	_decoy_timer = Timer.new()
	_decoy_timer.one_shot = true
	_decoy_timer.timeout.connect(_on_decoy_timer_timeout_habit)
	add_child(_decoy_timer)

# ---------------------------------------------------------------- habit hooks

func on_habit_tease_begin() -> void:
	_set_visible("Character", false)

func on_habit_tease_end() -> void:
	# Habit aktif: spawn tombol liar.
	_spawn_decoy()

func on_habit_started() -> void:
	hud.show_bark("Impulsiveness: 'Tambah bumbu lagi!' Abaikan tombol liar itu.")

func on_habit_resisted() -> void:
	_clear_decoy()
	_schedule_decoy()

func on_habit_failed() -> void:
	_clear_decoy()
	_schedule_decoy()

func finish_minigame() -> void:
	_clear_decoy()
	ladle_cursor.reset_cursor()
	super.finish_minigame()

func _exit_tree() -> void:
	ladle_cursor.reset_cursor()
