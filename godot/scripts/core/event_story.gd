class_name EventStory
extends RefCounted
## 이벤트의 선택을 기억했다가 며칠 뒤 다른 이벤트로 잇는다. 이어지는 이벤트도 맵 이벤트라서 화면, 판정, 보상 규칙을 그대로 쓴다.
## 진행 상황은 GameState.event_story에 저장한다: {"threads": [{"next", "day", "coord"}], "seen": [한 번 이어진 이벤트]}
##
## 새 이야기를 잇는 방법: EVENTS에 이어질 이벤트를 더하고, LINKS에 어떤 선택이 그 이벤트를 부르는지 적고, event_phrases.gd에 영어·일본어를 더한다.
##   EVENTS의 형식은 EventPack.EVENTS와 같고, weight는 0이라 뽑기에는 나오지 않는다. 더 적는 것은 아래 셋이다.
##     "memo": 기다리는 동안 결과 창과 날짜 창에 나오는 글,
##     "place": true면 근처 칸에 표시가 생겨 직접 찾아간다. 없으면 걷는 도중에 만난다,
##     "art_from": 전용 그림이 없을 때 이 이벤트의 삽화와 미니어처를 쓴다.
##   LINKS = {이벤트: {선택지: {"ok" 또는 "fail": [이어질 이벤트, 가장 빠른 날, 가장 늦은 날]}}}. 판정이 없는 선택지는 언제나 ok다.
##   선택지에 "companion": "<id>"를 적으면 그 동료가 합류한다(CompanionSystem.KINDS). 이미 함께 있거나 자리가 없으면 선택지가 나오지 않는다.
##   선택지에 "trust": 1을 적으면 생존자 무리의 신뢰도가 오른다. 판정이 있으면 성공했을 때만 오른다.

const PLACE_DISTANCE: Vector2i = Vector2i(3, 6)
const PLACE_ATTEMPTS: int = 6

const LINKS: Dictionary = {
	# 다친 사람: 도왔으면 은인으로, 짐을 뺏었으면 원수로 다시 만난다. 지나쳤으면 남긴 자리를 본다
	&"wounded_stranger": {
		&"risky": {"ok": [&"stranger_return", 3, 5]},
		&"bandage": {"ok": [&"stranger_return", 3, 4]},
		&"rob": {"ok": [&"stranger_revenge", 3, 5]},
		&"safe": {"ok": [&"stranger_trace", 2, 4]},
	},
	&"stranger_return": {&"map": {"ok": [&"stranger_hideout", 0, 0]}},
	# 굶주린 개: 마음을 얻으면 따라오고, 옛집으로 데려간다
	&"stray_dog": {&"risky": {"ok": [&"dog_friend", 2, 4]}, &"feed": {"ok": [&"dog_friend", 2, 3]}},
	&"dog_friend": {&"risky": {"ok": [&"dog_home", 1, 2]}, &"feed": {"ok": [&"dog_home", 1, 2]}, &"adopt": {"ok": [&"dog_home", 1, 2]}, &"safe": {"ok": [&"dog_gift", 3, 5]}},
	# 주인 없는 배낭: 뒤지면 주인이 찾아오고, 편지를 읽으면 적힌 집이 보인다
	&"lost_backpack": {&"risky": {"ok": [&"backpack_owner", 3, 5]}, &"letter": {"ok": [&"letter_house", 0, 0]}},
	&"letter_house": {&"leave": {"ok": [&"letter_sender", 3, 5]}},
	# 약탈자: 물건을 집어 오면 쫓기고, 엿들으면 접선 장소를 안다
	&"raider_stash": {&"risky": {"ok": [&"raider_hunt", 2, 4]}, &"listen": {"ok": [&"raider_meeting", 1, 2]}},
	&"raider_meeting": {&"risky": {"ok": [&"raider_hunt", 3, 5]}},
	# 조종사: 무전에 답하거나 무전선을 이으면 위치를 알리고, 구해 주면 보급으로 갚는다. 두고 갔어도 다시 만났을 때 도울 수 있다
	&"radio_clue": {&"risky": {"ok": [&"pilot_signal", 2, 4]}, &"repair": {"ok": [&"pilot_signal", 2, 4]}},
	&"crashed_helicopter": {&"radio": {"ok": [&"pilot_signal", 1, 3]}},
	&"pilot_signal": {
		&"risky": {"ok": [&"pilot_drop", 4, 6]},
		&"treat": {"ok": [&"pilot_drop", 3, 5]},
		&"safe": {"ok": [&"pilot_left", 2, 4]},
	},
	&"pilot_left": {&"treat": {"ok": [&"pilot_drop", 3, 5]}},
	# 도와 달라는 목소리: 구했으면 인사를 받고, 못 들은 척했으면 그 자리를 다시 지난다
	&"cry_for_help": {
		&"risky": {"ok": [&"rescued_family", 3, 5]},
		&"smoke": {"ok": [&"rescued_family", 3, 5]},
		&"safe": {"ok": [&"silent_voice", 2, 4]},
	},
}

