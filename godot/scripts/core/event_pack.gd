class_name EventPack
extends RefCounted
## 추가 맵 이벤트와, 같은 이벤트를 매번 다르게 만드는 장면·사정 표.
## 새 이벤트를 넣는 방법: EVENTS에 한 덩어리를 더하고, event_phrases.gd에 영어·일본어를 더한다. 다른 코드는 고치지 않는다.
##
## 며칠 뒤로 이어지는 이벤트는 event_story.gd에 있다.
##
## 이벤트 = {
##   "title", "description", "weight", "threat", "choices": ForagingSystem.MAP_EVENTS와 같다. 선택지 형식은 EventChoices에 적혀 있다.
##       판정이 있는 선택지 risky와, 비용이 없는 선택지가 하나씩 꼭 있어야 한다.
##   "check": ForagingSystem.EVENT_CHECKS와 같다. "terrains": 나올 지형 (없으면 어디에나).
##   "kind": 사정(TRAITS)을 고르는 분류. box 상자와 차, site 건물과 장소, nature 자연, people 사람과 동물.
##   "swap": true면 물건을 값이 비슷한 다른 물건(SWAP_GROUPS)으로 가끔 바꾼다. 선택지에 "swap_cost": true가 있으면 내는 물건도 바꾼다.
##   "scenes": 같은 이벤트의 다른 모습 [{"text": 설명, "pool": risky의 물건 후보, "dc": 목표값 변화}]. 설명에 보상 이름을 적지 않는다.
##   "fixed": true면 어느 칸에서나 똑같다.
##   "art_path": 전용 삽화가 생길 때까지 빌려 쓰는 그림. assets/events/vignette_<id>.png를 넣으면 그 그림이 나온다.
## }

const CITY_SIDE: Array = [&"city", &"ruins"]
const OPEN_LAND: Array = [&"plain", &"farmland", &"forest", &"hill", &"ruins", &"city"]
const NEEDLE_TRAP: Dictionary = {"chance": 0.04, "hp": -10, "infection": 4, "text": "안쪽에 숨겨 둔 유리 조각이 손을 깊이 베었습니다."}
const BLAST_TRAP: Dictionary = {"chance": 0.06, "hp": -16, "noise": 3, "text": "약탈자들이 묶어 둔 폭약이 터졌습니다."}

