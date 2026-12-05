# minigames/mix_it/mix_it.gd
extends BaseMinigame

@onready var ladle_cursor: CanvasLayer = $LadleCursor

func _ready() -> void:
	super._ready()
	minigame_id = "mix_it"
	fundamental_name = "Stirring"
	habit_name = "StirringSpontaneity"
	start_minigame()

func start_minigame() -> void:
	super.start_minigame()
	ladle_cursor.set_hover_cursor()

func finish_minigame() -> void:
	ladle_cursor.reset_cursor()
	super.finish_minigame()

func _exit_tree() -> void:
	ladle_cursor.reset_cursor()
