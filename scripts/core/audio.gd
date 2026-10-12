extends Node
## Sound effects, voice announcements, music and ambience.
## Missing files are silently ignored so the game runs without assets.

const SFX_DIR := "res://assets/audio/sfx/"
const VOICE_DIR := "res://assets/audio/voice/"
const MUSIC_DIR := "res://assets/audio/music/"
const POOL := 24

var _cache := {}
var _pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _music_name := ""
var _ambience: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _loops := {}  # key -> AudioStreamPlayer
var _cooldown := {}

var sfx_volume := 1.0
var music_volume := 0.6
## MusicDirector (scripts/audio/music_director.gd): adaptive flight score and stings.
var director: Node


const BUSES := ["Music", "SFX", "Voice", "Ambience"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# one mixer channel per settings slider
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = "Ambience"
	add_child(_ambience)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice"
	add_child(_voice)
	# adaptive score (calm/intense layers, danger, stings, voice ducking) + captain chatter
	director = load("res://scripts/audio/music_director.gd").new()
	add_child(director)


## Mixer volumes (linear 0..1) from the settings.
func set_volumes(master: float, music_v: float, sfx: float, voice_v: float, amb: float) -> void:
	var vals := {"Master": master, "Music": music_v, "SFX": sfx, "Voice": voice_v, "Ambience": amb}
	for b in vals:
		var i := AudioServer.get_bus_index(b)
		if i < 0:
			continue
		var v: float = vals[b]
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


## Mute everything while the game window is in the background (setting).
func set_focus_muted(muted: bool) -> void:
	AudioServer.set_bus_mute(0, muted)


func _load(path: String, loop := false) -> AudioStream:
	var key := path + ("#loop" if loop else "")
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path)
		if loop and stream is AudioStreamMP3:
			stream = stream.duplicate()
	elif FileAccess.file_exists(path):
		var s := AudioStreamMP3.new()
		s.data = FileAccess.get_file_as_bytes(path)
		stream = s
	if stream is AudioStreamMP3:
		stream.loop = loop
	_cache[key] = stream
	return stream


## Plays a one-shot sfx. If `name_2`, `name_3`... exist they are rotated through
## (never the same take twice in a row) so repeated sounds don't fatigue.
## `pitch` is a base pitch (e.g. rising with a combo), jitter is added on top.
func play(name: String, volume_db := 0.0, pitch_jitter := 0.08, min_gap := 0.04, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _cooldown.get(name, -10.0) < min_gap:
		return
	_cooldown[name] = now
	var s := _pick_variant(name)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = volume_db + linear_to_db(sfx_volume)
			p.pitch_scale = maxf(0.2, pitch + randf_range(-pitch_jitter, pitch_jitter))
			p.play()
			return


var _variants := {}   # name -> Array[AudioStream]
var _last_variant := {}


func _pick_variant(name: String) -> AudioStream:
	if not _variants.has(name):
		var list: Array = []
		var base := _load(SFX_DIR + name + ".mp3")
		if base:
			list.append(base)
			for i in range(2, 6):
				var v := _load(SFX_DIR + "%s_%d.mp3" % [name, i])
				if v == null:
					break
				list.append(v)
		_variants[name] = list
	var vs: Array = _variants[name]
	if vs.is_empty():
		return null
	if vs.size() == 1:
		return vs[0]
	var i := randi() % vs.size()
	if i == _last_variant.get(name, -1):
		i = (i + 1) % vs.size()
	_last_variant[name] = i
	return vs[i]


## True if an sfx file exists (lets callers fall back to an older sound).
func has(name: String) -> bool:
	return _load(SFX_DIR + name + ".mp3") != null


## Plays a voice line. If `name_2`, `name_3`... exist one is picked at random (never the
## same take twice in a row). interrupt=false: skip it if another line is still playing.
## Returns true if the line started.
func voice(name: String, interrupt := true) -> bool:
	if not interrupt and _voice.playing:
		return false
	var s := _pick_voice(name)
	if s == null:
		return false
	_voice.stream = s
	_voice.volume_db = linear_to_db(sfx_volume) + 2.0
	_voice.play()
	voice_started.emit(name)
	return true


signal voice_started(name: String)
var _voice_variants := {}


func _pick_voice(name: String) -> AudioStream:
	if not _voice_variants.has(name):
		var list: Array = []
		var base := _load(VOICE_DIR + name + ".mp3")
		if base:
			list.append(base)
		for i in range(2, 7):
			var v := _load(VOICE_DIR + "%s_%d.mp3" % [name, i])
			if v == null:
				break
			list.append(v)
		_voice_variants[name] = list
	var vs: Array = _voice_variants[name]
	if vs.is_empty():
		return null
	var i := randi() % vs.size()
	if vs.size() > 1 and i == _last_variant.get("voice:" + name, -1):
		i = (i + 1) % vs.size()
	_last_variant["voice:" + name] = i
	return vs[i]


## True while a captain / announcer line is playing (the score ducks under it).
func voice_busy() -> bool:
	return _voice.playing


## True if a voice line (or a variant set) with this name exists.
func has_voice(name: String) -> bool:
	return _load(VOICE_DIR + name + ".mp3") != null


## The main music player and its track name (the adaptive score syncs its layers to it).
func music_player() -> AudioStreamPlayer:
	return _music


func music_name() -> String:
	return _music_name


func music(name: String, fade := 1.0) -> void:
	if name == _music_name:
		return
	_music_name = name
	var s := _load(MUSIC_DIR + name + ".mp3", true) if name != "" else null
	var tw := create_tween()
	if _music.playing:
		tw.tween_property(_music, "volume_db", -40.0, fade * 0.5)
	tw.tween_callback(func():
		_music.stop()
		if s:
			_music.stream = s
			_music.volume_db = -40.0
			_music.play())
	tw.tween_property(_music, "volume_db", linear_to_db(music_volume) - 6.0, fade * 0.5)


func ambience(on: bool) -> void:
	if on:
		if _ambience.playing:
			return
		var s := _load(SFX_DIR + "ambience_loop.mp3", true)
		if s:
			_ambience.stream = s
			_ambience.volume_db = -14.0
			_ambience.play()
	else:
		_ambience.stop()


## Start/stop a named looping sfx (e.g. trolley wheels).
func loop(key: String, name: String, on: bool, volume_db := -6.0) -> void:
	var p: AudioStreamPlayer = _loops.get(key)
	if on:
		if p == null:
			p = AudioStreamPlayer.new()
			p.bus = "SFX"
			add_child(p)
			_loops[key] = p
		if not p.playing:
			var s := _load(SFX_DIR + name + ".mp3", true)
			if s:
				p.stream = s
				p.volume_db = volume_db
				p.play()
	elif p and p.playing:
		p.stop()


func stop_loops() -> void:
	for k in _loops:
		_loops[k].stop()