const EVENTS: Dictionary = {
	&"vending_machine": {
		"title": "멈춘 자판기", "weight": 11, "threat": &"low", "terrains": CITY_SIDE, "kind": &"box", "swap": true,
		"art_path": "res://assets/events/vignette_supply_cache_chest.png",
		"description": "전기가 끊긴 자판기가 벽에 기대어 있습니다. 유리 안쪽에 아직 남은 것이 보입니다.",
		"scenes": [
			{"text": "넘어진 자판기 위로 먼지가 두껍게 쌓였습니다. 흔들어 보니 묵직한 소리가 납니다.", "pool": ["canned_food", "chocolate", "canned_food"], "dc": -1},
			{"text": "병원 복도에서 떼어 온 듯한 자판기입니다. 자물쇠가 두 개나 달려 있습니다.", "pool": ["painkiller", "disinfectant", "bandage"], "dc": 1},
		],
		"check": {"stat": "strength", "dc": 6, "items": {"crowbar": 3, "axe": 2}, "fail": {"keep": [0], "hp": -3, "noise": 1}},
		"choices": {
			&"risky": {"label": "흔들어 넘어뜨린다", "check": true, "effect": {"hp": -3, "hunger": -2, "noise": 3}, "reward": {"cards": ["water_bottle", "chocolate"], "pool": ["canned_food", "water_bottle", "chocolate"]}, "relic": 0.08, "approach": 0.35},
			&"coin": {"label": "쇠붙이를 동전처럼 밀어 넣는다", "items": {"scrap_metal": 1}, "reward": {"cards": ["water_bottle"]}},
			&"safe": {"label": "그냥 지나간다"},
		},
	},
	&"ruined_pharmacy": {
		"title": "무너진 약국", "weight": 11, "threat": &"medium", "terrains": CITY_SIDE, "kind": &"site", "swap": true,
		"art_path": "res://assets/events/vignette_supply_cache_chest.png",
		"description": "간판이 떨어진 약국입니다. 쏟아진 약병 사이로 아직 쓸 만한 것이 있을지도 모릅니다.",
		"scenes": [
			{"text": "약국 안쪽 진열장이 통째로 쓰러져 있습니다. 라벨이 젖어 글씨가 번졌습니다.", "pool": ["syringe", "antibiotics", "disinfectant"], "dc": 1},
			{"text": "동네 약국의 문이 열려 있습니다. 누군가 급히 골라 담다 만 흔적이 있습니다.", "pool": ["bandage", "painkiller", "purification_tablet"], "dc": -1},
		],
		"check": {"stat": "medicine", "dc": 7, "items": {"disinfectant": 2, "bandage": 1}, "fail": {"keep": [0], "hp": -2, "infection": 4}},
		"choices": {
			&"risky": {"label": "쏟아진 약을 골라낸다", "check": true, "effect": {"hunger": -2, "infection": 4}, "reward": {"cards": ["painkiller", "disinfectant"], "pool": ["antibiotics", "syringe", "bandage"]}, "relic": 0.10},
			&"gamble": {
				"label": "무너진 조제실로 기어든다", "check": true, "dc": 8, "effect": {"hp": -7, "infection": 6, "ap": -1, "noise": 2},
				"reward": {"cards": ["antibiotics", "medkit", "syringe"], "pool": ["medkit", "antibiotics", "purification_tablet"]}, "relic": 0.25,
				"fail": {"keep": [], "hp": -12, "infection": 6, "noise": 2},
			},
			&"safe": {"label": "문가에 흩어진 것만 줍는다", "reward": {"cards": ["cloth"]}},
		},
	},
	&"wounded_stranger": {
		"title": "다친 낯선 사람", "weight": 11, "threat": &"low", "terrains": OPEN_LAND, "kind": &"people",
		"art_path": "res://assets/events/vignette_survivor_group.png",
		"description": "나무에 기대앉은 사람이 피 묻은 다리를 붙잡고 있습니다. 이쪽을 보고 손을 듭니다.",
		"scenes": [
			{"text": "길가에 쓰러진 사람이 가늘게 숨을 쉽니다. 옆에는 끈이 풀린 배낭이 있습니다.", "pool": ["ration_pack", "water_bottle", "knife"], "dc": 1},
			{"text": "담요를 두른 사람이 열에 들떠 혼잣말을 합니다. 해칠 생각은 없어 보입니다.", "pool": ["matches", "chocolate", "duct_tape"], "dc": 0},
		],
		"check": {"stat": "medicine", "dc": 6, "items": {"medkit": 3, "disinfectant": 2, "painkiller": 1}, "fail": {"keep": [], "stress": 10}},
		"choices": {
			&"risky": {"label": "상처를 직접 살펴 준다", "check": true, "effect": {"stress": -10, "infection": 2, "thirst": -2}, "reward": {"cards": ["canned_food"], "pool": ["ammo_box", "lockpick", "flint"]}, "relic": 0.15},
			&"bandage": {"label": "감을 것을 건네준다", "items": {"bandage": 1}, "effect": {"stress": -14}, "reward": {"cards": [], "pool": ["ration_pack", "ammo_box", "medkit"]}, "relic": 0.10},
			&"rob": {"label": "짐만 챙겨 떠난다", "effect": {"stress": 22}, "reward": {"cards": ["canned_food", "water_bottle"], "pool": ["knife", "ammo_box", "bandage"]}},
			&"safe": {"label": "멀리 돌아서 간다"},
		},
	},
	&"hunter_stand": {
		"title": "사냥꾼 망루", "weight": 11, "threat": &"low", "terrains": [&"forest", &"hill", &"marsh"], "kind": &"site",
		"art_path": "res://assets/events/vignette_animal_hunting_trail.png",
		"description": "나무 위에 판자로 엮은 망루가 있습니다. 사다리는 절반쯤 썩어 있습니다.",
		"scenes": [
			{"text": "높은 가지 사이에 위장 그물을 덮은 망루가 숨어 있습니다. 발 디딜 곳이 마땅치 않습니다.", "pool": ["ammo_box", "winter_coat", "hunting_rifle"], "dc": 1},
			{"text": "낮은 망루입니다. 아래에 고기를 말리던 틀이 남아 있습니다.", "pool": ["dried_meat", "hide", "hide"], "dc": -1},
		],
		"check": {"stat": "agility", "dc": 6, "items": {"rope": 2}, "fail": {"keep": [0], "hp": -8}},
		"choices": {
			&"risky": {"label": "썩은 사다리를 탄다", "check": true, "effect": {"hp": -3, "hunger": -3}, "reward": {"cards": ["dried_meat", "cloth"], "pool": ["snare", "ammo_box", "hide", "matches", "hunting_rifle"]}, "relic": 0.12},
			&"watch": {"label": "망루에 기대 주변을 살핀다", "effect": {"ap": -1, "stress": -12}},
			&"safe": {"label": "떨어진 판자만 줍는다", "reward": {"cards": ["branch"]}},
		},
	},
	&"sunken_boat": {
		"title": "반쯤 잠긴 배", "weight": 12, "threat": &"medium", "terrains": [&"marsh"], "kind": &"box", "swap": true,
		"art_path": "res://assets/events/vignette_abandoned_campsite.png",
		"description": "진흙에 박힌 작은 배가 기울어 있습니다. 선실 문은 물 위로 조금 나와 있습니다.",
		"scenes": [
			{"text": "뒤집힌 배의 바닥이 물 위로 드러났습니다. 안쪽에서 무언가 부딪히는 소리가 납니다.", "pool": ["ration_pack", "medkit", "signal_flare"], "dc": 1},
			{"text": "낚싯배 한 척이 갈대밭에 걸려 있습니다. 물이 얕아 다가가기 쉽습니다.", "pool": ["rope", "dried_meat", "duct_tape"], "dc": -1},
		],
		"check": {"stat": "agility", "dc": 7, "items": {"rope": 3, "raft": 2}, "fail": {"keep": [0], "hp": -5, "infection": 5}},
		"choices": {
			&"risky": {"label": "물을 헤치고 들어간다", "check": true, "effect": {"hp": -3, "infection": 5, "stress": 3}, "reward": {"cards": ["cloth", "canned_food"], "pool": ["signal_flare", "ration_pack", "flint"]}, "relic": 0.18},
			&"hook": {"label": "갈고리로 끌어당긴다", "needs": {"grappling_hook": 1}, "effect": {"hunger": -4, "noise": 1}, "reward": {"cards": ["canned_food"], "pool": ["signal_flare", "duct_tape", "purification_tablet"]}, "relic": 0.10},
			&"safe": {"label": "떠내려온 나무만 건진다", "reward": {"cards": ["branch"]}},
		},
	},
	&"greenhouse": {
		"title": "버려진 온실", "weight": 12, "threat": &"low", "terrains": [&"farmland", &"plain"], "kind": &"nature",
		"art_path": "res://assets/events/vignette_old_stone_well.png",
		"description": "유리가 깨진 온실 안에서 풀이 무성하게 자랐습니다. 먹을 수 있는 것과 아닌 것이 뒤섞여 있습니다.",
		"scenes": [
			{"text": "덩굴이 온실 문을 막고 있습니다. 안쪽에서 달고 진한 냄새가 납니다.", "pool": ["wild_berry", "wild_berry", "canned_food"], "dc": -1},
			{"text": "누군가 최근까지 돌보던 온실입니다. 화분마다 알아보기 힘든 표시가 있습니다.", "pool": ["painkiller", "disinfectant", "purification_tablet"], "dc": 1},
		],
		"check": {"stat": "investigation", "dc": 6, "items": {"knife": 1, "scrap_knife": 1}, "fail": {"keep": [0], "hp": -4, "infection": 3}},
		"choices": {
			&"risky": {"label": "안쪽까지 살펴 캐낸다", "check": true, "effect": {"hunger": -2, "infection": 2}, "reward": {"cards": ["wild_herb", "wild_herb"], "pool": ["painkiller", "wild_berry", "purification_tablet"]}, "relic": 0.05},
			&"rest": {"label": "볕이 드는 곳에서 쉰다", "effect": {"ap": -1, "stress": -14}},
			&"safe": {"label": "입구의 열매만 딴다", "reward": {"cards": ["wild_berry"]}},
		},
	},
	&"lost_backpack": {
		"title": "주인 없는 배낭", "weight": 12, "threat": &"low", "kind": &"box", "swap": true,
		"art_path": "res://assets/events/vignette_abandoned_campsite.png",
		"description": "길 한가운데 배낭 하나가 덩그러니 놓여 있습니다. 주변에 사람은 없습니다.",
		"scenes": [
			{"text": "바위 밑에 배낭이 숨겨져 있습니다. 덮어 둔 나뭇잎이 아직 푸릅니다.", "pool": ["ration_pack", "lockpick", "ammo_box"], "dc": 1},
			{"text": "비에 젖은 어린이용 배낭입니다. 이름표가 달려 있습니다.", "pool": ["chocolate", "chocolate", "bandage"], "dc": -1},
			{"text": "나뭇가지에 배낭이 높이 걸려 있습니다. 일부러 걸어 둔 것 같습니다.", "pool": ["dried_meat", "matches", "knife"], "dc": 0},
		],
		"check": {"stat": "investigation", "dc": 5, "items": {"torch": 1, "knife": 1}, "fail": {"keep": [0], "stress": 4, "noise": 1}},
		"choices": {
			&"risky": {"label": "안쪽 주머니까지 뒤진다", "check": true, "effect": {"stress": 3}, "reward": {"cards": ["cloth"], "pool": ["canned_food", "bandage", "matches", "chocolate", "lockpick"]}, "relic": 0.08, "trap": NEEDLE_TRAP},
			&"letter": {"label": "앞주머니의 편지를 읽는다", "effect": {"stress": -8, "thirst": -1}},
			&"safe": {"label": "손대지 않고 지나간다"},
		},
	},
	&"locked_safe": {
		"title": "잠긴 금고", "weight": 8, "threat": &"medium", "terrains": CITY_SIDE, "kind": &"box",
		"art_path": "res://assets/events/vignette_supply_cache_chest.png",
		"description": "무너진 사무실 벽에 금고가 박혀 있습니다. 다이얼은 아직 돌아갑니다.",
		"scenes": [
			{"text": "작은 가정용 금고가 잔해 위에 놓여 있습니다. 문짝이 조금 휘었습니다.", "pool": ["medkit", "ammo_box", "antibiotics"], "dc": -1},
			{"text": "전당포의 낡은 금고입니다. 겉면에 앞서 시도한 사람들의 긁힌 자국이 가득합니다.", "pool": ["pistol", "shotgun", "ammo_box"], "dc": 1},
		],
		"check": {"stat": "finesse", "dc": 7, "items": {"lockpick": 3, "crowbar": 1}, "fail": {"keep": [], "stress": 5, "noise": 1}},
		"choices": {
			&"risky": {"label": "다이얼 소리를 듣고 연다", "check": true, "effect": {"ap": -1, "stress": 4}, "reward": {"cards": ["ammo_box"], "pool": ["pistol", "medkit", "syringe"]}, "relic": 0.35},
			&"smash": {"label": "도끼로 경첩을 부순다", "needs": {"axe": 1}, "effect": {"hp": -4, "hunger": -5, "noise": 6}, "reward": {"cards": ["scrap_metal"], "pool": ["pistol", "medkit", "ammo_box"]}, "relic": 0.20, "approach": 0.60},
			&"safe": {"label": "금고는 두고 간다"},
		},
	},
	&"raider_stash": {
		"title": "약탈자 은닉처", "weight": 10, "threat": &"high", "terrains": [&"forest", &"hill", &"ruins", &"wasteland", &"plain"], "kind": &"site", "swap": true,
		"art_path": "res://assets/events/vignette_roadblock_barricade.png",
		"description": "방수포로 덮은 구덩이가 있습니다. 옆에 놓인 컵에서 아직 김이 납니다.",
		"scenes": [
			{"text": "바위틈에 물건이 가지런히 쌓여 있습니다. 보초는 등을 돌리고 졸고 있습니다.", "pool": ["ammo_box", "medkit", "ration_pack"], "dc": -1},
			{"text": "해골 표식을 그린 드럼통이 늘어서 있습니다. 두 사람의 말소리가 가까이서 들립니다.", "pool": ["pistol", "shotgun", "medkit"], "dc": 1},
		],
		"check": {"stat": "agility", "dc": 7, "items": {"smoke_bomb": 3, "knife": 1}, "fail": {"keep": [], "hp": -4, "enemy": &"raider", "enemy_label": "약탈자"}},
		"choices": {
			&"risky": {"label": "몰래 다가가 집어 온다", "check": true, "effect": {"stress": 7, "noise": 1}, "reward": {"cards": ["ration_pack", "ammo_box"], "pool": ["medkit", "smoke_bomb", "crowbar"]}, "relic": 0.20, "trap": BLAST_TRAP},
			&"listen": {"label": "숨어서 대화를 엿듣는다", "effect": {"ap": -1, "stress": 3}, "reward": {"cards": ["radio_clue"]}},
			&"safe": {"label": "들키기 전에 물러난다"},
		},
	},
	&"old_chapel": {
		"title": "언덕 위 예배당", "weight": 11, "threat": &"low", "terrains": [&"plain", &"farmland", &"hill", &"ruins"], "kind": &"site",
		"art_path": "res://assets/events/vignette_abandoned_campsite.png",
		"description": "지붕이 반쯤 내려앉은 작은 예배당입니다. 지하로 내려가는 문이 열려 있습니다.",
		"scenes": [
			{"text": "색유리가 남은 예배당에 촛농이 굳어 있습니다. 벽 뒤에서 바람 소리가 새어 나옵니다.", "pool": ["matches", "ration_pack", "medkit"], "dc": 0},
			{"text": "예배당 바닥에 이름들이 빼곡히 적혀 있습니다. 지하에서는 불빛 하나 보이지 않습니다.", "pool": ["ammo_box", "medkit", "antibiotics"], "dc": 1},
		],
		"check": {"stat": "willpower", "dc": 6, "items": {"torch": 3, "chocolate": 1}, "fail": {"keep": [0], "stress": 10}},
		"choices": {
			&"risky": {"label": "어두운 지하로 내려간다", "check": true, "effect": {"stress": 8, "thirst": -2}, "reward": {"cards": ["cloth"], "pool": ["matches", "canned_food", "water_bottle", "bandage"]}, "relic": 0.35},
			&"pray": {"label": "긴 의자에 앉아 마음을 다잡는다", "effect": {"ap": -1, "stress": -18}},
			&"safe": {"label": "문 앞에서 잠시 숨을 돌린다", "effect": {"stress": -4}},
		},
	},
	&"crashed_helicopter": {
		"title": "추락한 헬기", "weight": 9, "threat": &"high", "terrains": [&"forest", &"hill", &"wasteland", &"marsh", &"farmland"], "kind": &"box", "swap": true,
		"art_path": "res://assets/events/vignette_airdrop_relief_crate.png",
		"description": "꼬리가 부러진 헬기가 땅에 처박혀 있습니다. 화물칸 문이 찌그러져 열리지 않습니다.",
		"scenes": [
			{"text": "불에 그을린 헬기입니다. 연료 냄새가 아직 남아 있습니다.", "pool": ["signal_flare", "smoke_bomb", "ammo_box"], "dc": 0},
			{"text": "붉은 십자 표시가 그려진 헬기가 옆으로 누워 있습니다. 문이 안쪽에서 잠겼습니다.", "pool": ["medkit", "antibiotics", "syringe"], "dc": 1},
		],
		"check": {"stat": "strength", "dc": 7, "items": {"crowbar": 3, "axe": 2}, "fail": {"keep": [1], "hp": -5, "noise": 1}},
		"choices": {
			&"risky": {"label": "화물칸 문을 비틀어 연다", "check": true, "effect": {"hp": -7, "noise": 4}, "reward": {"cards": ["medkit", "scrap_metal"], "pool": ["ration_pack", "signal_flare", "ammo_box"]}, "relic": 0.20, "approach": 0.50},
			&"radio": {"label": "끊어진 무전선을 잇는다", "items": {"duct_tape": 1}, "effect": {"stress": -6, "ap": -1}, "reward": {"cards": ["radio_clue"], "pool": ["signal_flare", "ration_pack"]}},
			&"gamble": {
				"label": "매달린 조종석까지 기어오른다", "check": true, "dc": 8, "effect": {"hp": -10, "ap": -1, "noise": 5},
				"reward": {"cards": ["ammo_box", "medkit", "radio_clue"], "pool": ["pistol", "hunting_rifle", "winter_coat"]}, "relic": 0.35, "approach": 0.60,
				"fail": {"keep": [0], "hp": -14},
			},
			&"safe": {"label": "흩어진 조각만 줍는다", "reward": {"cards": ["scrap_metal"]}},
		},
	},
	&"stray_dog": {
		"title": "굶주린 개", "weight": 11, "threat": &"medium", "terrains": OPEN_LAND, "kind": &"people",
		"art_path": "res://assets/events/vignette_animal_hunting_trail.png",
		"description": "갈비뼈가 드러난 개가 길을 막고 서 있습니다. 꼬리를 내린 채 이쪽을 살핍니다.",
		"scenes": [
			{"text": "목줄을 한 개가 무너진 집 앞을 지키고 있습니다. 낮게 으르렁거립니다.", "pool": ["canned_food", "matches", "duct_tape"], "dc": 1},
			{"text": "어린 개 한 마리가 멀찍이서 따라옵니다. 가까이 오지는 않습니다.", "pool": ["cloth", "wild_berry", "rope"], "dc": -1},
		],
		"check": {"stat": "willpower", "dc": 6, "items": {"dried_meat": 2, "chocolate": 1}, "fail": {"keep": [], "hp": -4, "enemy": &"feral_dog", "enemy_label": "야생 들개"}},
		"choices": {
			&"risky": {"label": "천천히 손을 내민다", "check": true, "effect": {"stress": -16}, "reward": {"cards": [], "pool": ["rope", "canned_food", "cloth"]}, "relic": 0.10},
			&"feed": {"label": "먹을 것을 나눠 준다", "items": {"canned_food": 1}, "swap_cost": true, "effect": {"stress": -24}, "reward": {"cards": [], "pool": ["knife", "rope", "bandage"]}, "relic": 0.15},
			&"safe": {"label": "눈을 피하고 비켜 간다"},
		},
	},
	&"minefield": {
		"title": "지뢰밭 표지판", "weight": 12, "threat": &"high", "terrains": [&"wasteland", &"plain"], "kind": &"nature",
		"art_path": "res://assets/events/vignette_bear_trap_snare.png",
		"description": "붉은 깃발이 드문드문 꽂혀 있습니다. 깃발 사이에 군용 가방이 떨어져 있습니다.",
		"scenes": [
			{"text": "흙이 여기저기 파헤쳐져 있습니다. 구덩이 너머에 뒤집힌 수레가 보입니다.", "pool": ["ration_pack", "canned_food", "medkit"], "dc": 0},
			{"text": "모래에 반쯤 묻힌 쇠 원판이 보입니다. 누군가 안전한 길을 돌로 표시해 두었습니다.", "pool": ["scrap_metal", "smoke_bomb", "duct_tape"], "dc": -1},
		],
		"check": {"stat": "finesse", "dc": 7, "items": {"knife": 2, "branch": 1}, "fail": {"keep": [], "hp": -16, "noise": 4}},
		"choices": {
			&"risky": {"label": "땅을 짚어 가며 건너간다", "check": true, "effect": {"stress": 8, "thirst": -3}, "reward": {"cards": ["ammo_box", "ration_pack"], "pool": ["smoke_bomb", "signal_flare", "medkit"]}, "relic": 0.20},
			&"stone": {"label": "돌을 던져 먼저 터뜨린다", "items": {"stone": 1}, "effect": {"noise": 6}, "reward": {"cards": ["scrap_metal"], "pool": ["ammo_box", "ration_pack", "smoke_bomb"]}},
			&"safe": {"label": "왔던 길로 물러선다"},
		},
	},
	&"rain_barrel": {
		"title": "빗물받이 통", "weight": 11, "threat": &"low", "terrains": [&"farmland", &"plain", &"ruins", &"city", &"hill"], "kind": &"nature",
		"art_path": "res://assets/events/vignette_old_stone_well.png",
		"description": "처마 밑 통에 빗물이 가득 고였습니다. 바닥에 무언가 가라앉아 있습니다.",
		"scenes": [
			{"text": "뚜껑이 덮인 빗물통입니다. 물이 맑아 바닥까지 들여다보입니다.", "pool": ["water_bottle", "purification_tablet", "water_bottle"], "dc": -1},
			{"text": "녹슨 드럼통에 물이 고였습니다. 기름띠가 떠 있어 바닥이 보이지 않습니다.", "pool": ["lockpick", "knife", "crowbar"], "dc": 1},
		],
		"check": {"stat": "investigation", "dc": 6, "items": {"purification_tablet": 2, "cloth": 1}, "fail": {"keep": [], "infection": 6, "thirst": -3}},
		"choices": {
			&"risky": {"label": "물을 거르며 바닥을 더듬는다", "check": true, "effect": {"infection": 2, "hunger": -1}, "reward": {"cards": ["water_bottle"], "pool": ["purification_tablet", "knife", "water_bottle"]}, "relic": 0.06},
			&"wash": {"label": "얼굴과 손을 씻는다", "effect": {"stress": -8, "infection": -3}},
			&"safe": {"label": "그 자리에서 떠 마신다", "effect": {"thirst": 18, "infection": 2}},
		},
	},
	&"old_mine": {
		"title": "폐광 입구", "weight": 12, "threat": &"medium", "terrains": [&"hill", &"wasteland"], "kind": &"site",
		"art_path": "res://assets/events/vignette_bear_trap_snare.png",
		"description": "버팀목이 휜 갱도 입구에서 찬 바람이 나옵니다. 안쪽 레일 위에 수레가 서 있습니다.",
		"scenes": [
			{"text": "갱도 앞에 안전모가 줄지어 놓여 있습니다. 급히 떠난 사람들의 것 같습니다.", "pool": ["ration_pack", "bandage", "matches"], "dc": -1},
			{"text": "입구가 거의 무너져 기어서만 들어갈 수 있습니다. 안쪽 벽이 희미하게 반짝입니다.", "pool": ["ammo_box", "scrap_metal", "flint"], "dc": 1},
		],
		"check": {"stat": "strength", "dc": 7, "items": {"torch": 2, "crowbar": 2, "rope": 1}, "fail": {"keep": [0], "hp": -8, "noise": 2}},
		"choices": {
			&"risky": {"label": "버팀목을 밀고 들어간다", "check": true, "effect": {"hp": -5, "stress": 5, "hunger": -4}, "reward": {"cards": ["scrap_metal", "flint"], "pool": ["crowbar", "torch", "ammo_box"]}, "relic": 0.30},
			&"torch": {"label": "횃불을 던져 안을 밝힌다", "items": {"torch": 1}, "effect": {"hunger": -2}, "reward": {"cards": ["scrap_metal"], "pool": ["crowbar", "ammo_box", "rope"]}, "relic": 0.25},
			&"safe": {"label": "입구의 돌만 줍는다", "reward": {"cards": ["stone"]}},
		},
	},
	&"cry_for_help": {
		"title": "도와 달라는 목소리", "weight": 10, "threat": &"high", "terrains": [&"city", &"ruins", &"forest", &"plain"], "kind": &"people",
		"art_path": "res://assets/events/vignette_tracker_event.png",
		"description": "담장 너머에서 누군가 도와 달라고 외칩니다. 목소리가 어딘가 지나치게 또렷합니다.",
		"scenes": [
			{"text": "아이의 울음소리가 끊어질 듯 이어집니다. 소리는 늘 같은 간격으로 되풀이됩니다.", "pool": ["ration_pack", "ammo_box", "signal_flare"], "dc": 1},
			{"text": "무너진 벽 밑에서 두드리는 소리가 납니다. 갇힌 사람이 있는 것 같습니다.", "pool": ["canned_food", "water_bottle", "medkit"], "dc": -1},
		],
		"check": {"stat": "investigation", "dc": 7, "items": {"signal_flare": 2, "torch": 1}, "fail": {"keep": [], "stress": 6, "enemy": &"raider", "enemy_label": "약탈자"}},
		"choices": {
			&"risky": {"label": "발자국을 확인하며 다가간다", "check": true, "effect": {"stress": -6, "thirst": -2}, "reward": {"cards": ["ration_pack"], "pool": ["medkit", "ammo_box", "water_bottle"]}, "relic": 0.20},
			&"smoke": {"label": "연막을 터뜨리고 뛰어든다", "items": {"smoke_bomb": 1}, "effect": {"stress": -10, "hunger": -3, "noise": 1}, "reward": {"cards": ["ration_pack"], "pool": ["medkit", "ammo_box"]}, "relic": 0.20},
			&"safe": {"label": "못 들은 척 떠난다"},
		},
	},
}

