class_name TuningCode
extends RefCounted
## 관리자 화면에서 바꾼 값을 글자 코드 하나로 주고받는다. 코드 = "WC1-" + 검사값 4바이트와 압축한 JSON을 글자로 바꾼 것.
## 받은 코드는 믿지 않는다. 글자가 빠졌거나 버전이 다르면 통째로 거절하고, 이 버전에 없는 항목과 형식이 틀린 값은 건너뛰고, 범위를 벗어난 값은 범위 안으로 옮긴다.

const PREFIX: String = "WC"
const VERSION: int = 1 # 코드의 형식을 바꾸면 올린다. 표에 항목이 늘거나 줄 때는 올리지 않는다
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
	if int(found.get_string(1)) != VERSION:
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
	for path: String in parser.data:
		var value: Variant = clean(path, parser.data[path])
		if value != null:
			values[path] = value
	return {"error": ERROR_NONE, "values": values, "skipped": (parser.data as Dictionary).size() - values.size()}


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
