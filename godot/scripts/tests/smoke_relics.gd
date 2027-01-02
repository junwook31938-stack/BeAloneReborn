extends SceneTree
## 유물 20종(2026-12-26 추가)의 효과. 유물 하나를 얻기 전과 뒤를 실제 규칙으로 비교한다.

const GameStateScript = preload("res://scripts/core/game_state.gd")
const HudScript = preload("res://scripts/ui/survival_hud.gd")
const PhraseTranslationScript = preload("res://scripts/core/phrase_translation.gd")

var _gs: Node = null


func _initialize() -> void:
	_test_texts()
	_test_attack()
	_test_combat_actions()
	_test_weapon_wear()
	_test_guilt()
	_test_survival()
	_test_checks()
	_test_map_and_trade()
	_test_save()
	_test_tiers()
	_test_relic_draft()
	_test_hud()
	print("[DONE] smoke_relics")
	quit(0)


func _fresh(ids: Array = []) -> Node:
	if _gs != null:
		_gs.free()
	_gs = GameStateScript.new()
	_gs.reset_state(false)
	while _gs.get_card_count() > 0:
		_gs.remove_card_at(0)
	for id: String in ids:
		_give(id)
	return _gs


func _give(id: String) -> void:
	assert(not (_gs.grant_relic(id) as Dictionary).is_empty(), "유물을 받지 못함: %s" % id)


func _equip(id: String) -> void:
	_gs.add_card({"id": id})
	assert(bool(_gs.equip_card_at(_gs.get_card_count() - 1).get("ok", false)), "장착 실패: %s" % id)


func _fight(enemies: Array = [{"preset": &"zombie"}], seed_value: int = 7) -> CombatSession:
	return CombatSession.new({}, enemies, _gs, seed_value)


func _power(session: CombatSession) -> int:
	return int(session.get_attack_spec(session.enemies[0])["power"])


func _test_texts() -> void:
	var seen: Dictionary = {}
	for relic: Dictionary in GameStateScript.RELIC_POOL:
		assert(not seen.has(relic["id"]) and ResourceLoader.exists("res://art/relics/%s.png" % relic["id"]), "ID 중복 또는 그림 누락: %s" % relic["id"])
		seen[relic["id"]] = true
		for part: String in ["name", "desc"]:
			var key: String = "ui.relic.%s.%s" % [relic["id"], part]
			assert(seen.size() <= 14 or GameStateScript.I18N_TABLE["ko"][key] == relic[part], "%s: 표와 한국어 원문이 다름" % key)
			for locale: String in ["en", "ja"]:
				var text: String = GameStateScript.I18N_TABLE[locale].get(key, "")
				assert(not text.is_empty() and text.length() <= 60 and not PhraseTranslationScript.has_korean(text), "%s %s 번역 확인: %s" % [locale, key, text])
	PhraseTranslationScript.install() # 상인 창과 활동 기록은 한국어 원문을 문구 표로 옮긴다
	for relic: Dictionary in GameStateScript.RELIC_POOL:
		for translation: Translation in PhraseTranslationScript._installed:
			for text: String in [relic["name"], relic["desc"], "%s 획득 (%s)" % [relic["name"], relic["desc"]]]:
				assert(not PhraseTranslationScript.has_korean(translation.translate(text)), "%s 번역 누락: %s" % [translation.locale, translation.translate(text)])
	assert(seen.size() == 36, "유물은 36종이어야 함: %d" % seen.size())
	print("[PASS] 1. 유물 36종의 그림과 세 언어")