const RAIDER_FAIL: Dictionary = {"keep": [], "hp": -4, "enemy": &"raider", "enemy_label": "약탈자"}

const EVENTS: Dictionary = {
	&"stranger_return": {
		"title": "다시 만난 사람", "weight": 0, "threat": &"low", "art_from": &"wounded_stranger",
		"art_path": "res://assets/events/vignette_survivor_group.png",
		"memo": "도와준 사람이 기운을 차리면 찾아오겠다고 했습니다.",
		"description": "며칠 전 도와준 사람이 이제는 멀쩡히 걸어옵니다. 그때 일을 잊지 않았다며 웃습니다.",
		"check": {"stat": "investigation", "dc": 6, "items": {"torch": 1, "crowbar": 2}, "fail": {"keep": [0], "stress": 3}},
		"choices": {
			&"risky": {"label": "함께 근처를 뒤진다", "check": true, "effect": {"stress": -6, "hunger": -2}, "reward": {"cards": ["canned_food"], "pool": ["ammo_box", "medkit", "rope"]}, "relic": 0.15},
			&"map": {"label": "숨겨 둔 은신처를 묻는다", "effect": {"stress": -4}},
			&"join": {"label": "먹을 것을 나누며 무리에 소개받는다", "items": {"canned_food": 1}, "swap_cost": true, "effect": {"stress": -12}, "trust": 1},
			&"safe": {"label": "무사해서 다행이라고 전한다", "effect": {"stress": -8}},
		},
	},
	&"stranger_hideout": {
		"title": "그 사람의 은신처", "weight": 0, "threat": &"low", "place": true, "art_from": &"guard_post",
		"art_path": "res://assets/events/vignette_supply_cache_chest.png",
		"memo": "고마워하던 사람이 은신처의 위치를 알려 주었습니다.",
		"description": "들은 대로 넝쿨 뒤에 낮은 문이 있습니다. 안에는 꼼꼼히 모아 둔 짐이 쌓여 있습니다.",
		"check": {"stat": "finesse", "dc": 5, "items": {"lockpick": 2, "knife": 1}, "fail": {"keep": [0], "hp": -3}},
		"choices": {
			&"risky": {"label": "잠긴 궤짝까지 연다", "check": true, "effect": {"hunger": -2}, "reward": {"cards": ["ration_pack", "bandage"], "pool": ["pistol", "medkit", "ammo_box"]}, "relic": 0.30},
			&"rest": {"label": "문을 닫고 푹 쉰다", "effect": {"ap": -1, "hp": 12, "stress": -16}},
			&"travel": {"label": "돌아온 그 사람과 함께 떠난다", "items": {"canned_food": 1}, "swap_cost": true, "companion": "stranger", "notes": ["동료 합류", "이틀마다 식량 1개"]},
			&"safe": {"label": "꼭 필요한 것만 가져간다", "reward": {"cards": ["canned_food", "water_bottle"]}},
		},
	},
	&"stranger_revenge": {
		"title": "뒤를 밟은 사람", "weight": 0, "threat": &"high", "art_from": &"wounded_stranger",
		"art_path": "res://assets/events/vignette_roadblock_barricade.png",
		"memo": "짐을 빼앗긴 사람의 눈빛이 자꾸 떠오릅니다.",
		"description": "짐을 빼앗긴 그 사람이 길을 막아섭니다. 이번에는 혼자가 아닙니다.",
		"check": {"stat": "willpower", "dc": 6, "items": {"pistol": 2, "chocolate": 1}, "fail": RAIDER_FAIL},
		"choices": {
			&"risky": {"label": "눈을 피하지 않고 맞선다", "check": true, "reward": {"cards": [], "pool": ["ammo_box", "knife", "bandage"]}, "relic": 0.10},
			&"return": {"label": "먹을 것을 돌려주고 사과한다", "items": {"canned_food": 1}, "swap_cost": true, "effect": {"stress": -14}},
			&"safe": {"label": "뒤돌아 힘껏 달아난다", "forced": true, "effect": {"hp": -6, "hunger": -6, "thirst": -6}},
		},
	},
	&"dog_friend": {
		"title": "따라오는 개", "weight": 0, "threat": &"low", "art_from": &"stray_dog",
		"art_path": "res://assets/events/vignette_animal_hunting_trail.png",
		"memo": "그 개가 멀찍이서 이쪽을 따라오고 있습니다.",
		"description": "며칠 전 그 개가 꼬리를 흔들며 다가옵니다. 옷자락을 물고 어딘가로 끌고 가려 합니다.",
		"check": {"stat": "agility", "dc": 5, "items": {"dried_meat": 1, "rope": 1}, "fail": {"keep": [0], "hp": -3, "stress": 2}},
		"choices": {
			&"risky": {"label": "개가 이끄는 대로 뛰어간다", "check": true, "effect": {"stress": -10, "hunger": -3}, "reward": {"cards": ["dried_meat"], "pool": ["hide", "rope", "cloth"]}, "relic": 0.08},
			&"feed": {"label": "먹을 것을 나누고 함께 걷는다", "items": {"canned_food": 1}, "swap_cost": true, "effect": {"stress": -26}},
			&"adopt": {"label": "곁에 두고 함께 다닌다", "items": {"canned_food": 1}, "swap_cost": true, "companion": "dog", "notes": ["개가 합류", "사흘마다 식량 1개"]},
			&"safe": {"label": "머리를 쓰다듬고 보내 준다", "effect": {"stress": -10}},
		},
	},
	&"dog_home": {
		"title": "개가 지키던 집", "weight": 0, "threat": &"low", "place": true, "art_from": &"stray_dog",
		"art_path": "res://assets/events/vignette_abandoned_campsite.png",
		"memo": "개가 아직 보여 줄 곳이 남은 듯 자꾸 한쪽을 보며 짖습니다.",
		"description": "개가 무너진 집 앞에 앉아 이쪽을 기다립니다. 문 안쪽에 주인이 남긴 물건이 그대로 있습니다.",
		"check": {"stat": "strength", "dc": 6, "items": {"crowbar": 3, "axe": 2}, "fail": {"keep": [0], "hp": -6}},
		"choices": {
			&"risky": {"label": "무너진 들보를 들어 올린다", "check": true, "effect": {"hp": -3, "hunger": -3}, "reward": {"cards": ["canned_food", "matches"], "pool": ["winter_coat", "medkit", "hunting_rifle"]}, "relic": 0.35},
			&"bury": {"label": "주인을 묻어 주고 곁을 지킨다", "effect": {"ap": -1, "stress": -30}, "relic": 0.20},
			&"safe": {"label": "문가의 물건만 챙긴다", "reward": {"cards": ["cloth", "canned_food"]}},
		},
	},
	&"backpack_owner": {
		"title": "배낭의 주인", "weight": 0, "threat": &"medium", "art_from": &"lost_backpack",
		"art_path": "res://assets/events/vignette_survivor_group.png",
		"memo": "배낭 안쪽에 이름이 적혀 있었습니다. 주인이 찾고 있을지도 모릅니다.",
		"description": "한 사람이 이쪽의 짐을 뚫어지게 봅니다. 자기 배낭에 있던 것이라며 목소리를 높입니다.",
		"check": {"stat": "willpower", "dc": 6, "items": {"chocolate": 2}, "fail": RAIDER_FAIL},
		"choices": {
			&"risky": {"label": "주운 사정을 차분히 설명한다", "check": true, "reward": {"cards": [], "pool": ["flint", "lockpick", "canned_food"]}, "relic": 0.12},
			&"return": {"label": "비슷한 것으로 갚는다", "items": {"cloth": 1}, "effect": {"stress": -12}, "reward": {"cards": ["water_bottle"]}},
			&"safe": {"label": "모른 척 서둘러 떠난다", "effect": {"stress": 8, "traces": 1}},
		},
	},
	&"letter_house": {
		"title": "편지에 적힌 집", "weight": 0, "threat": &"low", "place": true, "art_from": &"old_chapel",
		"art_path": "res://assets/events/vignette_abandoned_campsite.png",
		"memo": "편지에 집으로 가는 길이 그려져 있었습니다.",
		"description": "편지의 그림과 똑같은 집입니다. 식탁에는 두 사람 몫의 그릇이 놓여 있습니다.",
		"check": {"stat": "investigation", "dc": 6, "items": {"torch": 2, "crowbar": 1}, "fail": {"keep": [0], "stress": 5}},
		"choices": {
			&"risky": {"label": "마룻바닥 밑을 뒤진다", "check": true, "effect": {"stress": 6, "hunger": -2}, "reward": {"cards": ["canned_food"], "pool": ["medkit", "pistol", "ration_pack"]}, "relic": 0.25},
			&"leave": {"label": "편지를 식탁에 두고 나온다", "effect": {"stress": -12}},
			&"safe": {"label": "잠시 앉아 쉰다", "effect": {"stress": -6}},
		},
	},
	&"letter_sender": {
		"title": "편지를 기다리던 사람", "weight": 0, "threat": &"low", "art_from": &"lost_backpack",
		"art_path": "res://assets/events/vignette_survivor_group.png",
		"memo": "식탁에 둔 편지를 누군가 읽게 될지도 모릅니다.",
		"description": "낯선 사람이 접힌 편지를 들고 서 있습니다. 읽게 해 줘서 고맙다며 눈가를 닦습니다.",
		"check": {"stat": "willpower", "dc": 5, "items": {"chocolate": 2}, "fail": {"keep": [0], "stress": 6}},
		"choices": {
			&"risky": {"label": "긴 이야기를 끝까지 들어 준다", "check": true, "effect": {"stress": -10, "thirst": -3}, "reward": {"cards": ["ration_pack"], "pool": ["medkit", "winter_coat", "antibiotics"]}, "relic": 0.40},
			&"guide": {"label": "생존자 무리가 있는 곳을 알려 준다", "effect": {"ap": -1, "stress": -10}, "trust": 1},
			&"travel": {"label": "함께 떠나자고 한다", "effect": {"ap": -1, "thirst": -3}, "companion": "sender", "notes": ["동료 합류", "이틀마다 식량 1개"]},
			&"safe": {"label": "고개를 숙여 인사한다", "effect": {"stress": -10}, "reward": {"cards": ["water_bottle"]}},
		},
	},
	&"raider_meeting": {
		"title": "약탈자들의 접선 장소", "weight": 0, "threat": &"high", "place": true, "art_from": &"raider_stash",
		"art_path": "res://assets/events/vignette_roadblock_barricade.png",
		"memo": "엿들은 대로라면 약탈자들이 곧 물건을 주고받습니다.",
		"description": "엿들은 그 자리입니다. 짐을 내려놓은 두 무리가 서로를 노려보고 있습니다.",
		"check": {"stat": "agility", "dc": 7, "items": {"smoke_bomb": 3, "knife": 1}, "fail": RAIDER_FAIL},
		"choices": {
			&"risky": {"label": "다투는 틈에 짐을 빼낸다", "check": true, "effect": {"stress": 6, "noise": 1}, "reward": {"cards": ["ammo_box", "medkit"], "pool": ["pistol", "shotgun", "ration_pack"]}, "relic": 0.30},
			&"stone": {"label": "돌을 던져 싸움을 붙인다", "items": {"stone": 1}, "effect": {"noise": 4}, "reward": {"cards": ["ammo_box"], "pool": ["knife", "bandage", "canned_food"]}, "relic": 0.12, "approach": 0.40},
			&"safe": {"label": "들키기 전에 돌아간다"},
		},
	},
	&"raider_hunt": {
		"title": "쫓아온 약탈자들", "weight": 0, "threat": &"high", "art_from": &"checkpoint",
		"art_path": "res://assets/events/vignette_roadblock_barricade.png",
		"memo": "약탈자들이 사라진 물건을 찾아다니고 있습니다.",
		"description": "약탈자들이 길목마다 짐을 뒤지고 있습니다. 잃어버린 물건의 생김새를 외치고 있습니다.",
		"check": {"stat": "agility", "dc": 6, "items": {"smoke_bomb": 3}, "fail": RAIDER_FAIL},
		"choices": {
			&"risky": {"label": "그늘을 골라 빠져나간다", "check": true, "reward": {"cards": [], "pool": ["ammo_box", "matches", "knife"]}, "relic": 0.10},
			&"bribe": {"label": "훔친 것을 두고 물러난다", "items": {"ammo_box": 1}, "effect": {"stress": -4}},
			&"safe": {"label": "하루 거리를 돌아서 간다", "forced": true, "effect": {"hunger": -9, "thirst": -9}},
		},
	},
	&"pilot_signal": {
		"title": "조종사의 신호", "weight": 0, "threat": &"medium", "place": true, "art_from": &"quarantine_crate",
		"art_path": "res://assets/events/vignette_airdrop_relief_crate.png",
		"memo": "무전으로 들은 조종사가 며칠 안에 이 근처로 날아온다고 했습니다.",
		"description": "낙하산 줄에 감긴 조종사가 나무에 매달려 있습니다. 무전에서 듣던 바로 그 목소리입니다.",
		"check": {"stat": "strength", "dc": 6, "items": {"rope": 3, "knife": 2, "axe": 1}, "fail": {"keep": [0], "hp": -7, "noise": 2}},
		"choices": {
			&"risky": {"label": "나무에 올라 끌어내린다", "check": true, "effect": {"hp": -4, "stress": -8}, "reward": {"cards": ["cloth"], "pool": ["signal_flare", "ammo_box", "flashlight"]}, "relic": 0.12},
			&"treat": {"label": "줄을 끊고 상처를 치료한다", "items": {"bandage": 1}, "needs": {"knife": 1}, "effect": {"stress": -14}, "reward": {"cards": ["signal_flare"]}},
			&"travel": {"label": "상처를 감아 주고 함께 간다", "items": {"bandage": 1}, "companion": "pilot", "notes": ["동료 합류", "이틀마다 식량 1개"]},
			&"safe": {"label": "늘어진 천만 걷어 간다", "reward": {"cards": ["cloth", "rope"]}},
		},
	},
	&"pilot_drop": {
		"title": "약속한 보급", "weight": 0, "threat": &"medium", "place": true, "art_from": &"quarantine_crate",
		"art_path": "res://assets/events/vignette_airdrop_relief_crate.png",
		"memo": "구해 준 조종사가 꼭 갚겠다며 하늘을 가리켰습니다.",
		"description": "멀리서 엔진 소리가 멎고, 낙하산 하나가 내려와 있습니다. 상자에 손으로 쓴 감사 인사가 붙어 있습니다.",
		"check": {"stat": "strength", "dc": 6, "items": {"crowbar": 3, "axe": 2}, "fail": {"keep": [0, 1], "hp": -4, "noise": 2}},
		"choices": {
			&"risky": {"label": "그 자리에서 모두 뜯어낸다", "check": true, "effect": {"hunger": -3, "noise": 3}, "reward": {"cards": ["medkit", "ration_pack", "ammo_box"], "pool": ["hunting_rifle", "winter_coat", "bulletproof_vest"]}, "relic": 0.45, "approach": 0.40},
			&"safe": {"label": "겉에 묶인 것만 조용히 챙긴다", "reward": {"cards": ["ration_pack", "medkit"]}},
		},
	},
	&"rescued_family": {
		"title": "구해 준 사람들", "weight": 0, "threat": &"low", "art_from": &"cry_for_help",
		"art_path": "res://assets/events/vignette_survivor_group.png",
		"memo": "그때 구한 사람들이 이름을 물어보고 떠났습니다.",
		"description": "며칠 전 구한 사람들이 손을 흔듭니다. 아이가 달려와 손에 무언가를 쥐여 주려 합니다.",
		"check": {"stat": "finesse", "dc": 6, "items": {"duct_tape": 2, "multitool": 3}, "fail": {"keep": [0], "stress": 3}},
		"choices": {
			&"risky": {"label": "망가진 수레를 고쳐 준다", "check": true, "effect": {"hunger": -3, "stress": -8}, "reward": {"cards": ["canned_food", "water_bottle"], "pool": ["medkit", "winter_coat", "ammo_box"]}, "relic": 0.25},
			&"escort": {"label": "무리가 있는 곳까지 바래다준다", "effect": {"ap": -1, "thirst": -4, "stress": -10}, "trust": 1},
			&"travel": {"label": "한 사람과 함께 길을 나선다", "effect": {"ap": -1, "thirst": -4}, "companion": "family", "notes": ["동료 합류", "이틀마다 식량 1개"]},
			&"safe": {"label": "아이의 선물만 고맙게 받는다", "effect": {"stress": -12}, "reward": {"cards": ["chocolate"]}},
		},
	},
	&"silent_voice": {
		"title": "더는 들리지 않는 소리", "weight": 0, "threat": &"medium", "art_from": &"cry_for_help",
		"art_path": "res://assets/events/vignette_tracker_event.png",
		"memo": "못 들은 척한 소리가 귓가에 남아 있습니다.",
		"description": "그때 도움을 구하던 사람이 이 집까지 온 모양입니다. 이제는 아무 소리도 나지 않고, 문이 조금 열려 있습니다.",
		"check": {"stat": "willpower", "dc": 6, "items": {"torch": 2, "chocolate": 1}, "fail": {"keep": [0], "stress": 10}},
		"choices": {
			&"risky": {"label": "안으로 들어가 확인한다", "check": true, "reward": {"cards": ["cloth"], "pool": ["medkit", "ration_pack", "ammo_box"]}, "relic": 0.25},
			&"mourn": {"label": "불을 밝혀 두고 명복을 빈다", "items": {"matches": 1}, "effect": {"stress": -18}},
			&"safe": {"label": "이번에도 고개를 돌린다", "effect": {"stress": 7}},
		},
	},
	&"stranger_trace": {
		"title": "지나친 사람의 자리", "weight": 0, "threat": &"medium", "art_from": &"wounded_stranger",
		"art_path": "res://assets/events/vignette_abandoned_campsite.png",
		"memo": "이쪽을 보던 사람을 지나친 일이 마음에 걸립니다.",
		"description": "길가에 빈 배낭과 담요가 놓여 있습니다. 며칠 전 지나친 그 사람의 것입니다.",
		"check": {"stat": "investigation", "dc": 6, "items": {"torch": 2, "flashlight": 2}, "fail": {"keep": [0], "stress": 6}},
		"choices": {
			&"risky": {"label": "남은 발자국을 따라가 본다", "check": true, "reward": {"cards": ["cloth"], "pool": ["knife", "bandage", "ammo_box"]}, "relic": 0.18},
			&"leave": {"label": "담요 위에 먹을 것을 두고 간다", "items": {"canned_food": 1}, "swap_cost": true, "effect": {"stress": -18}},
			&"safe": {"label": "못 본 척 지나간다", "effect": {"stress": 6}},
		},
	},
	&"dog_gift": {
		"title": "개가 물어 온 것", "weight": 0, "threat": &"low", "art_from": &"stray_dog",
		"art_path": "res://assets/events/vignette_animal_hunting_trail.png",
		"memo": "쓰다듬어 준 개가 꼬리를 흔들며 사라졌습니다.",
		"description": "그 개가 무언가를 입에 물고 돌아왔습니다. 발치에 내려놓고 이쪽을 올려다봅니다.",
		"check": {"stat": "investigation", "dc": 5, "items": {"torch": 1, "rope": 1}, "fail": {"keep": [0], "hp": -3}},
		"choices": {
			&"risky": {"label": "개가 온 길을 되짚어 본다", "check": true, "effect": {"hunger": -3}, "reward": {"cards": ["dried_meat"], "pool": ["hide", "rope", "matches"]}, "relic": 0.15},
			&"feed": {"label": "먹을 것을 나눠 준다", "items": {"canned_food": 1}, "swap_cost": true, "effect": {"stress": -24}},
			&"safe": {"label": "고맙게 받고 놓아준다", "effect": {"stress": -8}, "reward": {"cards": ["dried_meat"]}},
		},
	},
	&"pilot_left": {
		"title": "두고 온 조종사", "weight": 0, "threat": &"medium", "art_from": &"quarantine_crate",
		"art_path": "res://assets/events/vignette_survivor_group.png",
		"memo": "나무에 두고 온 조종사가 마음에 걸립니다.",
		"description": "다리를 저는 조종사가 길을 막고 섭니다. 천만 걷어 가던 뒷모습을 똑똑히 봤다고 합니다.",
		"check": {"stat": "willpower", "dc": 6, "items": {"chocolate": 2}, "fail": {"keep": [], "hp": -4, "stress": 6}},
		"choices": {
			&"risky": {"label": "핑계 대지 않고 사과한다", "check": true, "effect": {"stress": -6}, "reward": {"cards": [], "pool": ["signal_flare", "ammo_box", "flashlight"]}, "relic": 0.10},
			&"treat": {"label": "늦었지만 다리를 치료해 준다", "items": {"bandage": 1}, "effect": {"stress": -14}},
			&"safe": {"label": "말없이 지나친다", "effect": {"stress": 8}},
		},
	},
}


