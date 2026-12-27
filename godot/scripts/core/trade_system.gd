class_name TradeSystem
extends RefCounted
## 떠돌이 상인과 생존자 캠프. 돈은 없고, 상대가 내놓은 물건마다 받고 싶어 하는 물건이 몇 가지 정해져 있다.
## 플레이어는 그 가운데 가진 것 하나를 골라 맞바꾼다. 교환에는 AP가 들지 않는다.
## 상인: 며칠마다 나타나 잠시 머물며 귀한 물건을 내놓는다. 캠프: 한 번 생기면 계속 있고 생필품을 내놓으며 안전하게 잘 수 있다.
## 위치와 제안은 HexGrid.traders에 있고 맵과 함께 저장된다: 칸 -> {"kind", "born", "stock_day", "visited", "offers"}

const MERCHANT: StringName = &"merchant"
const CAMP: StringName = &"camp"
const LABELS: Dictionary = {MERCHANT: "떠돌이 상인", CAMP: "생존자 캠프"}
const ART_PATHS: Dictionary = {MERCHANT: "res://art/enemies/piece_merchant.png", CAMP: "res://art/miniatures/poi_survivor_camp.png"}

const MERCHANT_FIRST_DAY: int = 4
const MERCHANT_INTERVAL: int = 6
const MERCHANT_STAY_DAYS: int = 3
const MERCHANT_DISTANCE: Vector2i = Vector2i(3, 5) # 플레이어에게서 떨어진 거리(칸): 최소, 최대
const CAMP_FIRST_DAY: int = 3
const CAMP_DISTANCE: Vector2i = Vector2i(5, 8)
const CAMP_GAP: int = 14 # 이 거리 안에 캠프가 없을 때만 새 캠프가 생긴다
const CAMP_RESTOCK_DAYS: int = 5

const OFFER_COUNT: int = 3
const WANT_COUNT: int = 3
const MAX_WANT: int = 4 # 한 번에 달라고 하는 최대 개수
const MAX_OVERPAY: float = 1.6 # 값어치가 이보다 비싼 물건은 달라고 하지 않는다
const MERCHANT_RELIC_CHANCE: float = 0.35
const RELIC_VALUES: Dictionary = {&"common": 13, &"rare": 17, &"legendary": 22} # 가장 비싼 값(하드코어)에도 MAX_WANT개로 낼 물건이 WANT_COUNT가지는 있어야 한다
const MIN_CONDITION: float = 0.5 # 내구도나 탄약이 절반도 안 남은 물건은 받지 않는다

# 물건의 값어치. 여기 없는 물건(백신 재료, 무전 단서 등)은 주고받지 않는다
const VALUES: Dictionary = {
	"branch": 1, "stone": 1, "cloth": 1, "empty_bottle": 1, "wild_berry": 1,
	"scrap_metal": 2, "rope": 2, "duct_tape": 2, "hide": 2, "wild_herb": 2, "raw_meat": 2, "matches": 2, "flint": 2,
	"canned_food": 3, "dried_meat": 3, "cooked_meat": 3, "water_bottle": 3, "chocolate": 3, "purification_tablet": 4, "painkiller": 3, "coffee": 4, "book": 5, "playing_cards": 5, "music_box": 9,
	"bandage": 3, "disinfectant": 3, "torch": 3, "lockpick": 3, "snare": 3, "scrap_knife": 3, "smoke_bomb": 4, "signal_flare": 4,
	"energy_drink": 5, "hand_pump": 5, "ration_pack": 5, "antibiotics": 5, "syringe": 6, "ammo_box": 6, "knife": 5, "crowbar": 5, "spear": 6, "iron_pipe": 6,
	"compass": 6, "flashlight": 6, "multitool": 6, "rag_clothes": 3, "leather_vest": 6, "binoculars": 7, "machete": 7, "helmet": 8, "bulletproof_vest": 11,
	"winter_coat": 6, "tent": 6, "medkit": 7, "axe": 7, "grappling_hook": 7, "pistol": 9, "shotgun": 12, "hunting_rifle": 12,
}
# 내놓는 물건과 개수
const GIVES: Dictionary = {
	MERCHANT: [["energy_drink", 1], ["hand_pump", 1], ["medkit", 1], ["antibiotics", 1], ["syringe", 1], ["ammo_box", 1], ["ration_pack", 2], ["signal_flare", 1], ["smoke_bomb", 1], ["axe", 1], ["pistol", 1], ["shotgun", 1], ["hunting_rifle", 1], ["grappling_hook", 1], ["winter_coat", 1], ["compass", 1], ["flashlight", 1], ["binoculars", 1], ["multitool", 1], ["leather_vest", 1], ["helmet", 1], ["bulletproof_vest", 1], ["machete", 1], ["coffee", 1], ["music_box", 1]],
	CAMP: [["canned_food", 2], ["dried_meat", 2], ["water_bottle", 1], ["bandage", 2], ["disinfectant", 1], ["painkiller", 1], ["purification_tablet", 1], ["chocolate", 1], ["matches", 2], ["torch", 1], ["rope", 1], ["duct_tape", 2], ["snare", 1], ["book", 1], ["playing_cards", 1]],
}
# 받고 싶어 하는 물건. 상인은 어디서나 팔리는 것, 캠프는 살림에 쓸 재료와 연장을 찾는다
const WANTS: Dictionary = {
	MERCHANT: ["canned_food", "dried_meat", "cooked_meat", "chocolate", "bandage", "painkiller", "disinfectant", "purification_tablet", "ration_pack", "antibiotics", "ammo_box", "medkit", "torch", "lockpick", "hide", "scrap_metal", "duct_tape", "knife", "crowbar", "spear", "axe", "pistol", "winter_coat", "leather_vest", "compass", "binoculars", "multitool"],
	CAMP: ["branch", "stone", "cloth", "scrap_metal", "rope", "hide", "raw_meat", "wild_herb", "wild_berry", "empty_bottle", "duct_tape", "matches", "flint", "scrap_knife", "knife", "spear", "crowbar", "iron_pipe", "flashlight"],
}