func _test_attack() -> void:
	_fresh()
	var bare: int = _power(_fight())
	_give("boxing_gloves")
	assert(_power(_fight()) == bare + 2, "권투 장갑은 맨손 공격 +2")
	assert(int(_gs.get_relic_bonuses()["attack_bonus"]) == 2, "상태 창의 공격력에도 나와야 함")
	_equip("crowbar")
	assert(_gs.get_relic_attack_bonus() == 0, "무기를 들면 권투 장갑은 쉬어야 함")
	_give("wire_gloves")
	assert(_gs.get_relic_attack_bonus() == 2, "철사 장갑은 근접 +2")
	_fresh(["wire_gloves"])
	_equip("pistol")
	assert(_gs.get_relic_attack_bonus() == 0, "총을 쏠 때는 철사 장갑이 붙지 않아야 함")

	_fresh()
	var session: CombatSession = _fight()
	var before: Dictionary = {"power": _power(session), "hit": session.compute_hit_chance(0)["attack_power"], "dmg": session.compute_expected_damage(0)["max_dmg"]}
	_give("family_photo")
	assert(_power(session) == int(before["power"]), "체력이 넉넉하면 사진은 쉬어야 함")
	session.player["hp"] = 30
	assert(_power(session) == int(before["power"]) + 2 and session.compute_hit_chance(0)["attack_power"] == int(before["hit"]) + 2 and session.compute_expected_damage(0)["max_dmg"] == int(before["dmg"]) + 2, "전투 중 체력이 30%가 되면 바로 공격 +2, 예상치도 같아야 함")
	print("[PASS] 2. 공격 유물: 권투 장갑, 철사 장갑, 가족 사진")


func _test_combat_actions() -> void:
	_fresh(["shooting_glasses", "rigged_dice"])
	var session: CombatSession = _fight([{"preset": &"zombie", "agility": 40, "hp": 90, "max_hp": 90}])
	var ap: int = _gs.current_ap
	session.execute_action(&"focus")
	assert(session.get_focus_bonus() == 3 and _gs.current_ap == ap - 1, "사격 안경이 있으면 집중은 +3")
	session.execute_action(&"attack")
	ap = _gs.current_ap
	assert(session.has_failed_roll() and session.get_reroll_cost() == 0, "첫 다시 굴리기는 공짜")
	_gs.current_ap = 0
	assert(session.can_reroll() and int(session.execute_action(&"reroll")["ap_spent"]) == 0 and _gs.current_ap == 0, "행동력이 없어도 첫 다시 굴리기는 되어야 함")
	assert(session.get_reroll_cost() == 1 and not session.can_reroll(), "두 번째부터는 AP 1")

	var pack: Array = [{"preset": &"zombie"}, {"preset": &"zombie"}, {"preset": &"raider"}]
	_fresh()
	session = _fight(pack)
	var raw: int = session.get_enemy_attack(session.enemies[0])
	var raider: int = session.get_enemy_attack(session.enemies[2])
	assert(session.get_surround_bonus() > 0, "셋이면 포위여야 함")
	_give("rear_mirror")
	assert(session.get_surround_bonus() == 0, "후방 거울은 포위 보정을 없앰")
	_give("rot_vial")
	assert(session.get_enemy_attack(session.enemies[0]) == maxi(1, raw - 2) and session.get_enemy_attack(session.enemies[2]) == raider, "부패액은 좀비 공격만 낮춤")
	var defense: int = int(session.player["defense"])
	var agility: int = int(session.player["agility"])
	_give("steel_plate")
	session = _fight(pack)
	assert(int(session.player["defense"]) == defense + 2 and int(session.player["agility"]) == agility - 1, "철판은 방어 +2, 민첩 -1")
	for enemy: Dictionary in session.enemies:
		enemy["next_intent"] = &"strike"
	var report: Dictionary = session.execute_action(&"attack")
	var keys: Array = []
	for event: Dictionary in report["events"]:
		if event["actor"] == &"enemy":
			for mod: Dictionary in event["mods"]:
				keys.append(mod["key"])
	assert(keys.has(&"disguise") and not keys.has(&"pack"), "낮아진 공격은 썩은 냄새로 적혀야 함: %s" % [keys])
	print("[PASS] 3. 집중, 다시 굴리기, 포위, 좀비 공격, 철판")


## 반드시 맞는 싸움을 되풀이해 무기가 닳은 양을 잰다.
func _get_wear(ids: Array, hits: int) -> int:
	_fresh(ids)
	_equip("crowbar")
	var total: int = 0
	for i: int in range(hits):
		_gs._equipped_items["weapon"]["durability"] = 10
		_gs.current_ap = _gs.max_ap
		_gs.set_hp(100)
		var session: CombatSession = _fight([{"preset": &"zombie", "agility": -20, "hp": 500, "max_hp": 500}], i + 1)
		session.execute_action(&"attack")
		total += 10 - int(_gs.get_equipped_item("weapon")["durability"])
	return total


