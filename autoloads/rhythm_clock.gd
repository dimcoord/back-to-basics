extends Node

signal beat(beat_index: int)
signal bar(bar_index: int)

## Mode timer sederhana (dipakai bila tidak ada chart/BGM).
@export var bpm: float = 72.0
@export var beats_per_bar: int = 4

var beat_index: int = 0

var _time_since_beat: float = 0.0

# ---------------------------------------------------------------- BGM sync
## Bila di-set, ketukan disinkronkan ke posisi playback lagu (mode metronom).
var _sync_player: AudioStreamPlayer
var _sync_offset: float = 0.0
var _sync_last_pos: float = -1.0

# ---------------------------------------------------------------- chart mode
## Daftar waktu onset (detik) dari lagu. Bila tidak kosong, ini yang dipakai
## (bukan metronom). Panjangnya bebas (tidak harus 4 ketukan).
var _chart: Array[float] = []
var _chart_cursor: int = 0
var _chart_loop_length: float = 0.0
var _chart_mode: bool = false

func _ready() -> void:
	# Ketukan tetap berjalan walau game di-pause (dipakai saat latihan/guide).
	process_mode = Node.PROCESS_MODE_ALWAYS

# ---------------------------------------------------------------- public API

## Mode metronom: sinkron ke BGM memakai BPM tetap.
func sync_to_bgm(player: AudioStreamPlayer, song_bpm: float, offset_seconds: float = 0.0) -> void:
	_chart_mode = false
	_chart.clear()
	_sync_player = player
	bpm = song_bpm
	_sync_offset = offset_seconds
	_sync_last_pos = -1.0
	_time_since_beat = 0.0
	beat_index = 0

## Mode chart: sinkron ke BGM memakai daftar waktu onset per-kotak.
## times: daftar detik onset (urut naik). loop_length: panjang lagu (detik).
func sync_to_bgm_chart(player: AudioStreamPlayer, times: Array[float], loop_length: float = 0.0) -> void:
	_sync_player = player
	_chart = times.duplicate()
	_chart.sort()
	_chart_cursor = 0
	_chart_loop_length = loop_length
	_chart_mode = true
	_sync_offset = 0.0
	_sync_last_pos = -1.0
	_time_since_beat = 0.0
	beat_index = 0

func clear_sync() -> void:
	_sync_player = null
	_chart.clear()
	_chart_mode = false

## Set cursor chart ke onset yang sesuai posisi playback sekarang, tanpa
## memancarkan beat untuk onset yang sudah lewat (mencegah kotak macet).
func seek_to_current_position() -> void:
	if not _chart_mode or _chart.is_empty():
		return
	var pos := _playback_position()
	_chart_cursor = 0
	while _chart_cursor < _chart.size() and _chart[_chart_cursor] <= pos:
		_chart_cursor += 1
	# Selaraskan indeks beat dengan jumlah onset yang sudah lewat (tanpa emit).
	beat_index = _chart_cursor
	_sync_last_pos = pos
	if _chart_cursor > 0:
		_time_since_beat = pos - _chart[_chart_cursor - 1]
	else:
		_time_since_beat = pos + 1e9

func is_chart_mode() -> bool:
	return _chart_mode

func is_synced() -> bool:
	if _sync_player == null or not is_instance_valid(_sync_player):
		return false
	if not _sync_player.playing:
		return false
	# Saat musik di-pause (mis. dialog), jangan majukan beat.
	if _sync_player.stream_paused:
		return false
	return true

func chart_times() -> Array[float]:
	return _chart

# ---------------------------------------------------------------- process

func _process(delta: float) -> void:
	# Bila ada player sinkron: ketukan hanya maju saat musik benar-benar main.
	if _sync_player != null and is_instance_valid(_sync_player):
		if not is_synced():
			return # musik di-pause / berhenti -> beat diam
		if _chart_mode:
			_process_chart()
		else:
			_process_metronome()
		return

	# Fallback: timer sederhana (tanpa BGM).
	var spb := seconds_per_beat()
	_time_since_beat += delta
	while _time_since_beat >= spb:
		_time_since_beat -= spb
		_emit_beat()

## Posisi playback aktual (dikoreksi latency) untuk akurasi ketukan.
func _playback_position() -> float:
	var pos := _sync_player.get_playback_position()
	pos += AudioServer.get_time_since_last_mix()
	pos -= AudioServer.get_output_latency()
	return maxf(pos - _sync_offset, 0.0)

