extends RefCounted
## 기기별 화면·소리 설정. 세이브와 분리해 user://settings.cfg에 둔다.

const PATH: String = "user://settings.cfg"
const SECTION: String = "options"
const DEFAULTS: Dictionary = {"reduce_motion": false, "bgm_volume": 0.1, "sfx_volume": 0.5, "muted": false, "ui_scale": 200, "dev_mode": false, "first_guide": true, "balance": {}}
const PC_UI_SCALE: int = 150 # PC는 화면이 크고 가까우니 UI를 줄여 지도를 넓게 보인다. 휴대폰은 DEFAULTS의 값을 쓴다
const UI_SCALE_VERSION: int = 1 # 이 표시가 없는 PC 설정에서 예전 기본값 그대로인 UI 크기만 한 번 새 기본값으로 바꾼다
const VOLUME_VERSION: int = 3 # v3: 배경음(BGM) 기본값을 10%로 변경 (효과음 SFX는 50% 유지)


## 이 기기의 처음 값
static func get_defaults() -> Dictionary:
	var values: Dictionary = DEFAULTS.duplicate(true)
	if DeviceKind.is_pc():
		values["ui_scale"] = PC_UI_SCALE
	return values


static func load_all(path: String = PATH) -> Dictionary:
	var values: Dictionary = get_defaults()
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return values
	for key: String in DEFAULTS:
		var saved: Variant = config.get_value(SECTION, key, values[key])
		if typeof(saved) == typeof(DEFAULTS[key]):
			values[key] = saved.duplicate() if saved is Dictionary else saved
	var saved_vol_ver: int = int(config.get_value(SECTION, "volume_version", 0))
	if saved_vol_ver < 2:
		for key: String in ["bgm_volume", "sfx_volume"]:
			values[key] = DEFAULTS[key]
	elif saved_vol_ver < VOLUME_VERSION:
		values["bgm_volume"] = DEFAULTS["bgm_volume"]
	if DeviceKind.is_pc() and int(config.get_value(SECTION, "ui_scale_version", 0)) < UI_SCALE_VERSION and int(values["ui_scale"]) == int(DEFAULTS["ui_scale"]):
		values["ui_scale"] = PC_UI_SCALE # 다른 설정을 저장할 때 예전 기본값이 함께 적힌 것이다
	values["balance"] = TuningCode.upgrade(values["balance"], int(config.get_value(SECTION, "balance_version", 1)))
	return values


static func save_all(values: Dictionary, path: String = PATH) -> void:
	var config: ConfigFile = ConfigFile.new()
	var defaults: Dictionary = get_defaults()
	for key: String in DEFAULTS:
		config.set_value(SECTION, key, values.get(key, defaults[key]))
	config.set_value(SECTION, "volume_version", VOLUME_VERSION)
	config.set_value(SECTION, "ui_scale_version", UI_SCALE_VERSION)
	config.set_value(SECTION, "balance_version", TuningCode.VERSION) # 관리자 화면에서 바꾼 값의 뜻이 달라지면 읽을 때 고친다
	config.save(path)
