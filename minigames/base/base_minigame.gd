class_name BaseMinigame
extends Node2D

signal minigame_finished(passed: bool)

const HABIT_START_METER: float = 40.0
const HABIT_RISE_PER_BEAT: float = 14.0
const HABIT_HIT_REDUCTION: float = 22.0
const HABIT_PERFECT_REDUCTION: float = 32.0
const HABIT_MISCLICK_PENALTY: float = 6.0

## Jumlah ketukan berhasil saat latihan sebelum gameplay sungguhan mulai.
const PRACTICE_REQUIRED_HITS: int = 4
## Jendela toleransi "tepat di beat" saat latihan.
const PRACTICE_BEAT_WINDOW: float = 0.1

## Path dialog bersama untuk semua minigame.
const DIALOGUE_PATH := "res://narrative/generic_retries/levels/minigame_dialogue.dialogue"

@export var dialogue_resource: DialogueResource
@export var balloon_scene: PackedScene

@export var minigame_id: String = "base"
@export var fundamental_name: String = "Cutting"
@export var habit_name: String = "Perfectionist"
@export var habit_bark: String = ""
@export var habit_trigger_interval: Vector2 = Vector2(6.0, 9.0)

# ---------------------------------------------------------------- rhythm sync
# Chart beat per-kotak (JSON hasil tools/generate_beatmap.py). Bila diisi,
# kotak menyala mengikuti daftar waktu ini (bebas jumlahnya, tidak harus 4).
# Bila kosong, dipakai metronom song_bpm + beat_offset di bawah.
@export_file("*.json") var beatmap_path: String = ""
# BPM lagu BGM minigame ini. Biarkan 0 untuk memakai DEFAULT_SONG_BPM;
# isi angka manual bila hasil analisis terasa kurang pas (mode metronom).
@export var song_bpm: float = 0.0
# Geser ketukan pertama (detik). Naikkan bila ketukan terasa telat,
# turunkan bila terasa terlalu cepat. Bisa negatif.
@export var beat_offset: float = 0.0

## BPM cadangan bila song_bpm di Inspector dibiarkan 0.
const DEFAULT_SONG_BPM: float = 80.0

# ---------------------------------------------------------------- cue dialog
# Diisi di _ready tiap minigame (default kosong = lewati tahap terkait).

## Cue pembuka dari Theo (dianggap dialog karakter).
var intro_cue: String = ""
## Cue panduan dari sistem. Ditampilkan berurutan.
var guide_cues: Array[String] = []
## Cue apresiasi setelah latihan berhasil (sistem).
var success_cues: Array[String] = []
## Cue "kita mulai" sebelum countdown (sistem).
var start_announce_cue: String = ""
## Cue pengingat bila latihan sering gagal (sistem, cue bersama).
var practice_reminder_cue: String = "practice_reminder"
## Cue Theo menyadari kebiasaan lama muncul.
var habit_notice_cue: String = ""
## Cue narator menjelaskan mekanik melawan kebiasaan.
var habit_mechanic_cue: String = ""

## Teks prompt latihan & tombol aksinya.
var practice_instruction: String = "Tekan [SPASI] tepat saat TITIK BEAT menyala."
var practice_action: StringName = &"chop"

var fundamental_score: float = 100.0
var is_running: bool = false
var is_habit_active: bool = false

var hud: MinigameHUD
var _habit_gauge: float = 0.0
var _habit_timer: Timer
var _round_finished: bool = false
var _balloon: CanvasLayer

var _char_base_pos: Vector2
var _char_base_scale: Vector2
var _char_cached: bool = false

## BGM minigame (disiapkan di sync_rhythm_to_bgm, diputar saat mulai).
var _bgm_player: AudioStreamPlayer
var _chart_data: Array[float] = []
## Node metronome untuk bunyi countdown (opsional).
var _metronome: AudioStreamPlayer
## Interval klik metronome (detik). Dari analisis metronome_123.wav = 0.6275s.
var metronome_interval: float = 0.6275
## Saat true, say() tidak melanjutkan musik setelah dialog (dipakai alur habit).
var _hold_bgm: bool = false

