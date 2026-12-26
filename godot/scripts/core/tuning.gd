class_name Tuning
extends RefCounted
## 관리자 화면에서 바꾼 표 값(이벤트, 채집, 적)을 규칙의 기본 표에 덮어쓴다. 개발자 모드가 꺼져 있으면 기본 표를 그대로 쓴다.
## 경로 = "표 이름/키/키/...". 물건 목록처럼 {"id": ...}가 늘어선 배열은 id로 찾는다. 예: "event/supply_cache/choices/risky/effect/hp"

const DROP_KEYS: Array[String] = ["effect", "items", "needs"] # 이 안에서 0은 '없음'이라 지운다

static var _overrides: Dictionary = {}
static var _patched: Dictionary = {} # 표 이름 -> 덮어쓴 표


static func set_overrides(overrides: Dictionary) -> void:
	_overrides = {}
	for path: String in overrides:
		if path.contains("/"):
			_overrides[path] = overrides[path]
	_patched.clear()


static func table(root: String, base: Dictionary) -> Dictionary:
	if _overrides.is_empty():
		return base
	if not _patched.has(root):
		var copy: Dictionary = base.duplicate(true)
		for path: String in _overrides:
			if path.begins_with(root + "/"):
				_write(copy, path.split("/").slice(1), _overrides[path])
		_patched[root] = copy
	return _patched[root]


## 덮어쓴 값 하나를 바로 읽는다(채집 개수 확률). 바꾸지 않았으면 default_value.
static func get_value(path: String, default_value: Variant) -> Variant:
	return _overrides.get(path, default_value)


## 표에 적힌 원래 값. 없으면 null.
static func read(base: Dictionary, keys: PackedStringArray) -> Variant:
	var node: Variant = base
	for key: String in keys:
		if node is Array:
			var index: int = _find_id(node, key)
			node = node[index].get("weight") if index >= 0 else null
		else:
			node = (node as Dictionary).get(key) if node is Dictionary else null
	return node


static func _find_id(list: Array, id: String) -> int:
	return list.find_custom(func(entry: Variant) -> bool: return entry is Dictionary and str(entry["id"]) == id)


static func _write(root: Dictionary, keys: PackedStringArray, value: Variant) -> void:
	var node: Variant = root
	for i: int in range(keys.size() - 1):
		if not (node as Dictionary).has(keys[i]):
			if not DROP_KEYS.has(keys[i]) and keys[i] != "reward": # 업데이트로 없어진 항목에 저장된 값
				return
			node[keys[i]] = {}
		node = node[keys[i]]
	var last: String = keys[-1]
	if node is Array: # 채집 표의 가중치
		var index: int = _find_id(node, last)
		if index >= 0:
			node[index]["weight"] = int(value)
		else:
			(node as Array).append({"id": last, "weight": int(value), "tags": ForagingSystem.get_event_card_tags(last)})
	elif value is Array and (node as Dictionary).get(last) is Array and not (node[last] as Array).is_empty() and node[last][0] is Dictionary: # 적의 전리품
		var old: Array = node[last]
		node[last] = (value as Array).map(func(id: String) -> Dictionary: return old[_find_id(old, id)] if _find_id(old, id) >= 0 else {"id": id, "tags": ForagingSystem.get_event_card_tags(id)})
	elif (value is int or value is float) and keys.size() > 1 and DROP_KEYS.has(keys[-2]) and is_zero_approx(value):
		(node as Dictionary).erase(last)
	else:
		node[last] = int(value) if node.get(last) is int or (value is float and keys.size() > 1 and DROP_KEYS.has(keys[-2])) else value
