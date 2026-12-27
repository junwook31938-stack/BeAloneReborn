class_name TuningDoc
extends RefCounted
## 관리자 화면의 값을 글 파일(마크다운 표)로 내보내고 읽는다. 한 줄이 값 하나라서 메모장으로 고쳐 다시 불러올 수 있다.
## 읽을 때는 "지금 값"이 그 파일의 "기본값"과 다른 줄만 바꾼 값으로 본다. 그래서 다른 버전에서 만든 파일도 손대지 않은 값은 새 기본값을 따라간다.
## 값은 화면에 보이는 대로 적는다(확률은 %, 정신력은 회복이 +). 파일은 믿지 않고 TuningCode.clean()으로 다시 검사한다.

const MARK: String = "WILDCAMP-SETTINGS-1"
const VALUE_MARK: String = "WILDCAMP-VALUES-" # 뒤에 TuningCode.VERSION. 없으면 이 표시가 생기기 전(2)의 파일이다
const END_MARK: String = "WILDCAMP-SETTINGS-END" # 중간에 잘린 파일을 가려낸다
const FILE_NAME: String = "wildcamp-settings.txt"
const MAX_BYTES: int = 2000000
const EMPTY: String = "-"
const COLUMNS: int = 4 # | 항목 | 지금 값 | 기본값 | 경로 |


## 파일에 적을 모든 경로. {묶음 이름: [경로]}. overrides에만 있는 것(더한 물건 따위)도 빠뜨리지 않는다.
static func list_paths(overrides: Dictionary) -> Dictionary:
	var groups: Dictionary = {"event": [], "loot": [], "enemy": [], "gear": [], "item": [], "survival": [], "ending": []}
	for key: String in TuningRanges.GameStateScript.BALANCE_PARAMS:
		(groups[TuningRanges.GameStateScript.BALANCE_PARAMS[key]["tab"]] as Array).append(key)
	_list_events(groups["event"])
	for action: StringName in StatGrowth.ACTIONS:
		groups["survival"].append_array(["growth/%s/stat" % action, "growth/%s/exp" % action])
	for table: String in ["forage", "poi", "special", "deep"]:
		var places: Dictionary = ForagingSystem.FORAGE_TABLE if table == "forage" else TuningRanges.LOOT_TABLES[table]
		for place: StringName in places:
			_list_place(groups["loot"], table, place, places[place])
	groups["enemy"].append_array(["scaling/start_day/alert", "scaling/start_day/crisis"])
	for type: StringName in HexGrid.ENEMY_SHARES:
		groups["enemy"].append("enemy_share/%s" % type)
		for spec: Array in TuningRanges.ENEMY_STATS:
			groups["enemy"].append("enemy/%s/%s" % [type, spec[0]])
		groups["enemy"].append("enemy/%s/reward_cards" % type)
	for id: String in TuningRanges.GameStateScript.GEAR_STATS:
		for spec: Array in TuningRanges.get_gear_fields(id):
			groups["gear"].append("gear/%s/%s" % [id, spec[0]])
	for id: String in ForagingSystem.get_item_deltas():
		for key: String in TuningRanges.ITEM_KEYS:
			groups["item"].append("item/%s/%s" % [id, key])
	var roots: Dictionary = {"growth": "survival", "event": "event", "check": "event", "roll": "event", "enemy": "enemy", "enemy_share": "enemy", "scaling": "enemy", "gear": "gear", "item": "item"}
	for path: String in overrides:
		if not path.contains("/"): # 단일 수치는 위에서 모두 적었다
			continue
		var group: Array = groups[roots.get(path.get_slice("/", 0), "loot")]
		if not group.has(path) and _is_known(path):
			group.append(path)
	return groups


static func _list_events(out: Array) -> void:
	for id: StringName in ForagingSystem.MAP_EVENTS:
		out.append("event/%s/weight" % id)
		if ForagingSystem.EVENT_CHECKS.has(id):
			_list_roll(out, "check/%s" % id, ForagingSystem.EVENT_CHECKS[id])
		var choices: Dictionary = ForagingSystem.MAP_EVENTS[id]["choices"]
		for choice: StringName in choices:
			var meta: Dictionary = choices[choice]
			var base: String = "event/%s/choices/%s" % [id, choice]
			if meta.has("dc"):
				_list_roll(out, base, meta)
			for key: String in EventChoices.EFFECT_KEYS:
				if (meta.get("effect", {}) as Dictionary).has(key):
					out.append("%s/effect/%s" % [base, key])
			for key: String in ["relic", "approach"]:
				if meta.has(key):
					out.append("%s/%s" % [base, key])
			if meta.has("trap"):
				out.append(base + "/trap/chance")
			for group: String in ["items", "needs"]:
				for item_id: String in meta.get(group, {}):
					out.append("%s/%s/%s" % [base, group, item_id])
				if (meta.get(group, {}) as Dictionary).size() > 1:
					out.append("%s/%s_any" % [base, group])
			for list: String in meta.get("reward", {}):
				out.append("%s/reward/%s" % [base, list])
	for id: StringName in EventRolls.get_base():
		_list_roll(out, "roll/%s" % id, EventRolls.get_base()[id])


static func _list_roll(out: Array, base: String, roll: Dictionary) -> void:
	out.append(base + "/stat")
	if roll.has("dc"):
		out.append(base + "/dc")
	out.append(base + "/success_pct")
	if not base.begins_with("event/"): # 선택지의 items는 비용이다
		for item_id: String in roll["items"]:
			out.append("%s/items/%s" % [base, item_id])


