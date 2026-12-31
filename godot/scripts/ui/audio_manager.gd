extends Node
## 배경음과 효과음 재생. 음원이 없으면 조용히 넘어가므로 파일을 넣기 전에도 게임이 그대로 돈다.
## 음원 위치: res://assets/audio/bgm/<이름>.ogg, res://assets/audio/sfx/<이름>.ogg

const AUDIO_DIR: String = "res://assets/audio/"
const BGM_KEYS: Array[StringName] = [&"bgm_day_explore", &"bgm_combat_tension"]
const SFX_KEYS: Array[StringName] = [
	&"sfx_ui_click", &"sfx_ui_popup_open", &"sfx_ui_popup_close", &"sfx_move_grass", &"sfx_move_road",
	&"sfx_card_draw", &"sfx_card_use", &"sfx_dice_roll", &"sfx_forage", &"sfx_craft_ok",
	&"sfx_campfire_ignite", &"sfx_noise_alert", &"sfx_hit_light", &"sfx_ending_safe",
]
const SFX_VARIANTS: Dictionary = {&"sfx_dice_roll": 29} # 이름 -> 녹음 수. <이름>_01.wav부터 있고, 낼 때마다 그중 하나를 고른다
const BGM_BUS: StringName = &"BGM"
const SFX_BUS: StringName = &"SFX"
const VOLUME_SCALE: float = 0.2 # 음원이 커서 전체를 줄인다. 설정 100%가 원본 진폭의 20% (BGM 기본 10%, SFX 기본 50%)
const BGM_FADE_SEC: float = 0.8
const SFX_MAX_VOICES: int = 8
const SFX_MIN_INTERVAL_MSEC: int = 70 # 같은 소리가 이보다 빨리 다시 나면 무시한다

static var _missing_logged: bool = false

var _streams: Dictionary = {} # 이름 -> AudioStream. 없는 음원은 null로 기억해 다시 찾지 않는다
var _bgm_key: StringName = &""
var _bgm_positions: Dictionary = {} # 이름 -> 멈춘 자리(초). 전투가 끝나면 앞 곡을 처음부터가 아니라 이어서 튼다
var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_active: int = 0
var _bgm_fade: Tween = null
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_last_msec: Dictionary = {}
var _last_variant: Dictionary = {} # 이름 -> 방금 낸 녹음 번호
var _variant_rng: RandomNumberGenerator = RandomNumberGenerator.new() # 게임 판정의 난수를 건드리지 않는다
var _delayed: Array[Tween] = []


func _init() -> void:
	name = "AudioManager"
	_variant_rng.randomize()
	for bus: StringName in [BGM_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	for i: int in range(2):
		_bgm_players.append(_create_player(BGM_BUS))
	for i: int in range(SFX_MAX_VOICES):
		_sfx_players.append(_create_player(SFX_BUS))


func _ready() -> void:
	if _missing_logged:
		return
	_missing_logged = true
	var missing: Array[StringName] = get_missing_keys()
	if not missing.is_empty():
		print("[Audio] 음원 %d개 없음(무음으로 진행): %s" % [missing.size(), ", ".join(PackedStringArray(missing))])


static func get_stream_path(key: StringName) -> String:
	return "%s%s/%s.ogg" % [AUDIO_DIR, String(key).get_slice("_", 0), key]


static func get_variant_path(key: StringName, index: int) -> String:
	return "%s_%02d.wav" % [get_stream_path(key).get_basename(), index]


static func get_missing_keys() -> Array[StringName]:
	return (BGM_KEYS + SFX_KEYS).filter(func(key: StringName) -> bool: return not ResourceLoader.exists(get_stream_path(key)))


func apply_settings(settings: Dictionary) -> void:
	for spec: Array in [[BGM_BUS, "bgm_volume"], [SFX_BUS, "sfx_volume"]]:
		var bus_index: int = AudioServer.get_bus_index(spec[0])
		var volume: float = clampf(float(settings[spec[1]]), 0.0, 1.0)
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(volume * VOLUME_SCALE, 0.0001)))
		AudioServer.set_bus_mute(bus_index, bool(settings["muted"]) or volume <= 0.0)