## 밤이 지날 때 한 번 부른다. {"born": [{"coord", "kind"}], "left": 떠난 상인의 칸들}
static func pass_night(grid: HexGrid, day: int) -> Dictionary:
	var left: Array[Vector2i] = []
	for coord: Vector2i in get_coords(grid):
		if grid.traders[coord]["kind"] == MERCHANT and get_days_left(grid, coord, day) <= 0:
			grid.traders.erase(coord)
			left.append(coord)
	var born: Array[Dictionary] = []
	if day >= CAMP_FIRST_DAY and not get_coords(grid, CAMP).any(func(camp: Vector2i) -> bool: return HexGrid.hex_distance(camp, grid.player_coord) <= CAMP_GAP):
		_create(grid, CAMP, day, CAMP_DISTANCE, born)
	if day >= MERCHANT_FIRST_DAY and (day - MERCHANT_FIRST_DAY) % MERCHANT_INTERVAL == 0:
		_create(grid, MERCHANT, day, MERCHANT_DISTANCE, born)
	if not left.is_empty() or not born.is_empty():
		grid.grid_changed.emit()
	return {"born": born, "left": left}


static func get_coords(grid: HexGrid, kind: StringName = &"") -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for coord: Vector2i in grid.traders:
		if kind.is_empty() or grid.traders[coord]["kind"] == kind:
			coords.append(coord)
	coords.sort()
	return coords


static func get_kind(grid: HexGrid, coord: Vector2i) -> StringName:
	return grid.traders[coord]["kind"] if grid.traders.has(coord) else &""


## 상인이 떠나거나 캠프가 새 물건을 내놓기까지 남은 날
static func get_days_left(grid: HexGrid, coord: Vector2i, day: int) -> int:
	var trader: Dictionary = grid.traders[coord]
	if trader["kind"] == MERCHANT:
		return int(trader["born"]) + MERCHANT_STAY_DAYS - day
	return CAMP_RESTOCK_DAYS - posmod(day - int(trader["born"]), CAMP_RESTOCK_DAYS)


## 지금 있는 칸의 상대를 만난다. 처음이거나 새 물건이 들어올 때가 됐으면 제안을 새로 정한다.
## {"kind", "first": 처음 만남}. 아무도 없으면 빈 값.
static func meet(grid: HexGrid, state: Node, day: int) -> Dictionary:
	var coord: Vector2i = grid.player_coord
	if not grid.traders.has(coord):
		return {}
	var trader: Dictionary = grid.traders[coord]
	var stock_day: int = int(trader["born"])
	if trader["kind"] == CAMP:
		stock_day = day + get_days_left(grid, coord, day) - CAMP_RESTOCK_DAYS
	if int(trader["stock_day"]) != stock_day:
		trader["stock_day"] = stock_day
		trader["offers"] = _build_offers(grid, state, coord, trader["kind"], stock_day)
	var is_first: bool = not bool(trader["visited"])
	trader["visited"] = true
	return {"kind": trader["kind"], "first": is_first}


## 넘길 수 있는 카드의 위치. 많이 닳은 것부터다. 절반도 안 남은 물건과 덜 찬 물병은 빼고, 장착한 것은 가방에 없으므로 들어가지 않는다.
static func get_payable_indices(state: Node, item_id: String) -> Array[int]:
	var definition: Dictionary = ForagingSystem.get_item_definition(item_id)
	var full: int = int(definition.get("max_durability", definition.get("durability", 0)))
	var charges: int = int(definition.get("max_charges", 0))
	var cards: Array = state.call("get_cards") as Array
	var found: Array[Array] = []
	for i: int in range(cards.size()):
		var card: Dictionary = cards[i]
		if str(card.get("id", "")) != item_id:
			continue
		var left: int = int(card.get("durability", full))
		if left < full * MIN_CONDITION or int(card.get("charges", charges)) < charges:
			continue
		found.append([left, i])
	found.sort()
	var indices: Array[int] = []
	for entry: Array in found:
		indices.append(entry[1])
	return indices


