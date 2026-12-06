extends SceneTree

func _initialize() -> void:
	# 1. Cek apakah path UID bisa diload
	var scene: PackedScene = load("res://main_menu/main_menu.tscn")
	var inst := scene.instantiate()
	root.add_child(inst)
	print("[T] main_menu instantiated")

	var target_path: String = inst.start_scene_path
	print("[T] start_scene_path = '", target_path, "'")

	# 2. Test load target lewat path (uid://)
	var ok_uid := ResourceLoader.exists(target_path)
	print("[T] ResourceLoader.exists(uid) = ", ok_uid)
	var loaded := load(target_path)
	print("[T] load(uid) = ", loaded)

	# 3. Test apakah change_scene_to_file mau menerima uid://
	print("[T] current_scene before = ", current_scene)
	var err := change_scene_to_file("uid://dey15mi0u12fo")
	print("[T] change_scene_to_file(uid) err = ", err)
	quit()
