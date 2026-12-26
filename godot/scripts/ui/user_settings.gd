extends RefCounted
## 기기별 화면·소리 설정. 세이브와 분리해 user://settings.cfg에 둔다.

const PATH: String = "user://settings.cfg"
const SECTION: String = "options"
const DEFAULTS: Dictionary = {"reduce_motion": false, "bgm_volume": 0.7, "sfx_volume": 0.8, "muted": false, "ui_scale": 200, "dev_mode": false, "first_guide": true, "balance": {}}


static func load_all(path: String = PATH) -> Dictionary:
	var values: Dictionary = DEFAULTS.duplicate(true)
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return values
	for key: String in DEFAULTS:
		var saved: Variant = config.get_value(SECTION, key, DEFAULTS[key])
		if typeof(saved) == typeof(DEFAULTS[key]):
			values[key] = saved.duplicate() if saved is Dictionary else saved
	return values


static func save_all(values: Dictionary, path: String = PATH) -> void:
	var config: ConfigFile = ConfigFile.new()
	for key: String in DEFAULTS:
		config.set_value(SECTION, key, values.get(key, DEFAULTS[key]))
	config.save(path)