static func get_block_reason(grid: HexGrid, state: Node, offer_index: int, want_index: int) -> StringName:
	var trader: Dictionary = grid.traders.get(grid.player_coord, {}) as Dictionary
	if trader.is_empty() or offer_index < 0 or offer_index >= (trader["offers"] as Array).size():
		return &"no_trader"
	var offer: Dictionary = trader["offers"][offer_index]
	if want_index < 0 or want_index >= (offer["wants"] as Array).size():
		return &"no_trader"
	if bool(offer["done"]):
		return &"trade_done"
	if bool(offer["relic"]) and bool(state.call("has_relic", offer["give"])):
		return &"relic_owned"
	var want: Dictionary = offer["wants"][want_index]
	if get_payable_indices(state, want["id"]).size() < int(want["count"]):
		return &"trade_short"
	return &""


## 교환하면 늘거나 줄어드는 카드 수. 유물은 가방 칸을 쓰지 않는다.
static func get_card_delta(offer: Dictionary, want: Dictionary) -> int:
	return (0 if bool(offer["relic"]) else int(offer["count"])) - int(want["count"])


## 고른 물건을 넘기고 제안한 물건을 받는다. 제안마다 한 번만 할 수 있다.
static func trade(grid: HexGrid, state: Node, offer_index: int, want_index: int) -> Dictionary:
	var reason: StringName = get_block_reason(grid, state, offer_index, want_index)
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	var offer: Dictionary = grid.traders[grid.player_coord]["offers"][offer_index]
	var want: Dictionary = offer["wants"][want_index]
	var paid: Array[int] = get_payable_indices(state, want["id"]).slice(0, int(want["count"]))
	paid.sort()
	paid.reverse() # 뒤에서부터 빼야 앞 카드의 위치가 밀리지 않는다
	for index: int in paid:
		state.call("remove_card_at", index)
	if bool(offer["relic"]):
		state.call("grant_relic", offer["give"])
	else:
		for _i: int in range(int(offer["count"])):
			state.call("add_card", make_card(offer["give"]), true)
	offer["done"] = true
	return {"ok": true, "reason": &"", "give": offer["give"], "count": int(offer["count"]), "relic": bool(offer["relic"]), "paid": want["id"], "paid_count": int(want["count"])}


## 새것 카드. 내구도, 탄약, 물이 가득 차 있다.
static func make_card(item_id: String) -> Dictionary:
	var definition: Dictionary = ForagingSystem.get_item_definition(item_id)
	var card: Dictionary = {"id": item_id}
	if definition.has("durability"):
		card["durability"] = int(definition.get("max_durability", definition["durability"]))
	if definition.has("max_charges"):
		card["charges"] = int(definition["max_charges"])
	return card


# ==============================================================================
# 제안 만들기. 시드, 칸, 날짜로 정해지지만 가진 물건과 유물에 맞추므로 처음 만날 때 한 번 정해 저장한다
# ==============================================================================
static func _build_offers(grid: HexGrid, state: Node, coord: Vector2i, kind: StringName, stock_day: int) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([grid.map_seed, coord.x, coord.y, stock_day, "trade"])
	var rate: float = float(state.call("get_trade_rate_pct")) / 100.0
	var pool: Array = (GIVES[kind] as Array).duplicate()
	var offers: Array[Dictionary] = []
	if kind == MERCHANT and rng.randf() < MERCHANT_RELIC_CHANCE:
		var relic: Dictionary = state.call("pick_unowned_relic", rng)
		if not relic.is_empty():
			offers.append({"give": str(relic["id"]), "count": 1, "relic": true, "done": false, "wants": _pick_wants(state, kind, "", int(RELIC_VALUES[relic["tier"]]) * rate, rng)})
	while offers.size() < OFFER_COUNT:
		var give: Array = pool.pop_at(EventChoices.pick_index(pool.map(func(entry: Array) -> String: return entry[0]), rng.randf()))
		var price: float = int(VALUES[give[0]]) * int(give[1]) * rate
		offers.append({"give": give[0], "count": give[1], "relic": false, "done": false, "wants": _pick_wants(state, kind, give[0], price, rng)})
	return offers


