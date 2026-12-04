# minigames/chop_it/chop_it.gd
extends BaseMinigame

@export var target_cuts: int = 6
var current_cuts: int = 0
var perfectionist_gauge: float = 0.0 # Jika mencapai 100, MC membuang bahan karena "tidak simetris"

@onready var knife_guide: Line2D = $KnifeGuide
@onready var perfectionist_overlay: Control = $PerfectionistOverlay

func _ready() -> void:
	super._ready()
	minigame_id = "chop_it"
	fundamental_name = "Cutting"
	habit_name = "Perfectionist"
	perfectionist_overlay.visible = false

func _process(delta: float) -> void:
	if not is_running:
		return
		
	if is_habit_active:
		# Distraksi: Kursor pisau melambat & gauge obsesi simetri naik
		perfectionist_gauge += 25.0 * delta
		knife_guide.position.x += sin(Time.get_ticks_msec() * 0.02) * 2.0 # Tangan ragu-ragu
		
		if perfectionist_gauge >= 100.0:
			# Penalti: MC membuang potongan bawang yang sebenarnya sudah cukup bagus
			fundamental_score -= 15.0
			perfectionist_gauge = 0.0
			resolve_old_habit()

func _input(event: InputEvent) -> void:
	if not is_running:
		return
		
	# Mekanik melawan Perfectionist: Tekan Spasi untuk menarik napas / abaikan estetika
	if is_habit_active and event.is_action_pressed("resist_habit"):
		perfectionist_gauge -= 35.0
		if perfectionist_gauge <= 0.0:
			perfectionist_gauge = 0.0
			perfectionist_overlay.visible = false
			resolve_old_habit()
		return

	# Mekanik Memotong
	if event.is_action_pressed("chop"):
		_perform_cut()

func trigger_old_habit() -> void:
	super.trigger_old_habit()
	perfectionist_overlay.visible = true

func _perform_cut() -> void:
	var accuracy = _calculate_cut_accuracy() # 0.0 - 1.0 berdasarkan jarak ke garis target
	if accuracy < 0.7:
		fundamental_score -= (1.0 - accuracy) * 10.0
	
	current_cuts += 1
	if current_cuts >= target_cuts:
		finish_minigame()

func _calculate_cut_accuracy() -> float:
	# Logika cek posisi knife_guide terhadap target_line terdekat
	return 0.9
