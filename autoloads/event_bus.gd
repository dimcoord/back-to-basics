extends Node

# Lifecycle Minigame
signal minigame_started(minigame_name: String)
signal minigame_completed(minigame_name: String, score: float, grade: String)
signal minigame_failed(minigame_name: String, reason: String)

# Sistem Old Habit (Distraksi)
signal habit_triggered(habit_name: String, intensity: float)
signal habit_resisted(habit_name: String)

# Gameplay Dapur & Buku Resep
signal ingredient_dropped_on_table(ingredient_id: String)
signal recipe_book_toggled(is_open: bool)