func _ready() -> void:
	_habit_timer = Timer.new()
	_habit_timer.one_shot = true
	_habit_timer.timeout.connect(_on_habit_timer_timeout)
	add_child(_habit_timer)

	hud = MinigameHUD.new()
	add_child(hud)

	# Node metronome opsional untuk bunyi countdown.
	_metronome = get_node_or_null("Metronome") as AudioStreamPlayer

# ------------------------------------------------------------ rhythm helper

## Siapkan BGM & beat, TANPA memutar musik. Musik baru dinyalakan saat
## gameplay dimulai (setelah countdown) lewat start_bgm_and_beats().
func sync_rhythm_to_bgm(player: AudioStreamPlayer) -> void:
	if player == null or player.stream == null:
		return
	_bgm_player = player
	AudioHelper.enable_loop(player)
	player.volume_db = 0.0

	# Mode chart per-kotak bila beatmap tersedia.
	_chart_data = _load_beatmap()
	if not _chart_data.is_empty():
		# Jumlah kotak mengikuti banyaknya onset (dibatasi agar tak penuh layar).
		if hud:
			hud.set_dot_count(clampi(_chart_data.size(), 4, 12))
	# Kotak beat jangan berkedip sebelum gameplay mulai.
	if hud:
		hud.set_beat_visuals_enabled(false)

## Nyalakan musik + kotak beat tepat saat gameplay dimulai.
## Selalu restart lagu dari awal dan reset state kotak.
func start_bgm_and_beats() -> void:
	if _bgm_player and is_instance_valid(_bgm_player):
		_bgm_player.play(0.0) # mulai dari awal

	if not _chart_data.is_empty() and _bgm_player:
		var loop_len := _bgm_player.stream.get_length()
		RhythmClock.sync_to_bgm_chart(_bgm_player, _chart_data, loop_len)
	elif _bgm_player:
		RhythmClock.sync_to_bgm(_bgm_player, effective_song_bpm(), beat_offset)

	if hud:
		hud.reset_beat_visuals()
		hud.set_beat_visuals_enabled(true)

## Mulai putar musik (mis. saat latihan) tanpa reset state.
func play_bgm() -> void:
	if _bgm_player and is_instance_valid(_bgm_player):
		_bgm_player.play()
		var loop_len := _bgm_player.stream.get_length()
		if not _chart_data.is_empty():
			RhythmClock.sync_to_bgm_chart(_bgm_player, _chart_data, loop_len)
		else:
			RhythmClock.sync_to_bgm(_bgm_player, effective_song_bpm(), beat_offset)
		if hud:
			hud.set_beat_visuals_enabled(true)

## Hentikan musik & kotak beat (mis. saat dialog).
func pause_bgm_and_beats() -> void:
	if _bgm_player and is_instance_valid(_bgm_player) and _bgm_player.playing:
		_bgm_player.stream_paused = true
	if hud:
		hud.set_beat_visuals_enabled(false)

## Lanjutkan musik & kotak beat setelah dialog.
func resume_bgm_and_beats() -> void:
	if _bgm_player and is_instance_valid(_bgm_player) and _bgm_player.stream_paused:
		_bgm_player.stream_paused = false
	if hud:
		hud.set_beat_visuals_enabled(true)

func stop_bgm() -> void:
	if _bgm_player and is_instance_valid(_bgm_player):
		_bgm_player.stop()

## Muat daftar waktu onset dari beatmap JSON. Kosong bila tidak ada/gagal.
func _load_beatmap() -> Array[float]:
	var out: Array[float] = []
	if beatmap_path.is_empty():
		return out
	var f := FileAccess.open(beatmap_path, FileAccess.READ)
	if f == null:
		push_warning("BaseMinigame: beatmap tidak bisa dibuka: %s" % beatmap_path)
		return out
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("times"):
		push_warning("BaseMinigame: format beatmap tidak valid: %s" % beatmap_path)
		return out
	for t in parsed["times"]:
		out.append(float(t))
	return out

