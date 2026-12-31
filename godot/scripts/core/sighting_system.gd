class_name SightingSystem
extends RefCounted
## 시야에서 벗어난 적을 마지막으로 본 칸에 남기는 표시. 적의 실제 위치가 아니라 플레이어의 기억이며, 규칙에는 영향을 주지 않는다.
## 표시는 HexGrid.sightings에 {칸: {"id", "type", "label", "threat", "day"}}로 두고, 적의 entity에는 자기 표시의 번호를 seen_id로 적는다.

const KEEP_DAYS: int = 3 # 이만큼 날이 지나면 잊는다


static func get_visible_enemy_coords(grid: HexGrid) -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for coord: Vector2i in grid._visible_coords.keys():
		if grid.get_visibility(coord) == HexGrid.VisibilityState.VISIBLE and not grid.get_hostile_entity_at(coord).is_empty():
			coords.append(coord)
	return coords


## enemy_coord에 있는 적의 표시를 그 칸에 남긴다. 같은 적의 예전 표시는 지운다.
static func remember(grid: HexGrid, enemy_coord: Vector2i) -> void:
	var ent: Dictionary = grid.get_hostile_entity_at(enemy_coord)
	if ent.is_empty():
		return
	forget(grid, ent)
	var id: int = _get_next_id(grid)
	grid.sightings[enemy_coord] = {"id": id, "type": str(ent["type"]), "label": str(ent.get("label", "")), "threat": str(ent.get("threat", "")), "day": grid._get_current_day()}
	(grid._tiles[enemy_coord] as Dictionary)["entity"]["seen_id"] = id


## 이 적의 표시만 지운다. 같은 칸에 새로 남은 다른 적의 표시는 그대로 둔다.
static func forget(grid: HexGrid, ent: Dictionary) -> void:
	if not ent.has("seen_id"):
		return
	for coord: Vector2i in grid.sightings.keys():
		if int(grid.sightings[coord]["id"]) == int(ent["seen_id"]):
			grid.sightings.erase(coord)
	ent.erase("seen_id")


static func _get_next_id(grid: HexGrid) -> int:
	var last: int = 0
	for seen: Dictionary in grid.sightings.values():
		last = maxi(last, int(seen["id"]))
	for entry: Dictionary in grid.get_hostile_entities():
		last = maxi(last, int((entry["entity"] as Dictionary).get("seen_id", 0)))
	return last + 1


## 다시 보인 적의 표시, 지금 보이는 칸의 표시, 오래된 표시를 지운다.
static func refresh(grid: HexGrid) -> void:
	if grid.sightings.is_empty():
		return
	for coord: Vector2i in get_visible_enemy_coords(grid):
		forget(grid, (grid._tiles[coord] as Dictionary)["entity"])
	for coord: Vector2i in grid.sightings.keys():
		if grid.get_visibility(coord) == HexGrid.VisibilityState.VISIBLE or _get_age(grid, coord) >= KEEP_DAYS:
			grid.sightings.erase(coord)


## 이 칸에 보여 줄 표시. 없으면 빈 Dictionary. age는 본 뒤로 지난 날 수다.
static func get_at(grid: HexGrid, coord: Vector2i) -> Dictionary:
	if not grid.sightings.has(coord) or grid.get_visibility(coord) == HexGrid.VisibilityState.VISIBLE or _get_age(grid, coord) >= KEEP_DAYS:
		return {}
	return (grid.sightings[coord] as Dictionary).merged({"age": _get_age(grid, coord)})


static func _get_age(grid: HexGrid, coord: Vector2i) -> int:
	return maxi(0, grid._get_current_day() - int(grid.sightings[coord]["day"]))


# ==============================================================================
# 저장
# ==============================================================================
static func export_sightings(grid: HexGrid) -> Array:
	return grid.sightings.keys().map(func(coord: Vector2i) -> Array:
		var seen: Dictionary = grid.sightings[coord]
		return [coord.x, coord.y, seen["type"], seen["label"], seen["threat"], seen["day"], seen["id"]])


## 표시가 없던 구버전 세이브는 빈 채로 시작한다.
static func import_sightings(grid: HexGrid, raw: Variant) -> void:
	grid.sightings.clear()
	if not raw is Array:
		return
	for entry: Variant in raw:
		if entry is Array and (entry as Array).size() >= 7 and HexGrid.is_hostile_entity_type(StringName(str(entry[2]))):
			var coord: Vector2i = Vector2i(int(entry[0]), int(entry[1]))
			if grid.has_tile(coord):
				grid.sightings[coord] = {"id": int(entry[6]), "type": str(entry[2]), "label": str(entry[3]), "threat": str(entry[4]), "day": int(entry[5])}
