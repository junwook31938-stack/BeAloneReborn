class_name TuningCode
extends RefCounted
## 관리자 화면에서 바꾼 값을 글자 코드 하나로 주고받는다. 코드 = "WC2-" + 검사값 4바이트와 압축한 JSON을 글자로 바꾼 것.
## 받은 코드는 믿지 않는다. 글자가 빠졌거나 버전이 다르면 통째로 거절하고, 이 버전에 없는 항목과 형식이 틀린 값은 건너뛰고, 범위를 벗어난 값은 범위 안으로 옮긴다.

const PREFIX: String = "WC"
const VERSION: int = 3 # 코드의 형식이나 값의 뜻이 바뀌면 올린다. 표에 항목이 늘거나 줄 때는 올리지 않는다. 예전 버전의 코드도 upgrade()로 읽는다
const NOISE_LEVEL_VERSION: int = 2 # 여기서부터 이벤트의 소음이 1~3단계다. 그 전에는 1~10쯤의 크기였다
const KIND_VERSION: int = 3 # 여기서부터 아래 선택지의 물건을 종류나 "하나만 있으면 됨"으로 적는다. 그 전의 물건 값을 그대로 더하면 물건이 두 번 필요해진다
const KIND_CHOICES: Array[String] = [
	"checkpoint/choices/trade/items", "shrine_camp/choices/fire/items", "wounded_stranger/choices/bandage/items", "stray_dog/choices/feed/items",
	"stranger_return/choices/join/items", "stranger_hideout/choices/travel/items", "stranger_revenge/choices/return/items", "dog_friend/choices/feed/items", "dog_friend/choices/adopt/items",
	"pilot_signal/choices/treat/needs", "pilot_signal/choices/travel/items", "silent_voice/choices/mourn/items", "stranger_trace/choices/leave/items", "dog_gift/choices/feed/items",
]
const CHECK_BYTES: int = 4
const MAX_CODE_LENGTH: int = 100000
const MAX_JSON_BYTES: int = 1000000
const ERROR_NONE: StringName = &""
const ERROR_NOT_FOUND: StringName = &"not_found"
const ERROR_VERSION: StringName = &"version"
const ERROR_BROKEN: StringName = &"broken"


static func encode(values: Dictionary) -> String:
	var packed: PackedByteArray = JSON.stringify(values).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	return "%s%d-%s" % [PREFIX, VERSION, Marshalls.raw_to_base64(_get_check(packed) + packed).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")]


## 앞뒤에 다른 글이 섞여 있어도 코드를 찾는다. {"error", "values": 쓸 수 있는 값, "skipped": 건너뛴 수}
static func decode(text: String) -> Dictionary:
	if text.length() > MAX_CODE_LENGTH:
		return _fail(ERROR_BROKEN)
	var found: RegExMatch = RegEx.create_from_string("\\b%s(\\d{1,4})-([A-Za-z0-9_-]*)" % PREFIX).search(text)
	if found == null:
		return _fail(ERROR_NOT_FOUND)
	var version: int = int(found.get_string(1))
	if version < 1 or version > VERSION:
		return _fail(ERROR_VERSION)
	var body: String = found.get_string(2).replace("-", "+").replace("_", "/")
	if body.length() % 4 == 1:
		return _fail(ERROR_BROKEN)
	var bytes: PackedByteArray = Marshalls.base64_to_raw(body + "=".repeat(posmod(-body.length(), 4)))
	var packed: PackedByteArray = bytes.slice(CHECK_BYTES)
	if packed.is_empty() or bytes.slice(0, CHECK_BYTES) != _get_check(packed):
		return _fail(ERROR_BROKEN)
	var parser: JSON = JSON.new()
	if parser.parse(packed.decompress_dynamic(MAX_JSON_BYTES, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8()) != OK or not (parser.data is Dictionary):
		return _fail(ERROR_BROKEN)
	var values: Dictionary = {}
	var source: Dictionary = upgrade(parser.data, version)
	for path: String in source:
		var value: Variant = clean(path, source[path])
		if value != null:
			values[path] = value
	return {"error": ERROR_NONE, "values": values, "skipped": source.size() - values.size()}


## 예전 버전의 값을 지금 뜻으로 바꾼다. 소음의 크기 1~2는 1단계, 3~5는 2단계, 6부터는 3단계다. 종류로 바뀐 선택지의 예전 물건 값은 버린다.
static func upgrade(values: Dictionary, version: int) -> Dictionary:
	var result: Dictionary = values.duplicate(true)
	if version < KIND_VERSION:
		for path: String in values:
			if KIND_CHOICES.any(func(list: String) -> bool: return path.begins_with("event/%s/" % list)):
				result.erase(path)
	if version >= NOISE_LEVEL_VERSION:
		return result
	for path: String in result:
		if path.begins_with("event/") and path.ends_with("/effect/noise") and (result[path] is float or result[path] is int):
			var size: float = result[path]
			result[path] = 0.0 if size < 1.0 else (1.0 if size < 3.0 else (2.0 if size < 6.0 else 3.0))
	return result


static func _fail(error: StringName) -> Dictionary:
	return {"error": error, "values": {}, "skipped": 0}


static func _get_check(packed: PackedByteArray) -> PackedByteArray:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(packed)
	return context.finish().slice(0, CHECK_BYTES)


## 이 버전에서 쓸 수 있는 값으로 고친다. 쓸 수 없으면 null.
static func clean(path: String, value: Variant) -> Variant:
	if not TuningRanges.get_stat_options(path).is_empty():
		return value if value is String and TuningRanges.get_stat_options(path).has(value) else null
	if TuningRanges.is_item_list(path):
		var items: Dictionary = ForagingSystem.load_items_table()
		var is_valid: bool = value is Array and (value as Array).size() <= TuningRanges.MAX_LIST_ITEMS and (value as Array).all(func(id: Variant) -> bool: return id is String and items.has(id))
		return value if is_valid else null
	if TuningRanges.get_limits(path).is_empty() or not (value is float or value is int) or not is_finite(value):
		return null
	return TuningRanges.fit(path, value)
