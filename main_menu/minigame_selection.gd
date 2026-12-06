
extends Node2D

@export var chop_it_scene: PackedScene
@export var mix_it_scene: PackedScene
@export var heat_it_scene: PackedScene
@export var time_it_scene: PackedScene

@onready var instruction: Label = $UI/Instruction


func _ready() -> void:
	$CutStation.input_event.connect(
		_on_station_clicked.bind("chop_it")
	)

	$HeatStation.input_event.connect(
		_on_station_clicked.bind("heat_it")
	)

	#$MixStation.input_event.connect(
		#_on_station_clicked.bind("mix_it")
	#)

	#$TimeStation.input_event.connect(
		#_on_station_clicked.bind("time_it")
	#)


func _on_station_clicked(
	viewport: Node,
	event: InputEvent,
	shape_idx: int,
	station_id: String
) -> void:

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			open_minigame(station_id)


func open_minigame(station_id: String) -> void:

	var selected_scene: PackedScene

	match station_id:
		"chop_it":
			selected_scene = chop_it_scene

		"mix_it":
			selected_scene = mix_it_scene

		"heat_it":
			selected_scene = heat_it_scene

		"time_it":
			selected_scene = time_it_scene

	if selected_scene == null:
		push_warning("Minigame scene belum di-assign!")
		return

	get_tree().change_scene_to_packed(selected_scene)
