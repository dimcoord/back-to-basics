# minigames/heat_it/heat_it.gd
extends BaseMinigame

var current_temp: float = 25.0
var target_range: Vector2 = Vector2(160.0, 180.0)
var heat_input: float = 0.0
var duration: float = 15.0

@onready var timer: Timer = $Timer
@onready var timer_label: Label = $TimerLabel
@onready var temp_bar: ProgressBar = $TempBar
@onready var temp_label: Label = $TempBar/Label
@onready var impatience_meter: ProgressBar = $ImpatienceMeter
@onready var impatience_timer: Timer = $ImpatienceMeter/ImpatienceTimer
@onready var stove: AnimatedSprite2D = $Stove
@onready var pan: AnimatedSprite2D = $Pan
@onready var heat_slider: VSlider = $HSlider
@onready var impatience: CanvasLayer = $Impatience
@onready var impatience_delay: Timer = $Impatience/Delay

func _ready() -> void:
	super._ready()
	timer.timeout.connect(_on_timer_timeout)
	timer_label.text = str(ceili(timer.wait_time))
	temp_label.text = "%d°C" % roundi(current_temp)
	heat_slider.min_value = 0.0
	heat_slider.max_value = 3.0
	heat_slider.step = 1.0
	heat_slider.value = 0.0
	heat_slider.modulate.a = 0.0
	heat_slider.mouse_filter = Control.MOUSE_FILTER_STOP
	heat_slider.value_changed.connect(_on_heat_slider_value_changed)
	impatience.visible = false
	impatience_delay.stop()
	impatience.connect("impatience_resolved", _on_impatience_resolved)
	_apply_stove_animation()
	_apply_pan_animation()
	start_minigame()

func start_minigame() -> void:
	super.start_minigame()
	timer.start()
	impatience_timer.start()

func _on_heat_slider_value_changed(value: float) -> void:
	_apply_stove_animation()

func _apply_stove_animation() -> void:
	if not is_instance_valid(heat_slider) or not is_instance_valid(stove):
		return
	match int(roundf(heat_slider.value)):
		3:
			stove.animation = &"large_fire"
		2:
			stove.animation = &"medium_fire"
		1:
			stove.animation = &"small_fire"
		_:
			stove.animation = &"off"
	stove.play()

func _apply_pan_animation() -> void:
	if not is_instance_valid(pan):
		return
	var target := &"warm"
	if temp_bar.value < 30.0:
		target = &"cold"
	elif temp_bar.value > 175.0:
		target = &"hot"
	if pan.animation != target:
		pan.animation = target
		pan.play()

func _process(delta: float) -> void:
	if not is_running:
		return

	# Kontrol api pemain lewat kenop kompor (0 = mati, 1 = api kecil, 2 = api sedang, 3 = api besar)
	match int(roundf(heat_slider.value)):
		0:
			current_temp -= 5.0 * delta
		1:
			current_temp += 5.0 * delta
		2:
			current_temp += 10.0 * delta
		3:
			current_temp += 15.0 * delta

	current_temp = clamp(current_temp, 25.0, 500.0)
	temp_bar.value = current_temp
	temp_label.text = "%d°C" % roundi(current_temp)
	_apply_pan_animation()
	timer_label.text = str(ceili(timer.time_left))
	impatience_meter.value = clamp((1.0 - impatience_timer.time_left / impatience_timer.wait_time) * 100.0, 0.0, 100.0)

	# Cek apakah di luar zona aman
	if current_temp < target_range.x or current_temp > target_range.y:
		fundamental_score -= 8.0 * delta

func _on_impatience_resolved(success: bool) -> void:
	impatience.visible = false
	if not success:
		current_temp += 100.0
		heat_slider.value = 3
		temp_bar.value = current_temp
		temp_label.text = "%d°C" % roundi(current_temp)
		_apply_pan_animation()
	impatience_meter.value = 0.0
	impatience_timer.start()


func _on_impatience_timer_timeout() -> void:
	impatience_meter.value = 100.0
	impatience.visible = true
	impatience_delay.start()

func _on_timer_timeout() -> void:
	timer_label.text = "0"
	finish_minigame()
