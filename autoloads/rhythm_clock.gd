extends Node

signal beat(beat_index: int)
signal bar(bar_index: int)

@export var bpm: float = 72.0
@export var beats_per_bar: int = 4

var beat_index: int = 0

var _time_since_beat: float = 0.0


func _ready() -> void:
	# Ketukan tetap berjalan walau game di-pause (dipakai saat latihan/guide).
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	var spb := seconds_per_beat()
	_time_since_beat += delta
	while _time_since_beat >= spb:
		_time_since_beat -= spb
		beat_index += 1
		beat.emit(beat_index)
		if beat_index % beats_per_bar == 0:
			bar.emit(beat_index / beats_per_bar)


func seconds_per_beat() -> float:
	return 60.0 / maxf(bpm, 1.0)


func get_beat_phase() -> float:
	return clampf(_time_since_beat / seconds_per_beat(), 0.0, 1.0)


func time_to_next_beat() -> float:
	return maxf(seconds_per_beat() - _time_since_beat, 0.0)


func is_on_beat(tolerance_seconds: float = 0.12) -> bool:
	return _time_since_beat <= tolerance_seconds or time_to_next_beat() <= tolerance_seconds