## 처음부터 있던 이벤트 10종에 더하는 값. 뜻은 위와 같다.
const BASE_EXTRAS: Dictionary = {
	&"supply_cache": {"kind": &"box", "swap": true, "scenes": [
		{"text": "덤불 속에 군용 상자가 뒤집혀 있습니다. 걸쇠는 멀쩡하고 겉에는 긁힌 자국뿐입니다.", "pool": ["ration_pack", "ammo_box", "smoke_bomb"], "dc": 1},
		{"text": "버려진 수레 밑에 나무 상자가 숨겨져 있습니다. 못이 헐겁게 박혀 있습니다.", "pool": ["canned_food", "matches", "rope"], "dc": -1},
	]},
	&"noise_trap": {"kind": &"nature", "scenes": [
		{"text": "낙엽 밑에 줄이 팽팽하게 당겨져 있습니다. 줄 끝에는 빈 병이 여러 개 매달려 있습니다."},
		{"text": "발밑에서 딸깍 소리가 났습니다. 문틀에 걸어 둔 종이 흔들리기 직전입니다.", "dc": 1},
	]},
	&"radio_clue": {"kind": &"people", "scenes": [
		{"text": "버려진 배낭 속에서 휴대용 무전기가 지직거립니다. 누군가 같은 말을 되풀이합니다.", "pool": ["ration_pack", "signal_flare", "ammo_box"], "dc": -1},
		{"text": "전봇대에 매달린 확성기에서 끊긴 구조 방송이 흘러나옵니다.", "pool": ["smoke_bomb", "signal_flare", "canned_food"], "dc": 1},
	]},
	&"abandoned_car": {"kind": &"box", "swap": true, "scenes": [
		{"text": "배달용 승합차가 도랑에 빠져 있습니다. 짐칸 문에 자물쇠가 걸려 있습니다.", "pool": ["canned_food", "water_bottle", "rope"], "dc": 0},
		{"text": "경찰차가 가로등을 들이받고 멈춰 있습니다. 트렁크가 찌그러져 꽉 끼었습니다.", "pool": ["pistol", "ammo_box", "smoke_bomb"], "dc": 1},
		{"text": "먼지 쌓인 소형차입니다. 뒷좌석에 이삿짐이 그대로 실려 있습니다.", "pool": ["matches", "chocolate", "knife"], "dc": -1},
	]},
	&"checkpoint": {"kind": &"site", "swap": true, "cost_choices": [&"trade"], "scenes": [
		{"text": "모래주머니를 쌓은 초소에 불빛이 하나 켜져 있습니다. 그림자가 천천히 오갑니다.", "pool": ["ammo_box", "smoke_bomb"], "dc": 1},
		{"text": "버려진 검문소에서 코 고는 소리가 들립니다. 빈 술병이 굴러다닙니다.", "pool": ["matches", "chocolate"], "dc": -1},
	]},
	&"hunting_trail": {"kind": &"nature", "scenes": [
		{"text": "눌린 풀 위에 털이 붙어 있습니다. 상처 입은 짐승이 지나간 듯합니다.", "dc": -1},
		{"text": "바위 사이로 발자국이 여러 갈래로 갈라집니다. 어느 쪽이 새것인지 알기 어렵습니다.", "pool": ["hide", "hide", "dried_meat"], "dc": 1},
	]},
	&"shrine_camp": {"kind": &"site", "scenes": [
		{"text": "재만 남은 야영지에 접힌 담요가 있습니다. 다시 돌아올 생각이었던 것 같습니다.", "pool": ["canned_food", "bandage", "chocolate"], "dc": 0},
		{"text": "텅 빈 야영지 바닥에 끌린 자국이 있습니다. 짐은 그대로인데 사람만 없습니다.", "pool": ["knife", "rope", "ration_pack"], "dc": 1},
	]},
	&"golden_chest": {"fixed": true},
	&"abandoned_bike": {"kind": &"nature", "swap": true, "scenes": [
		{"text": "진흙에 반쯤 묻힌 자전거가 있습니다. 바퀴살이 부러졌지만 체인은 돌아갑니다.", "dc": 1},
		{"text": "울타리에 기대어 놓은 자전거입니다. 바람만 빠졌을 뿐 생각보다 멀쩡합니다.", "dc": -1},
	]},
	&"guard_post": {"kind": &"site", "swap": true, "scenes": [
		{"text": "문짝이 기울어진 초소입니다. 벽에 근무표가 그대로 붙어 있고 선반은 천으로 덮여 있습니다.", "pool": ["matches", "canned_food", "energy_drink"], "dc": -1},
		{"text": "창살을 덧댄 초소가 길목을 지키고 있습니다. 선반이 벽에 단단히 박혀 있습니다.", "pool": ["ammo_box", "flashlight", "hand_pump"], "dc": 1},
	]},
	&"well_spring": {"kind": &"nature", "scenes": [
		{"text": "마을 터에 돌로 쌓은 우물이 남아 있습니다. 벽에 발을 디딜 홈이 파여 있습니다.", "dc": -1},
		{"text": "우물 안쪽 벽이 미끄럽게 젖어 있습니다. 바닥에서 쇠붙이가 반짝입니다.", "pool": ["knife", "lockpick", "grappling_hook"], "dc": 1},
	]},
	&"signal_flare": {"kind": &"box", "scenes": [
		{"text": "구명조끼 더미 아래 구조대 상자가 묻혀 있습니다. 신호 발사기는 젖어 있습니다.", "dc": 1},
		{"text": "지붕 위 구조 지점에 상자와 신호 발사기가 남아 있습니다. 주변이 훤히 트여 있습니다.", "dc": -1},
	]},
	&"quarantine_crate": {"kind": &"box", "swap": true, "scenes": [
		{"text": "낙하산이 찢긴 구호품 상자가 땅에 박혀 있습니다. 한쪽 봉인이 이미 벌어졌습니다.", "dc": -1},
		{"text": "격리 표식이 세 겹으로 붙은 상자입니다. 안에서 냉각기 소리가 희미하게 들립니다.", "dc": 1},
	]},
}