## BPM yang dipakai: song_bpm dari Inspector, atau DEFAULT_SONG_BPM bila 0.
func effective_song_bpm() -> float:
	return song_bpm if song_bpm > 0.0 else DEFAULT_SONG_BPM

# ------------------------------------------------------------ live calibration

## Saat playtest, gunakan tombol panah untuk menggeser offset/BPM agar pas.
## Tekan F1 untuk menyalakan/mematikan mode kalibrasi (default aktif di debug).
var _calibrating: bool = true

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not _calibrating:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	match event.keycode:
		KEY_F1:
			_calibrating = not _calibrating
			print("[RhythmCal] mode=", _calibrating)
		KEY_LEFT:
			beat_offset -= 0.01
			_apply_calibration()
		KEY_RIGHT:
			beat_offset += 0.01
			_apply_calibration()
		KEY_DOWN:
			song_bpm = effective_song_bpm() - 0.5
			_apply_calibration()
		KEY_UP:
			song_bpm = effective_song_bpm() + 0.5
			_apply_calibration()
		KEY_0:
			song_bpm = 0.0
			beat_offset = 0.0
			_apply_calibration()
		_:
			return
	get_viewport().set_input_as_handled()

func _apply_calibration() -> void:
	RhythmClock.bpm = effective_song_bpm()
	RhythmClock.clear_sync()
	var player := get_node_or_null("AudioStreamPlayer") as AudioStreamPlayer
	if player and player.playing:
		RhythmClock.sync_to_bgm(player, effective_song_bpm(), beat_offset)
	print("[RhythmCal] song_bpm=%.1f offset=%.2f" % [effective_song_bpm(), beat_offset])

# ------------------------------------------------------------ dialogue helpers

## Tampilkan dialog (cue) sambil mem-pause gameplay, tunggu sampai selesai.
## with_character = true bila cue ini milik karakter (Theo), supaya portrait +
## overlay gelap muncul. Untuk narator/sistem, false.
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
	_balloon.process_mode = Node.PROCESS_MODE_ALWAYS
	var tree := get_tree()
	if tree == null:
		return

	if with_character:
		dialogue_character_begin()

	# Saat dialog: hentikan musik & kedipan kotak.
	var bgm_was_playing := _bgm_player != null and is_instance_valid(_bgm_player) and _bgm_player.playing
	if bgm_was_playing:
		pause_bgm_and_beats()

	# Jaga state pause sebelumnya: dialog selalu mem-pause, lalu dikembalikan.
	var was_paused: bool = tree.paused
	tree.paused = true
	await _balloon.tree_exited
	_balloon = null
	if is_instance_valid(tree):
		tree.paused = was_paused

	# Lanjutkan musik hanya bila memang sedang bermain dan tidak ditahan.
	if bgm_was_playing and is_running and not _hold_bgm:
		resume_bgm_and_beats()

	if with_character:
		dialogue_character_end()

## Hook karakter: default menampilkan Theo + DarkOverlay, menyembunyikan Character.
func dialogue_character_begin() -> void:
	_set_visible("Theo", true)
	_set_visible("DarkOverlay", true)
	_set_visible("Character", false)

func dialogue_character_end() -> void:
	_set_visible("Theo", false)
	_set_visible("DarkOverlay", false)

## Jeda singkat (tetap berjalan walau tree di-pause).
func wait(seconds: float) -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(seconds, true).timeout

func run_countdown(from_value: int = 3) -> void:
	# Bunyikan metronome selama countdown (bila ada), agar angka mengikuti klik.
	if _metronome and is_instance_valid(_metronome):
		_metronome.play()
	if hud:
		await hud.play_countdown(from_value, metronome_interval)
	else:
		await wait(metronome_interval * from_value)
	if _metronome and is_instance_valid(_metronome):
		_metronome.stop()

# ------------------------------------------------------------ node helpers

func _set_visible(node_name: String, value: bool) -> void:
	var node := get_node_or_null(node_name)
	if node and node is CanvasItem:
		node.visible = value

func _cache_character() -> void:
	var c := get_node_or_null("Character") as Node2D
	if c == null:
		return
	_char_base_pos = c.position
	_char_base_scale = c.scale
	_char_cached = true