func _test_weapon_wear() -> void:
	assert(_get_wear([], 10) == 10 and _get_wear(["wire_gloves"], 10) == 20, "철사 장갑은 무기를 두 배로 닳게 함")
	var saved: int = 200 - _get_wear(["oiled_whetstone"], 200)
	assert(saved > 45 and saved < 95, "숫돌은 35%% 안팎으로 아껴야 함: %d/200" % saved)
	_fresh(["wire_gloves"])
	_equip("crowbar")
	var session: CombatSession = _fight([{"preset": &"zombie", "agility": -20, "hp": 500, "max_hp": 500}])
	session.execute_action(&"attack")
	session.execute_action(&"attack")
	var crowbar_wear: Array[Dictionary] = session.gear_wear.filter(func(row: Dictionary) -> bool: return str(row["card"]["id"]) == "crowbar") # 맞으면 방어구 줄도 생긴다
	assert(crowbar_wear.size() == 1 and int(crowbar_wear[0]["used"]) == 4, "두 번 맞히면 한 줄에 4가 적혀야 함: %s" % [session.gear_wear])

	_fresh()
	_equip("pistol")
	var noise: int = _gs.get_shot_noise("pistol")
	_give("can_silencer")
	session = _fight()
	session.execute_action(&"attack")
	assert(noise == 2 and session.gun_shots == [1], "소음기는 총소리를 1단계 줄임: %s" % [session.gun_shots])
	assert(_gs.get_shot_noise("crowbar") == 0 and _gs.get_shot_noise("pistol") >= 1, "소리는 총에만, 최소 1")
	var old_save: Dictionary = JSON.parse_string(JSON.stringify(_gs.to_save_dict()))
	for relic: Dictionary in old_save["relics"]:
		if relic["id"] == "can_silencer":
			relic["gun_noise_cut"] = 3
	_gs.from_save_dict(old_save, false)
	assert(_gs.get_shot_noise("shotgun") == 2, "예전 저장의 소음기도 1단계만 줄여야 함")
	print("[PASS] 4. 무기 닳음과 총소리")


## 싸움을 이긴 것으로 끝낸다. 반영까지 하고 결과를 돌려준다.
func _win(presets: Array) -> Dictionary:
	_gs.set_stress(50)
	var session: CombatSession = _fight(presets.map(func(id: StringName) -> Dictionary: return {"preset": id, "agility": -20, "hp": 1, "max_hp": 1, "defense": 0}))
	for i: int in range(20):
		if session.is_finished():
			break
		_gs.current_ap = _gs.max_ap
		for enemy: Dictionary in session.enemies: # 맞아서 떨어지는 정신력이 섞이지 않게 한다
			enemy["stress_on_hit"] = 0
			enemy["attack"] = -50
		session.execute_action(&"attack")
	assert(session.outcome == &"victory", "이겨야 함: %s" % [presets])
	assert(bool(session.apply_to_game_state(_gs)["ok"]), "결과가 반영되어야 함")
	return session.get_result()