## 이벤트마다 하나까지 붙는 사정. 설명 밑에 한 줄로 적혀서, 읽으면 무엇이 달라지는지 짐작할 수 있다.
## dc: 목표값, cost: 체력·허기·갈증·정신력 비용의 배수, relic/approach/trap: 확률의 배수, noise: 소리 크기,
## infection: 더해지는 감염, bonus: 물건 후보에서 하나 더, thin: 물건 후보가 이미 없음. 판정이 있는 선택지에만 적용한다.
const TRAITS: Dictionary = {
	&"loose": {"weight": 10, "kinds": [&"box", &"site"], "text": "오래 비바람을 맞아 여기저기 헐거워졌습니다.", "dc": -1, "relic": 0.6},
	&"sturdy": {"weight": 10, "kinds": [&"box", &"site"], "text": "유난히 단단히 막아 두었습니다. 중요한 것이 있는 모양입니다.", "dc": 1, "relic": 1.5, "bonus": true},
	&"watched": {"weight": 9, "kinds": [&"box", &"site", &"people"], "text": "멀지 않은 곳에서 발소리가 들렸다 멈춥니다. 서두른 흔적 덕에 남은 것은 많아 보입니다.", "approach": 1.5, "noise": 1, "bonus": true},
	&"hushed": {"weight": 9, "kinds": [&"box", &"site", &"nature", &"people"], "text": "바람이 세게 불어 작은 소리는 묻힐 것 같습니다.", "approach": 0.5, "noise": -2},
	&"picked": {"weight": 9, "kinds": [&"box", &"site"], "text": "누군가 먼저 다녀간 흔적이 있습니다. 남은 것은 적지만 길은 나 있습니다.", "cost": 0.5, "trap": 0.0, "thin": true},
	&"foul": {"weight": 8, "kinds": [&"box", &"site", &"nature"], "text": "썩은 냄새가 코를 찌릅니다. 그래서 아무도 손대지 못한 것 같습니다.", "infection": 4, "bonus": true},
	&"steep": {"weight": 8, "kinds": [&"nature", &"site"], "text": "땅이 질고 미끄러워 힘이 더 듭니다. 대신 다른 사람의 흔적은 없습니다.", "cost": 1.5, "bonus": true},
	&"gentle": {"weight": 8, "kinds": [&"nature", &"people"], "text": "생각보다 사정이 나아 보입니다.", "dc": -1, "cost": 0.8},
	&"wary": {"weight": 8, "kinds": [&"people"], "text": "어딘가 불안한 기색이 있습니다. 섣불리 움직이면 안 될 것 같습니다.", "dc": 1, "relic": 1.6, "bonus": true},
}

