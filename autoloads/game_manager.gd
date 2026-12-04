extends Node

# Pohon Korelasi Menu & Progress
var unlocked_recipes: Array[String] = ["sop_sayur"]
var mastered_fundamentals: Dictionary = {
	"cutting": false,
	"temperature": false,
	"proportion": false,
	"timing": false
}

# Reward System (Attachment / Equipment)
# Mengubah cara kerja mekanik atau memberi feedback visual/audio baru
var unlocked_attachments: Array[String] = [] 
var equipped_attachments: Dictionary = {
	"knife": "standard_knife",
	"pan": "basic_pan",
	"station": "none"
}

var current_recipe_id: String = "sop_sayur"
var is_cooking_active: bool = false

func complete_fundamental(fundamental_key: String, score: float) -> void:
	if score >= 75.0:
		mastered_fundamentals[fundamental_key] = true
		_check_recipe_unlocks()

func _check_recipe_unlocks() -> void:
	# Contoh Korelasi Pohon Menu:
	# Sop (Cutting + Temperature) + Bala-Bala (Cutting + Proportion + Timing)
	if mastered_fundamentals["cutting"] and mastered_fundamentals["proportion"]:
		if not "bala_bala" in unlocked_recipes:
			unlocked_recipes.append("bala_bala")
