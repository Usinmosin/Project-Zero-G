extends Node

# ==================== BGM 管理器（Autoload）====================
# 扫描 res://data/music/*.tres，按 id 播放，带淡入淡出/交叉淡化。
# 音量走 Music 音频总线，由设置菜单的“音乐音量”直接控制。
# 暂停游戏时音乐继续播放（process_mode = ALWAYS）。
#
# 战斗音乐：同一首曲目用两个音源（默认层 + 战斗层）同时播放；
# 战斗层默认静音，进入战斗时交叉淡化，脱战时淡回默认层。
# 只有 MusicTrackData.combat_stream 存在时才启用战斗层。

const MUSIC_DIR := "res://data/music/"
const SILENT_DB := -60.0

var _tracks: Dictionary = {}          # id -> MusicTrackData
var _players: Array[AudioStreamPlayer] = []
var _combat_player: AudioStreamPlayer
var _tweens: Dictionary = {}          # AudioStreamPlayer -> Tween
var _active_index: int = -1

var current_track_id: String = ""
var _combat_active: bool = false
var _current_has_combat: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for i in range(2):
		var player := AudioStreamPlayer.new()
		player.name = "MusicPlayer%d" % i
		player.bus = &"Music"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_players.append(player)

	_combat_player = AudioStreamPlayer.new()
	_combat_player.name = "MusicCombatPlayer"
	_combat_player.bus = &"Music"
	_combat_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_combat_player.volume_db = SILENT_DB
	add_child(_combat_player)

	if not EventBus.combat_state_changed.is_connected(_on_combat_state_changed):
		EventBus.combat_state_changed.connect(_on_combat_state_changed)

	_scan_tracks()


func _scan_tracks() -> void:
	_tracks.clear()
	var dir := DirAccess.open(MUSIC_DIR)
	if dir == null:
		push_warning("MusicManager: 音乐目录不存在 " + MUSIC_DIR)
		return

	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var logical := fname.trim_suffix(".remap")
		if not dir.current_is_dir() and (logical.ends_with(".tres") or logical.ends_with(".res")):
			var res := load(MUSIC_DIR + logical)
			var track := res as MusicTrackData
			if track != null:
				if track.id == "" or track.stream == null:
					push_warning("MusicManager: %s 缺少 id 或 stream" % logical)
				elif _tracks.has(track.id):
					push_warning("MusicManager: 音乐 id 重复 " + track.id)
				else:
					_tracks[track.id] = track
		fname = dir.get_next()
	dir.list_dir_end()
	print("[MusicManager] 已加载 %d 首 BGM" % _tracks.size())


func has_track(id: String) -> bool:
	return _tracks.has(id)


func get_track_ids() -> Array:
	return _tracks.keys()


func get_track(id: String) -> MusicTrackData:
	return _tracks.get(id) as MusicTrackData


func get_tracks() -> Array[MusicTrackData]:
	var out: Array[MusicTrackData] = []
	for track in _tracks.values():
		if track is MusicTrackData:
			out.append(track)
	out.sort_custom(func(a: MusicTrackData, b: MusicTrackData) -> bool:
		return track_label(a).naturalnocasecmp_to(track_label(b)) < 0
	)
	return out


func get_tracks_in_group(group: MusicTrackData.SceneGroup) -> Array[MusicTrackData]:
	var out: Array[MusicTrackData] = []
	for track in get_tracks():
		if track.scene_group == group:
			out.append(track)
	return out


# 进入关卡时播放关卡组里 priority 最高的曲目；没有则返回 false
func play_level_music(fade: float = -1.0) -> bool:
	var best: MusicTrackData = null
	for track in get_tracks_in_group(MusicTrackData.SceneGroup.LEVEL):
		if best == null or track.priority > best.priority:
			best = track
	if best == null:
		return false
	play(best.id, fade)
	return true


# 显示音乐文件本身的文件名（“名字显示文件夹中该音乐名字”）
func track_label(track: MusicTrackData) -> String:
	if track == null:
		return ""
	if track.stream != null and track.stream.resource_path != "":
		return track.stream.resource_path.get_file().get_basename()
	return track.display_name if track.display_name != "" else track.id


func is_playing(id: String = "") -> bool:
	if id == "":
		return current_track_id != "" and _active_index >= 0 and _players[_active_index].playing
	return id == current_track_id and _active_index >= 0 and _players[_active_index].playing


