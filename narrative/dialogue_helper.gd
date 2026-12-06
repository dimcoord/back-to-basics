class_name DialogueHelper
extends RefCounted

## Helper tipis di atas DialogueManager agar pemanggilan dialog konsisten.
##
## Contoh pakai dari mana saja (autoload, scene, minigame):
##
##   # Tampilkan dialog dan tunggu sampai selesai:
##   await DialogueHelper.play("res://narrative/generic_retries/levels/level_01.dialogue", "feedback_wasteful")
##
##   # Tampilkan tanpa menunggu (fire and forget):
##   DialogueHelper.play_async("res://.../opening.dialogue", "start")

## Tampilkan dialog lalu tunggu sampai balloon tertutup (dialog selesai).
## Mengembalikan true bila dialog sempat tampil.
static func play(path: String, cue: String = "start", extra_game_states: Array = []) -> bool:
	var resource := load(path) as DialogueResource
	if resource == null:
		push_error("DialogueHelper: gagal memuat dialogue '%s'." % path)
		return false

	var balloon: Node = DialogueManager.show_dialogue_balloon(resource, cue, extra_game_states)
	if balloon == null:
		push_warning("DialogueHelper: balloon tidak tersedia untuk '%s'." % path)
		return false

	await balloon.tree_exited
	return true

## Tampilkan dialog tanpa menunggu selesai.
static func play_async(path: String, cue: String = "start", extra_game_states: Array = []) -> Node:
	var resource := load(path) as DialogueResource
	if resource == null:
		push_error("DialogueHelper: gagal memuat dialogue '%s'." % path)
		return null
	return DialogueManager.show_dialogue_balloon(resource, cue, extra_game_states)