# ---------------------------------------------------------------- metronome

func _process_metronome() -> void:
	var pos := _playback_position()
	var spb := seconds_per_beat()

	# Audio loop: posisi mundur tajam -> hitung sebagai lanjutan ketukan.
	if _sync_last_pos >= 0.0 and pos + 0.5 < _sync_last_pos:
		_time_since_beat = 0.0
	_sync_last_pos = pos

	_time_since_beat = fmod(pos, spb)
	var target_index := int(floor(pos / spb))
	while beat_index < target_index:
		_emit_beat()

# ---------------------------------------------------------------- chart

func _process_chart() -> void:
	var pos := _playback_position()
	var last_index := _chart.size() - 1

	# Deteksi loop audio: posisi mundur (ambang kecil) ATAU cursor sudah di
	# ujung tapi posisi kini di awal lagu. Reset cursor agar kotak jalan lagi.
	var looped := _sync_last_pos >= 0.0 and pos + 0.01 < _sync_last_pos
	if not looped and _chart_cursor >= _chart.size() and _chart.size() > 0 \
			and pos <= _chart[last_index]:
		looped = true
	if looped:
		_chart_cursor = 0
		_sync_last_pos = -1.0
	_sync_last_pos = pos

	# Majukan cursor melewati semua onset yang sudah terlewati.
	while _chart_cursor < _chart.size() and _chart[_chart_cursor] <= pos:
		_chart_cursor += 1
		_emit_beat()

	# Waktu sejak onset terakhir (untuk phase & is_on_beat).
	if _chart_cursor > 0:
		_time_since_beat = pos - _chart[_chart_cursor - 1]
	else:
		_time_since_beat = pos + 1e9 # belum ada onset

func _beat_time_at(index: int) -> float:
	# Waktu onset ke-index dengan dukungan wrap untuk loop.
	if _chart.is_empty():
		return 0.0
	var size := _chart.size()
	if index < 0:
		return _chart[size - 1] - _chart_loop_length if _chart_loop_length > 0.0 else _chart[0]
	if index >= size:
		return _chart[0] + _chart_loop_length if _chart_loop_length > 0.0 else _chart[size - 1]
	return _chart[index]

# ---------------------------------------------------------------- beat math

func _emit_beat() -> void:
	beat_index += 1
	beat.emit(beat_index)
	if beat_index % beats_per_bar == 0:
		bar.emit(beat_index / beats_per_bar)

func seconds_per_beat() -> float:
	return 60.0 / maxf(bpm, 1.0)

## Fase 0..1 menuju ketukan berikutnya.
func get_beat_phase() -> float:
	var nxt := time_to_next_beat()
	var full := _current_beat_interval()
	if full <= 0.0:
		return 0.0
	return clampf(1.0 - nxt / full, 0.0, 1.0)

func _current_beat_interval() -> float:
	if _chart_mode and _chart.size() >= 2:
		var a := _beat_time_at(_chart_cursor - 1)
		var b := _beat_time_at(_chart_cursor)
		var d := b - a
		if _chart_loop_length > 0.0 and d <= 0.0:
			d += _chart_loop_length
		return maxf(d, 0.001)
	return seconds_per_beat()

func time_to_next_beat() -> float:
	if _chart_mode:
		var pos := _sync_last_pos if _sync_last_pos >= 0.0 else 0.0
		var nxt := _beat_time_at(_chart_cursor)
		if _chart_loop_length > 0.0 and nxt < pos - 0.001:
			nxt += _chart_loop_length
		return maxf(nxt - pos, 0.0)
	return maxf(seconds_per_beat() - _time_since_beat, 0.0)

## Apakah posisi kini dekat sebuah onset (untuk penilaian hit).
func is_on_beat(tolerance_seconds: float = 0.12) -> bool:
	if _chart_mode:
		if _chart.is_empty():
			return false
		var pos := _sync_last_pos if _sync_last_pos >= 0.0 else 0.0
		# Jarak ke onset terakhir dan onset berikutnya; pilih yang terdekat.
		var last_t := _beat_time_at(_chart_cursor - 1)
		var next_t := _beat_time_at(_chart_cursor)
		if _chart_loop_length > 0.0 and next_t < pos - 0.001:
			next_t += _chart_loop_length
		var d_last := absf(pos - last_t)
		var d_next := absf(next_t - pos)
		return minf(d_last, d_next) <= tolerance_seconds
	return _time_since_beat <= tolerance_seconds or time_to_next_beat() <= tolerance_seconds