## 값어치가 맞는 물건 가운데 서로 다른 것을 고른다. 이미 가진 것으로 낼 수 있는 게 있으면 하나는 꼭 넣는다.
static func _pick_wants(state: Node, kind: StringName, give_id: String, price: float, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var ready: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for id: String in WANTS[kind]:
		var count: int = maxi(1, ceili(price / int(VALUES[id]) - 0.01))
		if id == give_id or count > MAX_WANT or count * int(VALUES[id]) > maxf(price * MAX_OVERPAY, price + 1.0):
			continue
		(ready if get_payable_indices(state, id).size() >= count else others).append({"id": id, "count": count})
	var wants: Array[Dictionary] = []
	if not ready.is_empty():
		wants.append(ready.pop_at(rng.randi_range(0, ready.size() - 1)))
	others.append_array(ready)
	while wants.size() < WANT_COUNT and not others.is_empty():
		wants.append(others.pop_at(rng.randi_range(0, others.size() - 1)))
	return wants


# ==============================================================================
# 배치. 시드와 날짜로 정해져 다시 불러와도 같은 곳이다
# ==============================================================================
static func _create(grid: HexGrid, kind: StringName, day: int, distances: Vector2i, born: Array[Dictionary]) -> void:
	if grid.dynamic_expansion_enabled:
		grid.expand_around(grid.player_coord, distances.y)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([grid.map_seed, day, String(kind)])
	var evac: Variant = EndingSystem.get_target_coord(grid.get_game_state(), "evac_coord") if grid.get_game_state() != null else null
	var walkable: Array[Vector2i] = grid.get_walkable_within(grid.player_coord, distances.y + 3)
	walkable.sort()
	var candidates: Array[Array] = []
	for coord: Vector2i in walkable:
		var distance: int = HexGrid.hex_distance(grid.player_coord, coord)
		var roll: float = rng.randf()
		if distance < distances.x or distance > distances.y or coord == evac or not _is_free_ground(grid, coord):
			continue
		var is_road: bool = grid.is_road_tile(coord)
		if kind == CAMP and is_road:
			continue
		candidates.append([0 if is_road or kind == CAMP else 1, roll, coord]) # 상인은 길가에 먼저 자리를 잡는다
	if candidates.is_empty():
		return
	candidates.sort()
	var coord: Vector2i = candidates[0][2]
	grid.traders[coord] = {"kind": kind, "born": day, "stock_day": -1, "visited": false, "offers": []}
	if kind == CAMP:
		grid.set_tile_campfire(coord, true) # 캠프의 불로 요리하고 물을 끓이고 따뜻하게 잔다
	grid.mark_explored(coord)
	born.append({"coord": coord, "kind": kind})


static func _is_free_ground(grid: HexGrid, coord: Vector2i) -> bool:
	return NestSystem._is_empty_ground(grid, coord) and not NestSystem.is_near_nest(grid, coord)


# ==============================================================================
# 저장
# ==============================================================================
static func export_traders(grid: HexGrid) -> Array:
	return get_coords(grid).map(func(coord: Vector2i) -> Dictionary:
		var saved: Dictionary = (grid.traders[coord] as Dictionary).duplicate(true)
		saved["kind"] = String(saved["kind"])
		saved["coord"] = [coord.x, coord.y]
		return saved
	)


## 상인이 없던 구버전 세이브는 빈 채로 시작하고, 다음 밤부터 나타난다.
static func import_traders(grid: HexGrid, raw: Variant) -> void:
	grid.traders.clear()
	if not raw is Array:
		return
	for entry: Variant in raw:
		if not entry is Dictionary or not LABELS.has(StringName(str(entry.get("kind", "")))) or not entry.get("coord", null) is Array or (entry["coord"] as Array).size() < 2:
			continue
		var coord: Vector2i = Vector2i(int(entry["coord"][0]), int(entry["coord"][1]))
		if not grid.has_tile(coord) or not grid.is_passable(coord):
			continue
		var offers: Array[Dictionary] = []
		for offer: Variant in entry.get("offers", []):
			if offer is Dictionary and offer.has("give") and offer.get("wants", null) is Array:
				var wants: Array[Dictionary] = []
				for want: Variant in offer["wants"]:
					if want is Dictionary and want.has("id"):
						var want_id: String = str(want["id"])
						if want_id == "wood_log": # 없어진 통나무 대신 나뭇가지를 받는다
							want_id = "branch"
						if wants.any(func(w: Dictionary) -> bool: return w["id"] == want_id):
							continue
						wants.append({"id": want_id, "count": maxi(1, int(want.get("count", 1)))})
				offers.append({"give": str(offer["give"]), "count": maxi(1, int(offer.get("count", 1))), "relic": bool(offer.get("relic", false)), "done": bool(offer.get("done", false)), "wants": wants})
		grid.traders[coord] = {
			"kind": StringName(str(entry["kind"])), "born": int(entry.get("born", 1)), "stock_day": int(entry.get("stock_day", -1)),
			"visited": bool(entry.get("visited", false)), "offers": offers,
		}
