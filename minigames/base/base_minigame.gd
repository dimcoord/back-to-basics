class_name BaseMinigame
extends Node2D

signal minigame_finished(passed: bool)

@export var dialogue_resource: DialogueResource
@export var balloon_scene: PackedScene


@export var minigame_id: String = "base"
@export var fundamental_name: String = "Cutting"
@export var habit_name: String = "Perfectionist"
@export var habit_trigger_interval: Vector2 = Vector2(4.0, 8.0) # Detik acak

var fundamental_score: float = 100.0
var is_running: bool = false
var is_habit_active: bool = false

@onready var habit_timer: Timer = Timer.new()

func _ready() -> void:
	add_child(habit_timer)
	habit_timer.one_shot = true
	habit_timer.timeout.connect(_on_habit_timer_timeout)

func start_minigame() -> void:
	is_running = true
	fundamental_score = 100.0
	EventBus.minigame_started.emit(minigame_id)
	_schedule_next_habit()

func _schedule_next_habit() -> void:
	if not is_running:
		return
	var wait_time = randf_range(habit_trigger_interval.x, habit_trigger_interval.y)
	habit_timer.start(wait_time)

func _on_habit_timer_timeout() -> void:
	if is_running and not is_habit_active:
		trigger_old_habit()

# Override di masing-masing child minigame
func trigger_old_habit() -> void:
	is_habit_active = true
	EventBus.habit_triggered.emit(habit_name, 1.0)

func resolve_old_habit() -> void:
	is_habit_active = false
	EventBus.habit_resisted.emit(habit_name)
	_schedule_next_habit()

func finish_minigame() -> void:
	is_running = false
	habit_timer.stop()
	var grade = "C"
	if fundamental_score >= 90: grade = "S"
	elif fundamental_score >= 75: grade = "A"
	elif fundamental_score >= 50: grade = "B"
	
	GameManager.complete_fundamental(fundamental_name.to_lower(), fundamental_score)
	EventBus.minigame_completed.emit(minigame_id, fundamental_score, grade)
