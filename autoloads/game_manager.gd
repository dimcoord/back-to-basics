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

## Di-set lewat mutation dialog saat pemain memilih "sajikan" di dapur.
var serve_confirmed: bool = false

# Urutan stasiun minigame sesuai alur memasak (bala-bala).
const STATION_ORDER: Array[String] = ["chop_it", "heat_it", "mix_it", "time_it"]

# Stasiun yang sudah diselesaikan pemain (persist antar-scene).
var completed_stations: Array[String] = []

# Minigame yang tutorial/panduannya sudah pernah dilihat (jangan diulang).
var seen_tutorials: Array[String] = []

func has_seen_tutorial(minigame_id: String) -> bool:
	return seen_tutorials.has(minigame_id)

func mark_tutorial_seen(minigame_id: String) -> void:
	if not seen_tutorials.has(minigame_id):
		seen_tutorials.append(minigame_id)


func is_station_completed(station_id: String) -> bool:
	return completed_stations.has(station_id)

func mark_station_completed(station_id: String) -> void:
	if not completed_stations.has(station_id):
		completed_stations.append(station_id)

## Stasiun berikutnya yang harus dimainkan, atau "" bila semua sudah selesai.
func get_next_station() -> String:
	for station_id in STATION_ORDER:
		if not is_station_completed(station_id):
			return station_id
	return ""

## Boleh dimainkan hanya jika stasiun ini adalah giliran berikutnya.
func can_play_station(station_id: String) -> bool:
	return get_next_station() == station_id

## Semua stasiun sudah diselesaikan.
func all_stations_completed() -> bool:
	for station_id in STATION_ORDER:
		if not is_station_completed(station_id):
			return false
	return true

func reset_station_progress() -> void:
	completed_stations.clear()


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