static func make_default() -> Dictionary:
	return {"threads": [], "seen": []}


## 세이브에서 읽은 값을 정리한다. 없어진 이벤트나 형식이 다른 것은 버린다 (구버전 세이브 포함).
static func normalize(raw: Variant) -> Dictionary:
	var story: Dictionary = make_default()
	if not (raw is Dictionary):
		return story
	var seen: Variant = (raw as Dictionary).get("seen", [])
	if seen is Array:
		story["seen"] = (seen as Array).map(func(id: Variant) -> String: return str(id)).filter(func(id: String) -> bool: return EVENTS.has(StringName(id)))
	var threads: Variant = (raw as Dictionary).get("threads", [])
	if threads is Array:
		for thread: Variant in threads as Array:
			if not (thread is Dictionary) or not EVENTS.has(StringName(str((thread as Dictionary).get("next", "")))):
				continue
			var coord: Variant = (thread as Dictionary).get("coord", [])
			story["threads"].append({
				"next": str(thread["next"]), "day": maxi(1, int(thread.get("day", 1))),
				"coord": [int(coord[0]), int(coord[1])] if coord is Array and (coord as Array).size() == 2 else [],
			})
	return story


static func is_follow_up(event_id: StringName) -> bool:
	return EVENTS.has(event_id)