# fade < 0 表示使用 MusicTrackData 里的 fade_in
func play(id: String, fade: float = -1.0) -> void:
	if not _tracks.has(id):
		push_warning("MusicManager: 没有找到 BGM " + id)
		return

	if id == current_track_id and _active_index >= 0 and _players[_active_index].playing:
		return

	var track: MusicTrackData = _tracks[id]
	if track.stream == null:
		return

	var next_index := 0 if _active_index != 0 else 1
	var next := _players[next_index]
	var prev_index := _active_index

	_prepare_loop(track)

	# 旧曲目的战斗层先停掉（新曲目重新起）
	if _combat_player.playing:
		_combat_player.stop()

	next.stream = track.stream
	next.bus = track.bus
	next.volume_db = SILENT_DB
	next.play()

	_current_has_combat = track.has_combat_variant()
	var fade_in := fade if fade >= 0.0 else track.fade_in
	var default_target := SILENT_DB if (_current_has_combat and _combat_active) else track.volume_db
	_fade_to(next, default_target, fade_in)

	if _current_has_combat:
		_combat_player.stream = track.combat_stream
		_combat_player.bus = track.bus
		_combat_player.volume_db = track.combat_volume_db if _combat_active else SILENT_DB
		_combat_player.play()
	else:
		_combat_player.stop()

	if prev_index >= 0 and prev_index != next_index:
		var prev := _players[prev_index]
		var fade_out := fade if fade >= 0.0 else track.fade_out
		_fade_out_and_stop(prev, fade_out)

	_active_index = next_index
	current_track_id = id
	print("[MusicManager] 播放 BGM：%s（%s）" % [track_label(track), id])


func stop(fade: float = 1.0) -> void:
	if _active_index < 0:
		return
	_fade_out_and_stop(_players[_active_index], fade)
	if _combat_player.playing:
		_fade_out_and_stop(_combat_player, fade)
	_active_index = -1
	current_track_id = ""
	_current_has_combat = false


func _on_combat_state_changed(active: bool) -> void:
	_combat_active = active
	if not _current_has_combat or current_track_id == "" or _active_index < 0:
		return
	var track := get_track(current_track_id)
	if track == null:
		return
	if not _combat_player.playing:
		return

	if active:
		_fade_to(_combat_player, track.combat_volume_db, track.combat_fade_in)
		_fade_to(_players[_active_index], SILENT_DB, track.combat_fade_in)
	else:
		_fade_to(_combat_player, SILENT_DB, track.combat_fade_out)
		_fade_to(_players[_active_index], track.volume_db, track.combat_fade_out)


# 给 AudioStreamWAV 设置无缝循环；OGG/MP3 需在导入设置里开启 Loop
func _prepare_loop(track: MusicTrackData) -> void:
	if not track.loop:
		return
	_prepare_loop_stream(track.stream)
	_prepare_loop_stream(track.combat_stream)


func _prepare_loop_stream(stream: AudioStream) -> void:
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		var ogg := stream as AudioStreamOggVorbis
		ogg.loop = true
		ogg.loop_offset = 0.0
		return
	if stream is AudioStreamMP3:
		var mp3 := stream as AudioStreamMP3
		mp3.loop = true
		mp3.loop_offset = 0.0
		return
	if not (stream is AudioStreamWAV):
		return

	var wav := stream as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0

	# 注意：导入的 WAV 可能被压缩（QOA/ADPCM），此时 data.size() 不是 PCM 帧数。
	# 必须用 get_length() * mix_rate 计算真实播放帧，否则 loop_end 会偏小，
	# 音乐播到中途就被重置。
	var frames := int(round(wav.get_length() * float(wav.mix_rate)))
	if frames <= 1:
		# 极短/未加载的流，退回按字节估算（仅 PCM 有效）
		var bytes_per_frame := 1
		if wav.format == AudioStreamWAV.FORMAT_16_BITS:
			bytes_per_frame = 2
		if wav.stereo:
			bytes_per_frame *= 2
		frames = wav.data.size() / maxi(bytes_per_frame, 1)
	if frames > 1:
		wav.loop_end = frames


func _fade_to(player: AudioStreamPlayer, target_db: float, duration: float) -> void:
	_kill_tween_for(player)
	if duration <= 0.01:
		player.volume_db = target_db
		return
	var tween := create_tween()
	_tweens[player] = tween
	tween.tween_property(player, "volume_db", target_db, duration)


func _fade_out_and_stop(player: AudioStreamPlayer, duration: float) -> void:
	_kill_tween_for(player)
	if duration <= 0.01:
		player.stop()
		return
	var tween := create_tween()
	_tweens[player] = tween
	tween.tween_property(player, "volume_db", SILENT_DB, duration)
	tween.tween_callback(player.stop)


func _kill_tween_for(player: AudioStreamPlayer) -> void:
	if _tweens.has(player):
		var old_tween = _tweens[player]
		if old_tween != null and old_tween.is_valid():
			old_tween.kill()
		_tweens.erase(player)