func _test_guilt() -> void:
	for row: Array in [[[&"raider"], 6, 1], [[&"scavenger", &"zombie"], 6, 1], [[&"raider", &"scavenger"], 9, 2], [[&"zombie"], 0, 0], [[&"feral_dog"], 0, 0], [[&"armored_stalker"], 0, 0]]:
		_fresh()
		var result: Dictionary = _win(row[0])
		assert(int(result["guilt"].get("sanity", 0)) == row[1] and int(result["guilt"].get("people", 0)) == row[2], "%s의 죄책감이 다름: %s" % [row[0], result["guilt"]])
		assert(_gs.stress == 50 + int(result["vital_deltas"]["stress"]) and int(result["vital_deltas"]["stress"]) >= row[1], "죄책감이 정신력에 반영되어야 함: %d" % _gs.stress)
		assert(_gs.is_trait_discovered("guilt") == (row[2] > 0), "사람을 이겼을 때만 도감이 열려야 함")
	assert(_gs.get_guilt(4) == 15 and _gs.get_guilt(9) == 15 and _gs.get_guilt(0) == 0, "떼를 이겨도 15까지만")
	var fled: CombatSession = _fight([{"preset": &"raider", "hp": 0, "alive": false}, {"preset": &"raider"}])
	fled.outcome = &"fled"
	fled._evaluate_end_state()
	assert((fled.get_result()["guilt"] as Dictionary).is_empty(), "도망치면 죄책감은 없음")
	_gs.set_dev_options(true, {"guilt_sanity": 0.0})
	assert((_win([&"raider"])["guilt"] as Dictionary).is_empty(), "관리자 화면에서 끄면 죄책감 안내도 없어야 함")
	_gs.set_dev_options(false, {})
	_give("prayer_beads")
	assert(_gs.get_guilt(1) == 3, "묵주는 죄책감을 절반으로")
	_fresh(["raider_mask"])
	assert(_win([&"raider"])["guilt"] == {"people": 1, "sanity": 0}, "가면은 죄책감을 없앰")
	_give("prayer_beads")
	assert(_gs.get_guilt(2) == 0, "겹쳐도 0 아래로 가면 안 됨")
	for row: Array in [["chocolate", -10], ["playing_cards", -6]]: # 가면의 대가
		assert(int(ForagingSystem.get_adjusted_delta({"id": row[0]}, ForagingSystem.get_card_effect({"id": row[0]}), _gs)["stress"]) == row[1], "가면은 기호품의 회복을 4 줄임: %s" % row[0])
	_give("pocket_watch")
	assert(int(ForagingSystem.get_adjusted_delta({"id": "chocolate"}, ForagingSystem.get_card_effect({"id": "chocolate"}), _gs)["stress"]) == -14, "회중시계와 가면은 서로 지워야 함")
	print("[PASS] 5-1. 죄책감과 유물")


func _test_survival() -> void:
	_fresh(["gas_mask"])
	_gs.modify_infection(10)
	assert(_gs.infection == 8, "방독면은 감염 10을 8로: %d" % _gs.infection)
	_gs.modify_infection(1)
	_gs.modify_infection(-4)
	assert(_gs.infection == 5, "최소 1은 오르고, 치료는 그대로")

	_fresh(["rot_vial"])
	assert(int(_gs.get_night_infection_gain()) == 2, "부패액은 밤마다 +2")
	_gs.advance_day(false)
	assert(_gs.infection == 2, "밤을 넘기면 실제로 올라야 함")
	_gs.set_infection(28)
	_gs.advance_day(false)
	_gs.advance_day(false)
	assert(_gs.infection == 29, "부패액만으로는 29에서 멈춰야 함: %d" % _gs.infection)
	_gs.set_infection(40)
	assert(_gs.get_night_infection_gain() == GameStateScript.DAILY_INFECTION_GROWTH, "진행 단계에서는 원래 증가량만")
	_gs.infection_suppressed_days = 2
	assert(_gs.get_night_infection_gain() == 0, "억제 중에는 오르지 않아야 함")

	_fresh(["tin_lunchbox", "water_straw"])
	_gs.hunger = 10
	_gs.thirst = 10
	_gs.set_hp(50)
	_gs.add_card({"id": "canned_food"})
	var plain: int = int((ForagingSystem.get_card_effect({"id": "canned_food"})["delta"] as Dictionary)["hunger"])
	var foraging: ForagingSystem = ForagingSystem.new(null, _gs, 1)
	foraging.use_card_at(0, _gs)
	assert(_gs.hunger == 10 + plain + 5, "도시락은 음식 허기 +5: %d" % _gs.hunger)
	while _gs.get_card_count() > 0:
		_gs.remove_card_at(0)
	var hp: int = _gs.hp
	for i: int in range(20):
		_gs.add_card({"id": "polluted_water"})
		_gs.thirst = 10
		foraging.use_card_at(_gs.get_card_count() - 1, _gs)
	assert(_gs.hp == hp and _gs.infection == 0 and _gs.thirst > 10 and not _gs.has_food_poisoning(), "정수 빨대가 있으면 오염된 물에 탈이 없어야 함: 체력 %d>%d 감염 %d 갈증 %d" % [hp, _gs.hp, _gs.infection, _gs.thirst])

	assert(ForagingSystem.get_turn_traces_decay(_gs) == 2, "기본 흔적 감소는 2")
	_give("pine_broom")
	assert(ForagingSystem.get_turn_traces_decay(_gs) == 3, "빗자루는 +1")
	var ap: Array = [_gs.current_ap, _gs.max_ap]
	_give("tool_belt")
	assert(_gs.max_ap == ap[1] + 1 and _gs.current_ap == ap[0] + 1 and ForagingSystem.get_turn_traces_decay(_gs) == 2, "공구 벨트는 AP +1, 흔적 -1")
	assert(_gs.get_overtime_block_reason() == &"overtime_tool_belt" and not bool(_gs.use_overtime()["ok"]), "공구 벨트를 차면 무리하기 불가")
	print("[PASS] 5. 감염, 음식, 물, 흔적, 행동력")