## 전용 그림이 없을 때 그림을 빌려 올 이벤트. 없으면 빈 값.
static func get_art_source(event_id: StringName) -> StringName:
	return (EVENTS.get(event_id, {}) as Dictionary).get("art_from", &"")


static func get_memo(event_id: StringName) -> String:
	return str((EVENTS.get(event_id, {}) as Dictionary).get("memo", ""))


static func get_threads(state: Node) -> Array:
	return (state.get("event_story") as Dictionary)["threads"]


static func get_thread_coord(thread: Dictionary) -> Variant:
	var pair: Array = thread["coord"]
	return Vector2i(pair[0], pair[1]) if pair.size() == 2 else null


## 끝난 이벤트의 선택을 기억한다. 새 이야기가 시작되면 이어질 이벤트의 id, 아니면 빈 값.
## 같은 이야기는 한 판에 한 번만 이어진다. 날짜는 지도와 칸으로 정해지므로 다시 불러와도 같다.
static func record(state: Node, event_id: StringName, choice: StringName, is_success: bool, is_trapped: bool, seed_value: int) -> StringName:
	var story: Dictionary = state.get("event_story")
	story["threads"] = (story["threads"] as Array).filter(func(thread: Dictionary) -> bool: return StringName(thread["next"]) != event_id)
	if is_trapped:
		return &""
	var link: Array = ((LINKS.get(event_id, {}) as Dictionary).get(choice, {}) as Dictionary).get("ok" if is_success else "fail", []) as Array
	if link.is_empty() or (story["seen"] as Array).has(String(link[0])):
		return &""
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed_value, String(link[0]), "event_story"])
	story["seen"].append(String(link[0]))
	story["threads"].append({"next": String(link[0]), "day": int(state.get("day")) + rng.randi_range(int(link[1]), int(link[2])), "coord": []})
	return link[0]