## 같은 곡이면 그대로 두고, 다른 곡이면 겹쳐 바꾼다. 전에 틀던 곡은 멈춘 자리에서 이어진다. 음원이 없는 곡으로 바뀌면 앞 곡만 서서히 끈다.
func play_bgm(key: StringName) -> void:
	if key == _bgm_key:
		return
	var old_player: AudioStreamPlayer = _bgm_players[_bgm_active]
	if old_player.playing:
		_bgm_positions[_bgm_key] = old_player.get_playback_position()
	_bgm_key = key
	_bgm_active = 1 - _bgm_active
	var new_player: AudioStreamPlayer = _bgm_players[_bgm_active]
	if _bgm_fade != null:
		_bgm_fade.kill()
	new_player.stop()
	new_player.stream = _get_stream(key)
	new_player.volume_linear = 0.0
	if new_player.stream != null:
		new_player.play(float(_bgm_positions.get(key, 0.0)))
	_bgm_fade = create_tween().set_parallel()
	_bgm_fade.tween_property(new_player, "volume_linear", 1.0, BGM_FADE_SEC)
	_bgm_fade.tween_property(old_player, "volume_linear", 0.0, BGM_FADE_SEC)
	_bgm_fade.chain().tween_callback(old_player.stop)


func get_bgm_key() -> StringName:
	return _bgm_key


## 재생했으면 true. 너무 빨리 반복되거나 동시 재생 수가 찼으면 새 소리를 버린다.
func play_sfx(key: StringName) -> bool:
	var stream: AudioStream = _pick_variant(key) if SFX_VARIANTS.has(key) else _get_stream(key)
	var now: int = Time.get_ticks_msec()
	if stream == null or now - int(_sfx_last_msec.get(key, -SFX_MIN_INTERVAL_MSEC)) < SFX_MIN_INTERVAL_MSEC:
		return false
	for player: AudioStreamPlayer in _sfx_players:
		if not player.playing:
			_sfx_last_msec[key] = now
			player.stream = stream
			player.play()
			return true
	return false


func play_sfx_after(key: StringName, delay_sec: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(delay_sec)
	tween.tween_callback(play_sfx.bind(key))
	_delayed.append(tween)


## 연출을 건너뛰면 아직 나지 않은 타격음도 버린다.
func cancel_delayed() -> void:
	for tween: Tween in _delayed:
		tween.kill()
	_delayed.clear()


## 앱이 뒤로 가면 멈추고, 돌아오면 멈춘 자리에서 이어진다.
func set_paused(is_paused: bool) -> void:
	for player: AudioStreamPlayer in _bgm_players + _sfx_players:
		player.stream_paused = is_paused


## 여러 녹음 가운데 하나를 무작위로 고른다. 방금 낸 것은 바로 되풀이하지 않는다.
func _pick_variant(key: StringName) -> AudioStream:
	var count: int = int(SFX_VARIANTS[key])
	var last: int = int(_last_variant.get(key, 0))
	var index: int = _variant_rng.randi_range(1, count if last == 0 else count - 1)
	if last > 0 and index >= last:
		index += 1
	_last_variant[key] = index
	var path: String = get_variant_path(key, index)
	return load(path) as AudioStream if ResourceLoader.exists(path) else _get_stream(key)


func _get_stream(key: StringName) -> AudioStream:
	if not _streams.has(key):
		var path: String = get_stream_path(key)
		var stream: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
		if stream is AudioStreamOggVorbis:
			stream = stream.duplicate()
			(stream as AudioStreamOggVorbis).loop = BGM_KEYS.has(key) # 가져오기 설정과 관계없이 배경음만 반복한다
		_streams[key] = stream
	return _streams[key] as AudioStream


func _create_player(bus: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player