func _test_checks() -> void:
	_fresh()
	var options: Dictionary = {"stat": "strength", "dc": 9, "forced_die": 3, "bonus_items": {}}
	var base: int = int(DiceCombat.new().roll_check(&"event", options, _gs)["total"])
	_give("joker_card")
	_give("access_card")
	assert(int(DiceCombat.new().roll_check(&"event", options, _gs)["total"]) == base, "보통 판정에는 붙지 않아야 함")
	var offer: Dictionary = {"check_options": options, "choices": {&"gamble": {"dc": 11}, &"risky": {}}}
	var gamble: Dictionary = DiceCombat.new().roll_check(&"event", EventChoices.get_check_options(offer, &"gamble"), _gs)
	assert(int(gamble["total"]) == base + 2 and int(gamble["breakdown"]["relic_bonus"]) == 2 and str(gamble["summary_line"]).contains("유물 2"), "조커는 도박 판정 +2")
	PhraseTranslationScript.install()
	for translation: Translation in PhraseTranslationScript._installed:
		assert(not PhraseTranslationScript.has_korean(translation.translate(gamble["summary_line"])), "판정 기록 번역: %s" % translation.translate(gamble["summary_line"]))
	assert(EventChoices.get_check_options(offer, &"risky").get("relic_check", "") == "", "도박이 아닌 선택지는 그대로")
	options["relic_check"] = "deep_search_check"
	assert(int(DiceCombat.new().roll_check(&"event", options, _gs)["total"]) == base + 2, "출입증은 심층 수색 +2")
	options.erase("relic_check")
	_gs.set_hp(30) # 출혈은 근력도 깎으므로 같은 체력에서 비교한다
	base = int(DiceCombat.new().roll_check(&"event", options, _gs)["total"])
	_give("family_photo")
	assert(int(DiceCombat.new().roll_check(&"event", options, _gs)["total"]) == base + 2, "사진은 체력 30% 이하에서 모든 판정 +2")
	print("[PASS] 6. 판정 유물: 조커, 출입증, 가족 사진")


func _test_map_and_trade() -> void:
	_fresh(["trekking_pole"])
	var grid: HexGrid = HexGrid.new(_gs)
	grid.dynamic_expansion_enabled = false
	for q: int in range(-3, 4):
		grid.set_tile(Vector2i(q, 0), &"plain")
	grid.set_player_coord(Vector2i.ZERO, true)
	var ap: int = _gs.current_ap
	assert(grid.try_move_to(Vector2i(1, 0), _gs) and _gs.current_ap == ap, "하루 첫 이동은 AP 1을 돌려받아야 함: %d" % _gs.current_ap)
	assert(grid.try_move_to(Vector2i(2, 0), _gs) and _gs.current_ap < ap, "두 번째 이동은 AP가 들어야 함")
	_gs.advance_day(false)
	for i: int in range(11): # 겹치지 않는 물건 11가지 = 11칸
		_gs.add_card({"id": "plank_%d" % i}, true)
	_gs.current_ap = ap
	assert(_gs.get_slot_count() > 10 and _gs.refund_light_move() == 0, "가방이 10칸을 넘으면 돌려받지 못함")

	_fresh(["dealer_ledger"])
	var rate: int = _gs.get_trade_rate_pct()
	for id: String in ["dog_tag", "wool_scarf"]:
		_give(id)
	assert(rate == 100 and _gs.get_trade_rate_pct() == 95, "유물 3개면 5% 싸져야 함")
	for relic: Dictionary in GameStateScript.RELIC_POOL:
		_gs.grant_relic(relic["id"])
	assert(_gs.get_trade_rate_pct() == 70, "할인은 30%까지")
	print("[PASS] 7. 등산 스틱과 고물상 장부")