## 값이 비슷해서 서로 바꿔도 되는 물건.
const SWAP_GROUPS: Array = [
	["canned_food", "dried_meat"], ["bandage", "painkiller", "disinfectant"], ["medkit", "antibiotics", "syringe"],
	["scrap_metal", "duct_tape", "rope", "cloth"], ["crowbar", "knife"], ["signal_flare", "smoke_bomb"], ["matches", "flint"],
]


## 처음부터 있던 표에 추가 이벤트를 합친다.
static func merge_events(base: Dictionary) -> Dictionary:
	var merged: Dictionary = {}
	for id: StringName in base:
		merged[id] = (base[id] as Dictionary).merged(BASE_EXTRAS.get(id, {}))
	for table: Dictionary in [EVENTS, EventStory.EVENTS]:
		for id: StringName in table:
			merged[id] = (table[id] as Dictionary).merged({"id": id})
	return merged


## 이벤트에 적힌 check, terrains를 따로 있는 표에 합친다.
static func merge_field(base: Dictionary, field: String) -> Dictionary:
	var merged: Dictionary = base.duplicate()
	for table: Dictionary in [EVENTS, EventStory.EVENTS]:
		for id: StringName in table:
			if (table[id] as Dictionary).has(field):
				merged[id] = table[id][field]
	return merged
