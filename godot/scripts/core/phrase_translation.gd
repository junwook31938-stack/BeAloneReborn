extends Translation
## 완성된 한국어 화면 문구를 영어·일본어로 바꾼다. Label·Button은 화면에 그릴 때 text를 자동으로 번역하므로
## 게임 로직과 저장 데이터는 한국어 원문을 그대로 쓰고, 언어를 바꾸면 이미 쌓인 활동 로그까지 함께 바뀐다.
## 번역 키가 있는 문구는 GameState.t()가 먼저 번역하며, 여기는 키가 없는 문구만 맡는다.

static var PHRASES: Dictionary = preload("res://scripts/core/phrase_table.gd").PHRASES.merged(preload("res://scripts/core/event_phrases.gd").PHRASES)
const LOCALES: Array[String] = ["en", "ja"] # PHRASES 값의 순서
const SEPARATORS: Array[String] = ["\n", "  |  ", " | ", " · ", " → ", " & ", ", "]
const LEADING_TEXT: String = "((?:(?! · |\\] ).)*?)" # 맨 앞의 %s가 앞 문장이나 로그 머리말까지 삼키지 않게 한다
const MAX_CACHE: int = 3000

static var _installed: Array[Translation] = []
static var _hangul: RegEx = RegEx.create_from_string("[가-힣]")
static var _spec: RegEx = RegEx.create_from_string("%(?:\\.\\d)?[dsf]")
static var _tag: RegEx = RegEx.create_from_string("^(\\s*)\\[([^\\]]+)\\](\\s*)(.*)$")
static var _mark: RegEx = RegEx.create_from_string("^((?:[◆✔✓⚠•▲▼←→]|\\+(?!\\d))+\\s*)(.+)$") # 앞에 붙는 기호
static var _paren: RegEx = RegEx.create_from_string("^(.*?\\S)?(\\s?)\\(([^()]*)\\)$")
static var _patterns: Array[Dictionary] = [] # {regex, key, size}: 고정 글자가 많은 것부터
static var _nouns: Array[String] = [] # 자리 표시가 없는 두 글자 이상 문구, 긴 것부터

var _index: int = 0
var _cache: Dictionary = {}


static func install() -> void:
	if not _installed.is_empty():
		return
	_build_patterns()
	for i: int in range(LOCALES.size()):
		var translation: Translation = new()
		translation.locale = LOCALES[i]
		translation._index = i
		_installed.append(translation)
		TranslationServer.add_translation(translation)


static func has_korean(text: String) -> bool:
	return _hangul.search(text) != null


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	# 한국어로 할 때도 엔진이 대체 언어로 이 번역을 찾으므로 여기서 막는다
	if not TranslationServer.get_locale().begins_with(locale):
		return &""
	var text: String = String(src_message)
	if not has_korean(text):
		return &""
	return StringName(translate(text))


func translate(text: String) -> String:
	if _cache.has(text):
		return _cache[text]
	if _cache.size() >= MAX_CACHE:
		_cache.clear()
	var result: String = _translate(text)
	_cache[text] = result
	return result


func _translate(text: String) -> String:
	if PHRASES.has(text):
		return PHRASES[text][_index]
	if not has_korean(text):
		return text
	var trimmed: String = text.strip_edges()
	if trimmed != text:
		return text.replace(trimmed, translate(trimmed))
	if text.contains("\n"):
		return _translate_pieces(text, "\n")
	var mark: RegExMatch = _mark.search(text)
	if mark != null:
		return mark.get_string(1) + translate(mark.get_string(2))
	for pattern: Dictionary in _patterns:
		var found: RegExMatch = (pattern["regex"] as RegEx).search(text)
		if found != null:
			return _fill(PHRASES[pattern["key"]][_index], found)
	var tag: RegExMatch = _tag.search(text)
	if tag != null:
		return "%s[%s]%s%s" % [tag.get_string(1), translate(tag.get_string(2)), tag.get_string(3), translate(tag.get_string(4))]
	var paren: RegExMatch = _paren.search(text)
	if paren != null:
		return "%s%s(%s)" % [translate(paren.get_string(1)), paren.get_string(2), translate(paren.get_string(3))]
	for separator: String in SEPARATORS:
		if text.contains(separator):
			return _translate_pieces(text, separator)
	var replaced: String = _replace_nouns(text)
	if has_korean(replaced) and replaced.contains(" "):
		return _translate_pieces(replaced, " ")
	return replaced


func _translate_pieces(text: String, separator: String) -> String:
	var pieces: PackedStringArray = PackedStringArray()
	for piece: String in text.split(separator):
		pieces.append(translate(piece))
	return separator.join(pieces)


## 원문에서 잡아낸 값을 번역문의 자리 표시에 차례로 넣는다. 값에 든 한국어도 번역한다.
func _fill(template: String, found: RegExMatch) -> String:
	var out: String = ""
	var from: int = 0
	var group: int = 1
	for spec: RegExMatch in _spec.search_all(template):
		out += template.substr(from, spec.get_start() - from) + translate(found.get_string(group))
		from = spec.get_end()
		group += 1
	return (out + template.substr(from)).replace("%%", "%")


func _replace_nouns(text: String) -> String:
	for noun: String in _nouns:
		if text.contains(noun):
			text = text.replace(noun, PHRASES[noun][_index])
	return text


static func _build_patterns() -> void:
	for key: String in PHRASES:
		var specs: Array[RegExMatch] = _spec.search_all(key)
		if specs.is_empty() and not key.contains("%%"):
			if key.length() >= 2:
				_nouns.append(key)
			continue
		var source: String = "^"
		var from: int = 0
		var fixed_size: int = 0
		for spec: RegExMatch in specs:
			var fixed: String = key.substr(from, spec.get_start() - from).replace("%%", "%")
			fixed_size += fixed.length()
			source += _escape(fixed) + (LEADING_TEXT if source == "^" and fixed.is_empty() and spec.get_string() == "%s" else _get_value_pattern(spec.get_string()))
			from = spec.get_end()
		var tail: String = key.substr(from).replace("%%", "%")
		_patterns.append({"regex": RegEx.create_from_string(source + _escape(tail) + "$"), "key": key, "size": fixed_size + tail.length()})
	_patterns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["size"] > b["size"])
	_nouns.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())


static func _get_value_pattern(spec: String) -> String:
	if spec.ends_with("d"):
		return "([+-]?\\d+)"
	return "([+-]?\\d+\\.\\d+)" if spec.ends_with("f") else "(.*?)"


static func _escape(text: String) -> String:
	var out: String = ""
	for letter: String in text:
		out += "\\" + letter if letter in "\\^$.|?*+()[]{}" else letter
	return out