func _test_save() -> void:
	_fresh(["tool_belt", "trekking_pole"])
	_gs.light_move_day = 1
	var data: Dictionary = JSON.parse_string(JSON.stringify(_gs.to_save_dict()))
	var copy: Node = GameStateScript.new()
	copy.from_save_dict(data, false)
	assert(copy.max_ap == _gs.max_ap and copy.light_move_day == 1 and copy.get_relic_effect("traces_decay") == -1, "행동력은 다시 불러와도 한 번만 올라야 함")
	data.erase("light_move_day")
	copy.from_save_dict(data, false)
	assert(copy.light_move_day == 0, "예전 저장도 열려야 함")
	copy.reset_state(false)
	assert(copy.max_ap == GameStateScript.DEFAULT_MAX_AP and copy.light_move_day == 0, "새 게임은 원래 행동력으로 시작해야 함")
	copy.free()
	print("[PASS] 8. 저장과 새 게임")


func _test_tiers() -> void:
	_fresh()
	var counts: Dictionary = {}
	for relic: Dictionary in GameStateScript.RELIC_POOL:
		assert(GameStateScript.RELIC_TIERS.has(relic["tier"]), "등급 누락: %s" % relic["id"])
	for tier: StringName in GameStateScript.RELIC_TIERS:
		counts[tier] = 0
		for locale: String in ["ko", "en", "ja"]:
			assert(GameStateScript.I18N_TABLE[locale].has("ui.relic.tier.%s" % tier), "%s 등급 이름 누락" % locale)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in range(4000):
		counts[_gs.pick_unowned_relic(rng)["tier"]] += 1
		assert(_gs.pick_unowned_relic(rng, &"rare")["tier"] != &"common", "희귀 이상을 부탁하면 일반이 나오면 안 됨")
	assert(absi(int(counts[&"common"]) - 2612) < 150 and absi(int(counts[&"rare"]) - 1224) < 150 and absi(int(counts[&"legendary"]) - 163) < 60, "등급 비중이 다름: %s" % counts)
	assert(ForagingSystem.BASE_MAP_EVENTS[&"golden_chest"]["choices"][&"safe"]["relic_tier"] == &"rare", "황금 상자는 희귀 이상을 줘야 함")
	for relic: Dictionary in GameStateScript.RELIC_POOL: # 부탁한 등급이 떨어지면 남은 것을, 다 가지면 빈 값을 준다
		if relic["tier"] != &"common":
			_give(relic["id"])
	assert(_gs.pick_unowned_relic(rng, &"rare")["tier"] == &"common", "희귀가 떨어지면 남은 것을 줘야 함")
	for relic: Dictionary in GameStateScript.RELIC_POOL:
		_gs.grant_relic(relic["id"])
	assert(_gs.pick_unowned_relic(rng).is_empty(), "다 가졌으면 빈 값")
	var data: Dictionary = JSON.parse_string(JSON.stringify(_gs.to_save_dict()))
	for saved: Dictionary in data["relics"]:
		saved.erase("tier")
	_gs.from_save_dict(data, false)
	assert(GameStateScript.get_relic_tier(_gs.get_relics()[0]["id"]) != &"", "등급이 없는 예전 저장도 등급을 알아야 함")
	for difficulty: StringName in [&"easy", &"normal", &"hardcore"]: # 드문 조합도 빠지지 않게 등급마다 직접 값을 매겨 본다
		_fresh()
		_gs.set_difficulty(difficulty)
		for relic: Dictionary in GameStateScript.RELIC_POOL:
			var price: float = int(TradeSystem.RELIC_VALUES[relic["tier"]]) * _gs.get_trade_rate_pct() / 100.0
			assert(TradeSystem._pick_wants(_gs, TradeSystem.MERCHANT, "", price, rng).size() == TradeSystem.WANT_COUNT, "%s에서 %s 값으로 낼 물건이 셋은 있어야 함" % [difficulty, relic["id"]])
	print("[PASS] 9. 등급별 확률과 황금 상자")


