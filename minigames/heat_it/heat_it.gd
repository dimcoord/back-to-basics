# minigames/heat_it/heat_it.gd
extends BaseMinigame

var current_temp: float = 100.0
var target_range: Vector2 = Vector2(160.0, 180.0)
var heat_input: float = 0.0
var duration: float = 15.0
var elapsed: float = 0.0

@onready var temp_bar: ProgressBar = $TempBar

func _process(delta: float) -> void:
	if not is_running:
		return
		
	elapsed += delta
	if elapsed >= duration:
		finish_minigame()
		return

	# Kontrol api pemain (tahan klik untuk menaikkan api)
	if Input.is_action_pressed("increase_heat"):
		current_temp += 35.0 * delta
	else:
		current_temp -= 20.0 * delta

	# Efek Overconfident: MC diam-diam menyalakan "Turbo Flame" atau menyembunyikan bar suhu
	if is_habit_active:
		current_temp += 30.0 * delta # Api melonjak drastis
		temp_bar.modulate.a = 0.15    # MC terlalu PD sampai tidak melihat indikator suhu

	current_temp = clamp(current_temp, 25.0, 250.0)
	temp_bar.value = current_temp

	# Cek apakah di luar zona aman
	if current_temp < target_range.x or current_temp > target_range.y:
		fundamental_score -= 8.0 * delta

func _input(event: InputEvent) -> void:
	# Klik kenop kompor untuk mengembalikan kontrol api manual
	if is_habit_active and event.is_action_pressed("resist_habit"):
		temp_bar.modulate.a = 1.0
		resolve_old_habit()
