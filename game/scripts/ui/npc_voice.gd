class_name NpcVoice
extends RefCounted
## Fixed character voice lines (not AI-generated): greeting "<npc>_g1", threatened reaction "<npc>_t",
## farewell "<npc>_f". Files live in res://assets/audio/voice/npc/. Silent when a file does not exist.
## Dynamic (AI) replies are text only.

const DIR := "res://assets/audio/voice/npc/"
static var _player: AudioStreamPlayer


static func play(host: Node, npc_id: String, kind: String) -> void:
	var path := "%s%s_%s.ogg" % [DIR, npc_id, kind]
	if not ResourceLoader.exists(path):
		return
	if _player == null or not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		host.get_tree().root.add_child(_player)
	_player.stream = load(path)
	_player.volume_db = Sound.effective_db(Sound.voice_volume)
	VoiceGate.claim(_player)
	_player.play()
	VoiceGate.shape(_player)