func _test_hud() -> void:
	_fresh(["magnet_dish", "gas_mask", "tool_belt"])
	_equip("crowbar")
	_gs._equipped_items["weapon"]["durability"] = 3
	var hud = HudScript.new()
	hud.auto_bind_sibling_map_view = false
	hud.set_game_state(_gs)
	hud._build_ui()
	assert(str(hud._get_maintenance_description(&"first_aid")).ends_with("장비 내구도 +1") and not str(hud._get_maintenance_description(&"salvage")).contains(" · "), "자석 접시는 다른 정비 설명에 붙어야 함")
	hud._pending_loot_offer = {"source": "전리품", "cards": [], "has_maintenance": true}
	hud._selected_maintenance_index = 1
	var picked: StringName = hud._apply_selected_maintenance()
	assert(picked != &"" and int(_gs.get_equipped_item("weapon")["durability"]) == 4, "정비 %s를 골라도 무기가 1 고쳐져야 함" % picked)
	for id: Dictionary in GameStateScript.RELIC_POOL:
		_gs.grant_relic(id["id"])
	assert(hud.open_backpack_modal(hud.BACKPACK_TAB_RELIQUARY) and hud._backpack_reliquary_list_vbox.get_child_count() == 37, "유물함에 36종이 모두 나와야 함")
	hud.free()
	_gs.free()
	_gs = null
	print("[PASS] 10. 자석 접시와 유물함")


func _test_relic_draft() -> void:
	_fresh()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var draft: Array = _gs.roll_relic_draft(3, "", rng)
	assert(draft.size() == 3, "유물 드래프트는 기본 3장이어야 함")
	var seen: Dictionary = {}
	for relic: Dictionary in draft:
		var rid: String = str(relic["id"])
		assert(not seen.has(rid) and not _gs.has_relic(rid), "드래프트는 미보유 유물에서 중복 없이 뽑아야 함: %s" % rid)
		seen[rid] = true
	for _i: int in range(50):
		var rare_draft: Array = _gs.roll_relic_draft(3, "rare", rng)
		assert(rare_draft.size() == 3, "희귀 이상 유물이 충분하면 3장이어야 함")
		var rare_seen: Dictionary = {}
		for relic: Dictionary in rare_draft:
			var rid: String = str(relic["id"])
			assert(GameStateScript.get_relic_tier(rid) != &"common" and not rare_seen.has(rid), "황금 상자 드래프트는 희귀 이상만 중복 없이 뽑아야 함: %s" % rid)
			rare_seen[rid] = true
	# 희귀 이상을 모두 보유하면 rare 필터는 빈 배열
	for relic: Dictionary in GameStateScript.RELIC_POOL:
		if relic["tier"] != &"common":
			_give(relic["id"])
	assert(_gs.roll_relic_draft(3, "rare", rng).is_empty(), "희귀 이상이 없으면 rare 드래프트는 빈 배열이어야 함")
	# 미보유 2장만 남김 -> 2장 반환
	var unowned_now: Array = GameStateScript.RELIC_POOL.filter(func(r: Dictionary) -> bool: return not _gs.has_relic(str(r["id"])))
	for i: int in range(unowned_now.size() - 2):
		_give(str(unowned_now[i]["id"]))
	var short_draft: Array = _gs.roll_relic_draft(3, "", rng)
	assert(short_draft.size() == 2 and short_draft[0]["id"] != short_draft[1]["id"], "미보유가 3장 미만이면 남은 수만큼 반환해야 함")
	# 모두 보유 -> 0장 빈 배열
	for relic: Dictionary in short_draft:
		_give(str(relic["id"]))
	assert(_gs.roll_relic_draft(3, "", rng).is_empty(), "미보유가 0장이면 빈 배열이어야 함")
	print("[PASS] 11. 유물 3택 드래프트(중복 없음, rare 필터, 미만/0장 방어)")
