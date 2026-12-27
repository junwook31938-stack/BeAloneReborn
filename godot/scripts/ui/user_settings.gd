extends RefCounted
## 기기별 화면·소리 설정. 세이브와 분리해 user://settings.cfg에 둔다.

const PATH: String = "user://settings.cfg"
const SECTION: String = "options"
const DEFAULTS: Dictionary = {"reduce_motion": false, "bgm_volume": 0.5, "sfx_volume": 0.5, "muted": false, "ui_scale": 200, "dev_mode": false, "first_guide": true, "balance": {}}
const VOLUME_VERSION: int = 2 # 음량의 크기 기준이 바뀌면 올린다. 그 전에 저장한 두 음량은 기본값으로 돌아간다


static func load_all(path: String = PATH) -> Dictionary:
	var values: Dictionary = DEFAULTS.duplicate(true)
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return values
	for key: String in DEFAULTS:
		var saved: Variant = config.get_value(SECTION, key, DEFAULTS[key])
		if typeof(saved) == typeof(DEFAULTS[key]):
			values[key] = saved.duplicate() if saved is Dictionary else saved
	if int(config.get_value(SECTION, "volume_version", 0)) < VOLUME_VERSION:
		for key: String in ["bgm_volume", "sfx_volume"]:
			values[key] = DEFAULTS[key]
	values["balance"] = TuningCode.upgrade(values["balance"], int(config.get_value(SECTION, "balance_version", 1)))
	return values


static func save_all(values: Dictionary, path: String = PATH) -> void:
	var config: ConfigFile = ConfigFile.new()
	for key: String in DEFAULTS:
		config.set_value(SECTION, key, values.get(key, DEFAULTS[key]))
	config.set_value(SECTION, "volume_version", VOLUME_VERSION)
	config.set_value(SECTION, "balance_version", TuningCode.VERSION) # 관리자 화면에서 바꾼 값의 뜻이 달라지면 읽을 때 고친다
	config.save(path)