func show_character_immediate() -> void:
	var c := get_node_or_null("Character") as Node2D
	if c == null:
		return
	if _char_cached:
		c.position = _char_base_pos
		c.scale = _char_base_scale
	c.visible = true

func slide_character_in() -> void:
	var c := get_node_or_null("Character") as Node2D
	if c == null:
		return
	if _char_cached:
		c.position = _char_base_pos
		c.scale = _char_base_scale
	c.visible = true
	if not is_inside_tree():
		return
	var width := get_viewport_rect().size.x
	var base := c.position
	c.position = base + Vector2(-width * 0.6, 0)
	var tw := create_tween()
	tw.tween_property(c, "position", base, 0.6)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# ------------------------------------------------------------ intro flow

## Alur pembuka standar: Theo -> guide -> latihan -> apresiasi -> countdown.
## Turunan memanggil ini di _ready, setelah mengisi cue dialog.
func run_intro_flow() -> void:
	prepare_minigame()
	_habit_timer.stop()
	_cache_character()

	if GameManager.has_seen_tutorial(minigame_id):
		show_character_immediate()
		await run_countdown(3)
		begin_play()
		return

	# 1) Theo membuka.
	if not intro_cue.is_empty():
		await say(intro_cue, true)

	# 2) Bianca (Character) masuk begitu Theo selesai.
	slide_character_in()
	await wait(0.6)

	# 3) Panduan sistem.
	for cue in guide_cues:
		if cue.is_empty():
			continue
		await say(cue)
		await wait(0.3)

	# 4) Latihan beat — musik mulai di sini agar pemain bisa merasakan iramanya.
	play_bgm()
	await practice_until_hits()

	# 5) Apresiasi + pengumuman mulai.
	for cue in success_cues:
		if cue.is_empty():
			continue
		await say(cue)
		await wait(0.3)
	if not start_announce_cue.is_empty():
		await say(start_announce_cue)
		await wait(0.3)

	GameManager.mark_tutorial_seen(minigame_id)
	await run_countdown(3)
	begin_play()

## Mulai gameplay sungguhan. Turunan boleh override (mis. mix_it),
## tapi wajib memanggil start_bgm_and_beats() agar musik & kotak aktif.
func begin_play() -> void:
	if _round_finished:
		return
	start_bgm_and_beats()
	is_running = true
	_schedule_next_habit()

# ------------------------------------------------------------ practice

func practice_until_hits() -> void:
	var hits := 0
	var misses := 0
	_update_practice_prompt(hits)

	var tree := get_tree()
	if tree:
		tree.paused = true

	while hits < PRACTICE_REQUIRED_HITS:
		if not is_inside_tree():
			break
		var pressed := await _practice_beat_cycle()
		if pressed:
			hits += 1
			misses = 0
			if hud:
				hud.show_bark("Bagus! %d/%d" % [hits, PRACTICE_REQUIRED_HITS])
		else:
			misses += 1
			if hud:
				hud.show_bark("Meleset—ikuti nyala titik beat. (%d/%d)" % [hits, PRACTICE_REQUIRED_HITS])
			if misses >= 4:
				misses = 0
				await say(practice_reminder_cue)
				_update_practice_prompt(hits)

	if tree:
		tree.paused = false
	if hud:
		hud.hide_practice_prompt()

func _update_practice_prompt(hits: int) -> void:
	if hud:
		hud.show_practice_prompt("%s (%d/%d)" % [practice_instruction, hits, PRACTICE_REQUIRED_HITS])

## Tunggu satu siklus beat; kembalikan true bila tombol ditekan tepat di beat.
func _practice_beat_cycle() -> bool:
	var guard := 0.0
	while not RhythmClock.is_on_beat(PRACTICE_BEAT_WINDOW) and guard < 5.0:
		if not is_inside_tree():
			return false
		await get_tree().process_frame
		guard += get_process_delta_time()

	var window := 0.0
	var pressed := false
	while window < 0.35:
		if not is_inside_tree():
			return false
		await get_tree().process_frame
		window += get_process_delta_time()
		if Input.is_action_just_pressed(practice_action):
			pressed = true
			break

	while RhythmClock.is_on_beat(PRACTICE_BEAT_WINDOW):
		if not is_inside_tree():
			return false
		await get_tree().process_frame
	return pressed