## 날이 된 이야기 가운데 찾아가야 하는 것을 근처 칸에 놓는다. 새로 놓은 것만 돌려준다 [{"id", "coord"}].
static func place_due(state: Node, grid: HexGrid) -> Array[Dictionary]:
	var placed: Array[Dictionary] = []
	for thread: Dictionary in get_threads(state):
		var id: StringName = StringName(thread["next"])
		if not (thread["coord"] as Array).is_empty() or not bool(EVENTS[id].get("place", false)) or int(state.get("day")) < int(thread["day"]):
			continue
		for attempt: int in range(PLACE_ATTEMPTS):
			var target: Variant = grid.find_walkable_target(grid.player_coord, PLACE_DISTANCE.x, PLACE_DISTANCE.y, "story_%s_%d" % [id, attempt], false)
			if target is Vector2i and grid.can_host_event(target) and grid.set_tile_event(target, id):
				grid.mark_explored(target)
				thread["coord"] = [target.x, target.y]
				placed.append({"id": id, "coord": target})
				break
	return placed


## 걷는 도중에 만나는 이야기가 날이 되었으면 지금 칸에 놓고 true. 한 번에 하나만 만난다.
static func meet_due(state: Node, grid: HexGrid, coord: Vector2i) -> bool:
	if not grid.can_host_event(coord):
		return false
	for thread: Dictionary in get_threads(state):
		var id: StringName = StringName(thread["next"])
		if (thread["coord"] as Array).is_empty() and not bool(EVENTS[id].get("place", false)) and int(state.get("day")) >= int(thread["day"]):
			thread["coord"] = [coord.x, coord.y]
			return grid.set_tile_event(coord, id)
	return false
