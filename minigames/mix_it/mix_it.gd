# stages/kitchen_hub.gd
extends Node2D

@onready var recipe_book_ui: Control = $UI/RecipeBookPanel
@onready var prep_table: Area2D = $PrepTable
@onready var minigame_container: Node2D = $MinigameContainer

var required_ingredients: Array[String] = ["kol", "wortel", "tepung", "air"]
var placed_ingredients: Array[String] = []
var is_book_open: bool = false

func _ready() -> void:
	recipe_book_ui.visible = false
	EventBus.ingredient_dropped_on_table.connect(_on_ingredient_placed)

# Tombol fisik Buku Resep di meja dapur
func _on_recipe_book_button_pressed() -> void:
	is_book_open = !is_book_open
	recipe_book_ui.visible = is_book_open
	
	# Buku resep tidak bisa dibuka sembari memasak
	get_tree().paused = is_book_open 
	EventBus.recipe_book_toggled.emit(is_book_open)

func _on_ingredient_placed(ingredient_id: String) -> void:
	if is_book_open:
		return
		
	if ingredient_id in required_ingredients and not ingredient_id in placed_ingredients:
		placed_ingredients.append(ingredient_id)
		_check_ready_to_cook()

func _check_ready_to_cook() -> void:
	if placed_ingredients.size() == required_ingredients.size():
		# Semua bahan terkumpul -> Mulai urutan minigame (Chop It -> Mix It -> Heat It)
		_launch_minigame("res://minigames/chop_it/chop_it.tscn")

func _launch_minigame(scene_path: String) -> void:
	var mg_scene = load(scene_path).instantiate()
	minigame_container.add_child(mg_scene)
	mg_scene.start_minigame()