# ------------------------------------------------------------ setup / scoring

func start_minigame() -> void:
	prepare_minigame()
	is_running = true
	_schedule_next_habit()

## Siapkan HUD & skor tanpa mulai berjalan / menjadwalkan habit.
func prepare_minigame() -> void:
	_round_finished = false
	fundamental_score = 100.0
	hud.setup(fundamental_name, habit_name)
	hud.set_score(fundamental_score)
	EventBus.minigame_started.emit(minigame_id)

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

## Alur kebiasaan standar: Tease -> Theo sadar -> narator -> countdown -> gauge.
func trigger_old_habit() -> void:
	if is_habit_active or _round_finished:
		return
	is_habit_active = true

	# Hentikan musik & kotak selama dialog ganggu + countdown.
	_hold_bgm = true
	pause_bgm_and_beats()

	on_habit_tease_begin()

	if not habit_notice_cue.is_empty():
		await say(habit_notice_cue, true)
		await wait(0.4)
	if not habit_mechanic_cue.is_empty():
		await say(habit_mechanic_cue)

	await run_countdown(3)

	on_habit_tease_end()

	# Mulai lagi musik & kotak untuk fase melawan habit.
	_hold_bgm = false
	if _bgm_player and is_instance_valid(_bgm_player):
		if _bgm_player.playing and _bgm_player.stream_paused:
			_bgm_player.stream_paused = false
		elif not _bgm_player.playing:
			play_bgm()
	if hud:
		hud.set_beat_visuals_enabled(true)

	_habit_gauge = HABIT_START_METER
	if hud:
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
		if hud:
			hud.flash_habit_hit("SEMPRONA" if perfect else "BAGUS")
		_push_habit_gauge()
		if _habit_gauge <= 0.0:
			resolve_old_habit()
	else:
		_habit_gauge += HABIT_MISCLICK_PENALTY
		if hud:
			hud.flash_habit_fail()
		_push_habit_gauge()

func _push_habit_gauge() -> void:
	if hud:
		hud.set_habit_meter(_habit_gauge)
	if _habit_gauge >= 100.0:
		_fail_habit()

func _fail_habit() -> void:
	is_habit_active = false
	if RhythmClock.beat.is_connected(_on_habit_beat):
		RhythmClock.beat.disconnect(_on_habit_beat)
	if hud:
		hud.hide_habit()
		hud.show_bark("Terkalah oleh %s..." % habit_name)
	add_score(-12.0)
	on_habit_failed()
	_schedule_next_habit()

func resolve_old_habit() -> void:
	is_habit_active = false
	if RhythmClock.beat.is_connected(_on_habit_beat):
		RhythmClock.beat.disconnect(_on_habit_beat)
	if hud:
		hud.hide_habit()
	EventBus.habit_resisted.emit(habit_name)
	if hud:
		hud.show_bark("Berhasil melawan %s!" % habit_name)
	add_score(8.0)
	on_habit_resisted()
	_schedule_next_habit()

# Hook untuk minigame turunan
func on_habit_tease_begin() -> void:
	pass

func on_habit_tease_end() -> void:
	pass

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
		hud.set_beat_visuals_enabled(false)
	stop_bgm()

	var grade := "C"
	if fundamental_score >= 90: grade = "S"
	elif fundamental_score >= 75: grade = "A"
	elif fundamental_score >= 50: grade = "B"

	GameManager.complete_fundamental(fundamental_name.to_lower(), fundamental_score)
	if fundamental_score >= 50.0 and minigame_id != "base":
		GameManager.mark_station_completed(minigame_id)
	if hud:
		hud.set_score(fundamental_score)
		hud.show_result(fundamental_score, grade, true)
	EventBus.minigame_completed.emit(minigame_id, fundamental_score, grade)
	minigame_finished.emit(fundamental_score >= 50.0)