static func _list_place(out: Array, table: String, place: StringName, source: Variant) -> void:
	var prefix: String = "%s/%s" % [table, place]
	var ids: Array = []
	if table == "forage":
		if not bool(source["forageable"]):
			return
		out.append_array([prefix + "/ap_cost", prefix + "/traces"])
		ids = (source["drops"] as Array).map(func(entry: Dictionary) -> String: return entry["id"])
		for id: String in ids:
			out.append("%s/drops/%s" % [prefix, id])
	else:
		ids = (source as Array).map(func(entry: Dictionary) -> String: return entry["id"]) if source is Array else (source as Dictionary).keys()
		for id: String in ids:
			out.append("%s/%s" % [prefix, id])
	for id: String in ids:
		for count: int in ForagingSystem.EXTRA_COUNTS:
			if ForagingSystem.get_default_count_chance(prefix, id, count) > 0:
				out.append("count/%s/%s/%d" % [prefix, id, count])


static func _is_known(path: String) -> bool:
	return TuningRanges.is_item_list(path) or not TuningRanges.get_stat_options(path).is_empty() or not TuningRanges.get_limits(path).is_empty()


## describe(경로) = 사람이 읽을 이름, get_default(경로) = 기본값, titles = {묶음: 제목}, names = 물건 목록과 스탯 칸에 적는 이름표
static func build(overrides: Dictionary, titles: Dictionary, intro: String, header: Array, names: String, describe: Callable, get_default: Callable) -> String:
	var lines: PackedStringArray = PackedStringArray(["# WildCamp", "", "<!-- %s -->" % MARK, "<!-- %s%d -->" % [VALUE_MARK, TuningCode.VERSION], intro, ""])
	var groups: Dictionary = list_paths(overrides)
	for group: String in groups:
		lines.append_array(["## %s" % titles[group], "", "| %s |" % " | ".join(header), "|---|---|---|---|"])
		for path: String in groups[group]:
			var default_value: Variant = get_default.call(path)
			lines.append("| %s | %s | %s | %s |" % [str(describe.call(path)).replace("|", "/").replace("\n", " "), _format(path, overrides.get(path, default_value)), _format(path, default_value), path])
		lines.append("")
	lines.append_array([names, "", "<!-- %s -->" % END_MARK])
	return "\n".join(lines) + "\n"


## 파일의 글을 읽는다. 돌려주는 모양은 TuningCode.decode()와 같다. 표 대신 값 코드가 들어 있으면 그것을 읽는다.
static func parse(text: String, get_default: Callable) -> Dictionary:
	if not text.contains(MARK):
		return TuningCode.decode(text)
	if not text.contains(END_MARK):
		return {"error": TuningCode.ERROR_BROKEN, "values": {}, "skipped": 0}
	var values: Dictionary = {}
	var skipped: int = 0
	var mark: RegExMatch = RegEx.create_from_string(VALUE_MARK + "(\\d{1,4})").search(text)
	var version: int = int(mark.get_string(1)) if mark != null else 2
	if version > TuningCode.VERSION:
		return {"error": TuningCode.ERROR_VERSION, "values": {}, "skipped": 0}
	var lines: PackedStringArray = text.split("\n")
	for i: int in range(lines.size()):
		var line: String = lines[i]
		if i + 1 < lines.size() and lines[i + 1].replace(" ", "").begins_with("|--"): # 표의 머리글. 편집기가 칸을 맞추며 빈칸을 넣기도 한다
			continue
		var cells: PackedStringArray = line.strip_edges().trim_prefix("|").trim_suffix("|").split("|")
		if not line.strip_edges().begins_with("|") or cells.size() != COLUMNS or cells[0].strip_edges().begins_with("---"):
			continue
		var path: String = cells[3].strip_edges()
		var shown: String = cells[1].strip_edges()
		var old_default: String = cells[2].strip_edges()
		if shown == old_default or (shown.is_valid_float() and old_default.is_valid_float() and is_equal_approx(float(shown), float(old_default))):
			continue
		var value: Variant = _read(path, shown) if _is_known(path) else null
		if value == null:
			skipped += 1
		elif not _is_same(value, get_default.call(path)):
			values[path] = value
	return {"error": TuningCode.ERROR_NONE, "values": TuningCode.upgrade(values, version), "skipped": skipped}


static func _is_same(value: Variant, default_value: Variant) -> bool:
	return value == default_value if value is Array or value is String else is_equal_approx(float(value), float(default_value))


static func _format(path: String, value: Variant) -> String:
	if value is Array:
		return EMPTY if (value as Array).is_empty() else ", ".join(value)
	if value is String:
		return EMPTY if (value as String).is_empty() else value
	return String.num(snappedf(float(value) * TuningRanges.get_scale(path), 0.001), 3).trim_suffix(".0")


static func _read(path: String, shown: String) -> Variant:
	if TuningRanges.is_item_list(path):
		return TuningCode.clean(path, [] if shown == EMPTY else Array(shown.split(",", false)).map(func(id: String) -> String: return id.strip_edges()))
	if not TuningRanges.get_stat_options(path).is_empty():
		return TuningCode.clean(path, "" if shown == EMPTY else shown)
	return TuningCode.clean(path, float(shown) / TuningRanges.get_scale(path)) if shown.is_valid_float() else null
