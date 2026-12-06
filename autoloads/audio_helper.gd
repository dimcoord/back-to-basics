class_name AudioHelper
extends RefCounted

## Aktifkan looping untuk BGM pada [AudioStreamPlayer] apa pun formatnya.
## Mendukung AudioStreamWAV, Ogg Vorbis, dan MP3.
static func enable_loop(player: AudioStreamPlayer) -> void:
	if player == null or player.stream == null:
		return

	# BGM harus tetap berbunyi walau game di-pause (mis. saat dialog).
	player.process_mode = Node.PROCESS_MODE_ALWAYS

	var stream := player.stream

	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		# Selalu set loop_end ke jumlah frame sebenarnya. Menghitung dari
		# data mentah tidak akurat untuk format terkompresi (QOA/ADPCM), jadi
		# pakai durasi * sample rate yang berlaku untuk semua format.
		var frames := _wav_frame_count(wav)
		if frames > 0:
			wav.loop_end = frames

	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true

	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true

	else:
		if not player.finished.is_connected(_replay.bind(player)):
			player.finished.connect(_replay.bind(player))

static func _replay(player: AudioStreamPlayer) -> void:
	if player and is_instance_valid(player):
		player.play()

## Jumlah frame (sample per kanal) dari durasi stream.
static func _wav_frame_count(wav: AudioStreamWAV) -> int:
	var length := wav.get_length()
	if length <= 0.0:
		return 0
	return int(round(length * float(wav.mix_rate)))
