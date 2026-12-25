class_name SiteInfo
extends RefCounted
## 지도에서 고른 칸에 있는 시설의 설명. 어떤 곳인지, 무엇을 얻는지, 무엇이 위험한지, 이미 뒤졌는지를 짧은 줄로 만든다.
## 수치와 나오는 물건은 규칙의 상수와 채집 표에서 읽는다. 한국어 문장의 번역은 PhraseTable에 있다.

const LOOT_SHOWN: int = 3
const SHELTER_NOTE: String = "이 칸은 거점이 되어 밤 추위를 덜어 줍니다"
const POI_NOTES: Dictionary = {
	HexGrid.POI_HOUSE: ["사람이 떠난 낡은 집입니다", SHELTER_NOTE],
	HexGrid.POI_TENT: ["누군가 머물다 떠난 야영지입니다", SHELTER_NOTE],
	HexGrid.POI_CAVE: ["적의 눈을 피해 숨을 수 있는 동굴입니다", SHELTER_NOTE],
	HexGrid.POI_SUPPLY_POST: ["비상 물자를 쌓아 둔 초소입니다"],
	HexGrid.POI_LAB: ["재료를 모아 오면 백신을 만들 수 있습니다"],
}


## {"title": 이름, "header": 첫 줄(시설 이름표가 따로 있는 칸은 빈 글자), "is_danger", "lines": 설명}. 시설이 없거나 아직 못 본 칸이면 빈 값.
static func describe(grid: HexGrid, coord: Vector2i, state: Node) -> Dictionary:
	if grid == null or state == null or not grid.has_tile(coord) or grid.get_visibility(coord) == HexGrid.VisibilityState.UNEXPLORED:
		return {}
	var info: Dictionary = {"title": "", "header": "", "is_danger": false, "lines": PackedStringArray()}
	var lines: PackedStringArray = PackedStringArray()
	var day: int = int(state.get("day"))
	var poi: StringName = grid.get_poi_type(coord)
	var trader: StringName = TradeSystem.get_kind(grid, coord)
	if not poi.is_empty():
		info["title"] = grid.get_poi_label(coord)
		lines.append_array(_describe_poi(grid, coord, state, poi, day))
	elif not trader.is_empty():
		info["title"] = TradeSystem.LABELS[trader]
		info["header"] = _t(state, "ui.tile.trader.%s" % trader, [TradeSystem.get_days_left(grid, coord, day)])
		lines.append("가진 물건을 상대의 물건과 맞바꿉니다. 행동력은 들지 않습니다")
		if trader == TradeSystem.CAMP and not bool(grid.traders[coord]["visited"]):
			lines.append("처음 찾아가면 정신력 +%d" % TradeSystem.CAMP_VISIT_SANITY)
	elif grid.nests.has(coord):
		info["title"] = "좀비 둥지"
		info["is_danger"] = true
		info["header"] = _t(state, "ui.tile.nest", [NestSystem.get_days_to_spawn(grid, coord, day), NestSystem.BURN_AP])
		lines.append("태우기 전까지 %d일마다 좀비가 나오고, 둘레 %d칸이 더 위험해집니다" % [NestSystem.SPAWN_DAYS, NestSystem.SPAWN_RANGE])
		lines.append("태우면 귀한 보급품 1개를 얻습니다")
	elif EndingSystem.get_target_coord(state, "evac_coord") == coord:
		info["title"] = "대피 지점"
		info["header"] = "대피 지점: 이 칸에 들어가면 구조됩니다"
	elif grid.has_tile_campfire(coord):
		info["title"] = "모닥불"
		info["header"] = "모닥불: 이 칸에서 밤을 보내면 덜 춥습니다"
	else:
		return {}
	if grid.has_tile_campfire(coord) and trader != TradeSystem.CAMP:
		lines.append("불이 앞으로 %d밤 더 탑니다. 고기를 굽고, 물을 끓이고, 몸을 데울 수 있습니다" % grid.get_campfire_nights(coord))
	info["lines"] = lines
	return info


static func _describe_poi(grid: HexGrid, coord: Vector2i, state: Node, poi: StringName, day: int) -> PackedStringArray:
	var special: StringName = grid.get_special_type(coord)
	var tile: Dictionary = grid.get_special_tile(coord)
	var is_deep_ready: bool = SpecialTiles.can_deep_search(special) and not bool(tile["deep_searched"])
	var lines: PackedStringArray = PackedStringArray()
	lines.append_array(PackedStringArray(POI_NOTES.get(poi, [])))
	var hint: StringName = LootHint.get_hint(poi, grid.map_seed, coord)
	if hint != LootHint.NONE and not grid.is_tile_depleted(coord):
		lines.append(LootHint.NOTES[hint])
	if poi == HexGrid.POI_WINDMILL:
		lines.append("높은 풍차입니다. 들어가면 주변 %d칸이 보입니다" % HexGrid.WINDMILL_SCOUT_RADIUS)
	for entry: Array in SpecialTiles.TRAITS.get(special, []):
		if is_deep_ready if str(entry[0]).begins_with("deep:") else special != SpecialTiles.LAB: # 연구소는 재료를 아래에 따로 적는다
			lines.append(entry[1])

	if grid.is_tile_depleted(coord):
		lines.append("이미 다 뒤진 곳입니다")
	elif grid.get_remaining_drop_count(coord) > 0:
		lines.append("얻는 것: %s 등" % ", ".join(_get_main_loot(poi, hint)))
		if ForagingSystem.POI_FORAGE_INFECTION.has(poi):
			lines.append("위험: 뒤질 때마다 감염 +%d" % int(ForagingSystem.POI_FORAGE_INFECTION[poi]))
	if is_deep_ready:
		lines.append(_t(state, "ui.tile.deep_ready", [SpecialTiles.DEEP_AP, SpecialTiles.get_deep_noise(special)]))
	elif SpecialTiles.can_deep_search(special):
		lines.append(_t(state, "ui.tile.deep_done"))
	match special:
		SpecialTiles.LAB:
			lines.append(_t(state, "ui.tile.research", [TranslationServer.translate(EndingSystem.format_research_needs(state))]))
		SpecialTiles.RADIO:
			if bool(tile["special_used"]):
				lines.append("이미 가동한 통신탑입니다")
		SpecialTiles.LOOKOUT:
			if bool(tile["special_used"]):
				lines.append("이미 올라가 본 곳입니다")
		SpecialTiles.HOT_SPRING:
			if int(tile["special_day"]) == day:
				lines.append("오늘은 이미 몸을 녹였습니다")
	return lines


## 한 번 뒤질 때 가장 잘 나오는 물건들의 이름
static func _get_main_loot(poi: StringName, hint: StringName) -> PackedStringArray:
	ForagingSystem.ensure_item_translations_loaded()
	var ranked: Array[Array] = []
	for entry: Dictionary in LootHint.apply(ForagingSystem.new().get_poi_drop_table(poi), hint):
		ranked.append([-int(entry["weight"]), ranked.size(), str(entry["id"])])
	ranked.sort()
	var names: PackedStringArray = PackedStringArray()
	for entry: Array in ranked.slice(0, LOOT_SHOWN):
		var name_key: String = ForagingSystem.get_item_name_key(entry[2])
		var localized: String = TranslationServer.translate(name_key)
		names.append(localized if localized != name_key else ForagingSystem.get_item_label(entry[2], false))
	return names


static func _t(state: Node, key: String, args: Array = []) -> String:
	return str(state.call("t", key, "", args))
