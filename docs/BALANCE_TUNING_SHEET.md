# WildCamp

<!-- WILDCAMP-SETTINGS-1 -->
<!-- WILDCAMP-VALUES-3 -->
"지금 값" 칸만 고쳐서 관리자 화면의 '파일 열기'로 불러오세요. 기본값과 경로 칸은 그대로 두세요. 성공 확률의 -1은 주사위로 정한다는 뜻입니다.

## 이벤트

| 항목 | 지금 값 | 기본값 | 경로 |
|---|---|---|---|
| 지도에 보이는 이벤트(칸당 %) | 12 | 12 | tile_event_pct |
| 표시 없는 칸의 숨은 이벤트(%) | 10 | 10 | hidden_event_pct |
| 같은 이벤트의 수치 변화 폭(%) | 30 | 30 | event_vary_pct |
| 황금 상자가 놓일 확률(%) | 0.3 | 0.3 | golden_chest_pct |
| 몰려올 때 숨기 성공(%) | 70 | 70 | horde_hide_pct |
| 흔적 1당 숨기 감소(%) | 5 | 5 | horde_trace_pct |
| 방어 태세에서 전투가 날 확률(%) | 50 | 50 | horde_defend_combat_pct |
| 방어 태세 전투의 적 체력(%) | 75 | 75 | horde_defend_hp_pct |
| 방어 태세 승리의 추가 전리품 | 1 | 1 | horde_loot_extra |
| 황금 상자 · 나오는 비중 | 0 | 0 | event/golden_chest/weight |
| 황금 상자 · 황금 상자를 연다 · 유물 확률(%) | 100 | 100 | event/golden_chest/choices/safe/relic |
| 황금 상자 · 황금 상자를 연다 · 모두 얻는 물건 | medkit, ammo_box, energy_drink | medkit, ammo_box, energy_drink | event/golden_chest/choices/safe/reward/cards |
| 황금 상자 · 황금 상자를 연다 · 이 중 하나 | shotgun, hunting_rifle, mutation_sample | shotgun, hunting_rifle, mutation_sample | event/golden_chest/choices/safe/reward/pool |
| 버려진 자전거 · 나오는 비중 | 14 | 14 | event/abandoned_bike/weight |
| 버려진 자전거 · 판정에 쓰는 스탯 | agility | agility | check/abandoned_bike/stat |
| 버려진 자전거 · 판정 목표 | 7 | 7 | check/abandoned_bike/dc |
| 버려진 자전거 · 성공 확률(%) | -1 | -1 | check/abandoned_bike/success_pct |
| 버려진 자전거 · 바퀴를 고쳐 타고 간다 · 행동력 | 2 | 2 | event/abandoned_bike/choices/repair/effect/ap |
| 버려진 자전거 · 바퀴를 고쳐 타고 간다 · 쓰는 물건 · 덕트 테이프 | 1 | 1 | event/abandoned_bike/choices/repair/items/duct_tape |
| 버려진 자전거 · 바퀴를 고쳐 타고 간다 · 쓰는 물건 · 고철 | 1 | 1 | event/abandoned_bike/choices/repair/items/scrap_metal |
| 버려진 자전거 · 바퀴를 고쳐 타고 간다 · 쓰는 물건 · 하나만 있으면 됨 (1 = 예, 0 = 모두 필요) | 1 | 1 | event/abandoned_bike/choices/repair/items_any |
| 버려진 자전거 · 휜 채로 타고 달린다 · 행동력 | 1 | 1 | event/abandoned_bike/choices/risky/effect/ap |
| 버려진 자전거 · 휜 채로 타고 달린다 · 소음 | 1 | 1 | event/abandoned_bike/choices/risky/effect/noise |
| 버려진 자전거 · 휜 채로 타고 달린다 · 모두 얻는 물건 | water_bottle | water_bottle | event/abandoned_bike/choices/risky/reward/cards |
| 버려진 자전거 · 쓸 만한 부품을 떼어 낸다 · 체력 | -2 | -2 | event/abandoned_bike/choices/strip/effect/hp |
| 버려진 자전거 · 쓸 만한 부품을 떼어 낸다 · 모두 얻는 물건 | scrap_metal | scrap_metal | event/abandoned_bike/choices/strip/reward/cards |
| 버려진 자전거 · 쓸 만한 부품을 떼어 낸다 · 이 중 하나 | rope, duct_tape | rope, duct_tape | event/abandoned_bike/choices/strip/reward/pool |
| 빈 초소 · 나오는 비중 | 12 | 12 | event/guard_post/weight |
| 빈 초소 · 판정에 쓰는 스탯 | investigation | investigation | check/guard_post/stat |
| 빈 초소 · 판정 목표 | 6 | 6 | check/guard_post/dc |
| 빈 초소 · 성공 확률(%) | -1 | -1 | check/guard_post/success_pct |
| 빈 초소 · 판정에 더하는 물건 · 횃불 | 2 | 2 | check/guard_post/items/torch |
| 빈 초소 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | check/guard_post/items/crowbar |
| 빈 초소 · 문을 걸고 잠깐 눈을 붙인다 · 정신력 | 10 | 10 | event/guard_post/choices/nap/effect/stress |
| 빈 초소 · 문을 걸고 잠깐 눈을 붙인다 · 행동력 | 1 | 1 | event/guard_post/choices/nap/effect/ap |
| 빈 초소 · 문을 걸고 잠깐 눈을 붙인다 · 적이 다가올 확률(%) | 20 | 20 | event/guard_post/choices/nap/approach |
| 빈 초소 · 선반을 샅샅이 뒤진다 · 체력 | -2 | -2 | event/guard_post/choices/risky/effect/hp |
| 빈 초소 · 선반을 샅샅이 뒤진다 · 소음 | 1 | 1 | event/guard_post/choices/risky/effect/noise |
| 빈 초소 · 선반을 샅샅이 뒤진다 · 유물 확률(%) | 10 | 10 | event/guard_post/choices/risky/relic |
| 빈 초소 · 선반을 샅샅이 뒤진다 · 모두 얻는 물건 | matches | matches | event/guard_post/choices/risky/reward/cards |
| 빈 초소 · 선반을 샅샅이 뒤진다 · 이 중 하나 | energy_drink, hand_pump, torch | energy_drink, hand_pump, torch | event/guard_post/choices/risky/reward/pool |
| 보급품 캐시 · 나오는 비중 | 30 | 30 | event/supply_cache/weight |
| 보급품 캐시 · 판정에 쓰는 스탯 | investigation | investigation | check/supply_cache/stat |
| 보급품 캐시 · 판정 목표 | 7 | 7 | check/supply_cache/dc |
| 보급품 캐시 · 성공 확률(%) | -1 | -1 | check/supply_cache/success_pct |
| 보급품 캐시 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | check/supply_cache/items/crowbar |
| 보급품 캐시 · 판정에 더하는 물건 · 자물쇠따개 | 2 | 2 | check/supply_cache/items/lockpick |
| 보급품 캐시 · 판정에 더하는 물건 · 만능 공구 | 2 | 2 | check/supply_cache/items/multitool |
| 보급품 캐시 · 열어본다 · 체력 | -5 | -5 | event/supply_cache/choices/risky/effect/hp |
| 보급품 캐시 · 열어본다 · 소음 | 1 | 1 | event/supply_cache/choices/risky/effect/noise |
| 보급품 캐시 · 열어본다 · 유물 확률(%) | 20 | 20 | event/supply_cache/choices/risky/relic |
| 보급품 캐시 · 열어본다 · 적이 다가올 확률(%) | 45 | 45 | event/supply_cache/choices/risky/approach |
| 보급품 캐시 · 열어본다 · 함정 확률(%) | 5 | 5 | event/supply_cache/choices/risky/trap/chance |
| 보급품 캐시 · 열어본다 · 모두 얻는 물건 | bandage, canned_food | bandage, canned_food | event/supply_cache/choices/risky/reward/cards |
| 보급품 캐시 · 열어본다 · 이 중 하나 | water_bottle, ration_pack, medkit, knife | water_bottle, ration_pack, medkit, knife | event/supply_cache/choices/risky/reward/pool |
| 소음 함정 · 나오는 비중 | 15 | 15 | event/noise_trap/weight |
| 소음 함정 · 판정에 쓰는 스탯 | finesse | finesse | check/noise_trap/stat |
| 소음 함정 · 판정 목표 | 6 | 6 | check/noise_trap/dc |
| 소음 함정 · 성공 확률(%) | -1 | -1 | check/noise_trap/success_pct |
| 소음 함정 · 판정에 더하는 물건 · 자물쇠따개 | 3 | 3 | check/noise_trap/items/lockpick |
| 소음 함정 · 판정에 더하는 물건 · 단검 | 2 | 2 | check/noise_trap/items/knife |
| 소음 함정 · 판정에 더하는 물건 · 조잡한 고철 칼 | 1 | 1 | check/noise_trap/items/scrap_knife |
| 소음 함정 · 숨을 죽이고 철사를 푼다 · 정신력 | -5 | -5 | event/noise_trap/choices/risky/effect/stress |
| 소음 함정 · 숨을 죽이고 철사를 푼다 · 모두 얻는 물건 | snare | snare | event/noise_trap/choices/risky/reward/cards |
| 비상 무전 · 나오는 비중 | 18 | 18 | event/radio_clue/weight |
| 비상 무전 · 판정에 쓰는 스탯 | investigation | investigation | check/radio_clue/stat |
| 비상 무전 · 판정 목표 | 8 | 8 | check/radio_clue/dc |
| 비상 무전 · 성공 확률(%) | -1 | -1 | check/radio_clue/success_pct |
| 비상 무전 · 판정에 더하는 물건 · 고철 | 1 | 1 | check/radio_clue/items/scrap_metal |
| 비상 무전 · 판정에 더하는 물건 · 덕트 테이프 | 2 | 2 | check/radio_clue/items/duct_tape |
| 비상 무전 · 응답을 보낸다 · 소음 | 2 | 2 | event/radio_clue/choices/risky/effect/noise |
| 비상 무전 · 응답을 보낸다 · 유물 확률(%) | 20 | 20 | event/radio_clue/choices/risky/relic |
| 비상 무전 · 응답을 보낸다 · 모두 얻는 물건 | radio_clue, chocolate | radio_clue, chocolate | event/radio_clue/choices/risky/reward/cards |
| 비상 무전 · 응답을 보낸다 · 이 중 하나 | signal_flare, smoke_bomb, ammo_box | signal_flare, smoke_bomb, ammo_box | event/radio_clue/choices/risky/reward/pool |
| 비상 무전 · 안테나를 고쳐 조용히 교신한다 · 소음 | 1 | 1 | event/radio_clue/choices/repair/effect/noise |
| 비상 무전 · 안테나를 고쳐 조용히 교신한다 · 유물 확률(%) | 25 | 25 | event/radio_clue/choices/repair/relic |
| 비상 무전 · 안테나를 고쳐 조용히 교신한다 · 쓰는 물건 · 덕트 테이프 | 1 | 1 | event/radio_clue/choices/repair/items/duct_tape |
| 비상 무전 · 안테나를 고쳐 조용히 교신한다 · 모두 얻는 물건 | radio_clue, chocolate | radio_clue, chocolate | event/radio_clue/choices/repair/reward/cards |
| 비상 무전 · 안테나를 고쳐 조용히 교신한다 · 이 중 하나 | signal_flare | signal_flare | event/radio_clue/choices/repair/reward/pool |
| 비상 무전 · 듣기만 하고 받아 적는다 · 모두 얻는 물건 | radio_clue | radio_clue | event/radio_clue/choices/safe/reward/cards |
| 방치 차량 · 나오는 비중 | 22 | 22 | event/abandoned_car/weight |
| 방치 차량 · 판정에 쓰는 스탯 | strength | strength | check/abandoned_car/stat |
| 방치 차량 · 판정 목표 | 8 | 8 | check/abandoned_car/dc |
| 방치 차량 · 성공 확률(%) | -1 | -1 | check/abandoned_car/success_pct |
| 방치 차량 · 판정에 더하는 물건 · 지렛대 | 3 | 3 | check/abandoned_car/items/crowbar |
| 방치 차량 · 판정에 더하는 물건 · 도끼 | 2 | 2 | check/abandoned_car/items/axe |
| 방치 차량 · 판정에 더하는 물건 · 쇠파이프 | 2 | 2 | check/abandoned_car/items/iron_pipe |
| 방치 차량 · 판정에 더하는 물건 · 밧줄 | 1 | 1 | check/abandoned_car/items/rope |
| 방치 차량 · 트렁크를 힘으로 연다 · 체력 | -5 | -5 | event/abandoned_car/choices/risky/effect/hp |
| 방치 차량 · 트렁크를 힘으로 연다 · 소음 | 2 | 2 | event/abandoned_car/choices/risky/effect/noise |
| 방치 차량 · 트렁크를 힘으로 연다 · 유물 확률(%) | 10 | 10 | event/abandoned_car/choices/risky/relic |
| 방치 차량 · 트렁크를 힘으로 연다 · 적이 다가올 확률(%) | 15 | 15 | event/abandoned_car/choices/risky/approach |
| 방치 차량 · 트렁크를 힘으로 연다 · 함정 확률(%) | 6 | 6 | event/abandoned_car/choices/risky/trap/chance |
| 방치 차량 · 트렁크를 힘으로 연다 · 모두 얻는 물건 | duct_tape, scrap_metal | duct_tape, scrap_metal | event/abandoned_car/choices/risky/reward/cards |
| 방치 차량 · 트렁크를 힘으로 연다 · 이 중 하나 | crowbar, axe, torch | crowbar, axe, torch | event/abandoned_car/choices/risky/reward/pool |
| 방치 차량 · 지렛대로 조용히 연다 · 행동력 | 1 | 1 | event/abandoned_car/choices/pry/effect/ap |
| 방치 차량 · 지렛대로 조용히 연다 · 소음 | 1 | 1 | event/abandoned_car/choices/pry/effect/noise |
| 방치 차량 · 지렛대로 조용히 연다 · 함정 확률(%) | 6 | 6 | event/abandoned_car/choices/pry/trap/chance |
| 방치 차량 · 지렛대로 조용히 연다 · 필요한 물건 · 지렛대 | 1 | 1 | event/abandoned_car/choices/pry/needs/crowbar |
| 방치 차량 · 지렛대로 조용히 연다 · 모두 얻는 물건 | duct_tape, scrap_metal, flashlight | duct_tape, scrap_metal, flashlight | event/abandoned_car/choices/pry/reward/cards |
| 방치 차량 · 지렛대로 조용히 연다 · 이 중 하나 | rope, matches, scrap_metal | rope, matches, scrap_metal | event/abandoned_car/choices/pry/reward/pool |
| 방치 차량 · 차를 통째로 뜯어낸다 · 판정에 쓰는 스탯 | - | - | event/abandoned_car/choices/gamble/stat |
| 방치 차량 · 차를 통째로 뜯어낸다 · 판정 목표 | 11 | 11 | event/abandoned_car/choices/gamble/dc |
| 방치 차량 · 차를 통째로 뜯어낸다 · 성공 확률(%) | -1 | -1 | event/abandoned_car/choices/gamble/success_pct |
| 방치 차량 · 차를 통째로 뜯어낸다 · 체력 | -20 | -20 | event/abandoned_car/choices/gamble/effect/hp |
| 방치 차량 · 차를 통째로 뜯어낸다 · 행동력 | -1 | -1 | event/abandoned_car/choices/gamble/effect/ap |
| 방치 차량 · 차를 통째로 뜯어낸다 · 소음 | 3 | 3 | event/abandoned_car/choices/gamble/effect/noise |
| 방치 차량 · 차를 통째로 뜯어낸다 · 유물 확률(%) | 25 | 25 | event/abandoned_car/choices/gamble/relic |
| 방치 차량 · 차를 통째로 뜯어낸다 · 적이 다가올 확률(%) | 30 | 30 | event/abandoned_car/choices/gamble/approach |
| 방치 차량 · 차를 통째로 뜯어낸다 · 모두 얻는 물건 | ammo_box, duct_tape, scrap_metal | ammo_box, duct_tape, scrap_metal | event/abandoned_car/choices/gamble/reward/cards |
| 방치 차량 · 차를 통째로 뜯어낸다 · 이 중 하나 | pistol, shotgun, hunting_rifle, medkit | pistol, shotgun, hunting_rifle, medkit | event/abandoned_car/choices/gamble/reward/pool |
| 방치 차량 · 열지 않고 겉만 살핀다 · 모두 얻는 물건 | scrap_metal | scrap_metal | event/abandoned_car/choices/safe/reward/cards |
| 검문소 잔해 · 나오는 비중 | 16 | 16 | event/checkpoint/weight |
| 검문소 잔해 · 판정에 쓰는 스탯 | agility | agility | check/checkpoint/stat |
| 검문소 잔해 · 판정 목표 | 8 | 8 | check/checkpoint/dc |
| 검문소 잔해 · 성공 확률(%) | -1 | -1 | check/checkpoint/success_pct |
| 검문소 잔해 · 판정에 더하는 물건 · 연막탄 | 2 | 2 | check/checkpoint/items/smoke_bomb |
| 검문소 잔해 · 판정에 더하는 물건 · 단검 | 1 | 1 | check/checkpoint/items/knife |
| 검문소 잔해 · 안쪽 막사로 숨어든다 · 체력 | -5 | -5 | event/checkpoint/choices/risky/effect/hp |
| 검문소 잔해 · 안쪽 막사로 숨어든다 · 정신력 | -6 | -6 | event/checkpoint/choices/risky/effect/stress |
| 검문소 잔해 · 안쪽 막사로 숨어든다 · 소음 | 1 | 1 | event/checkpoint/choices/risky/effect/noise |
| 검문소 잔해 · 안쪽 막사로 숨어든다 · 유물 확률(%) | 20 | 20 | event/checkpoint/choices/risky/relic |
| 검문소 잔해 · 안쪽 막사로 숨어든다 · 모두 얻는 물건 | medkit, ration_pack | medkit, ration_pack | event/checkpoint/choices/risky/reward/cards |
| 검문소 잔해 · 먹을 것을 건네고 바꾼다 · 쓰는 물건 · 육포 | 1 | 1 | event/checkpoint/choices/trade/items/dried_meat |
| 검문소 잔해 · 먹을 것을 건네고 바꾼다 · 쓰는 물건 · 조리된 고기 | 1 | 1 | event/checkpoint/choices/trade/items/cooked_meat |
| 검문소 잔해 · 먹을 것을 건네고 바꾼다 · 쓰는 물건 · 통조림 | 1 | 1 | event/checkpoint/choices/trade/items/canned_food |
| 검문소 잔해 · 먹을 것을 건네고 바꾼다 · 쓰는 물건 · 전투식량 | 1 | 1 | event/checkpoint/choices/trade/items/ration_pack |
| 검문소 잔해 · 먹을 것을 건네고 바꾼다 · 쓰는 물건 · 하나만 있으면 됨 (1 = 예, 0 = 모두 필요) | 1 | 1 | event/checkpoint/choices/trade/items_any |
| 검문소 잔해 · 먹을 것을 건네고 바꾼다 · 모두 얻는 물건 | medkit | medkit | event/checkpoint/choices/trade/reward/cards |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 판정에 쓰는 스탯 | - | - | event/checkpoint/choices/gamble/stat |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 판정 목표 | 8 | 8 | event/checkpoint/choices/gamble/dc |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 성공 확률(%) | -1 | -1 | event/checkpoint/choices/gamble/success_pct |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 체력 | -4 | -4 | event/checkpoint/choices/gamble/effect/hp |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 정신력 | -12 | -12 | event/checkpoint/choices/gamble/effect/stress |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 행동력 | -1 | -1 | event/checkpoint/choices/gamble/effect/ap |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 소음 | 1 | 1 | event/checkpoint/choices/gamble/effect/noise |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 유물 확률(%) | 30 | 30 | event/checkpoint/choices/gamble/relic |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 모두 얻는 물건 | ammo_box, medkit, ration_pack | ammo_box, medkit, ration_pack | event/checkpoint/choices/gamble/reward/cards |
| 검문소 잔해 · 잠긴 무기고를 턴다 · 이 중 하나 | pistol, shotgun, hunting_rifle | pistol, shotgun, hunting_rifle | event/checkpoint/choices/gamble/reward/pool |
| 검문소 잔해 · 바깥 초소만 훑고 돌아간다 · 모두 얻는 물건 | bandage | bandage | event/checkpoint/choices/safe/reward/cards |
| 동물 흔적 · 나오는 비중 | 18 | 18 | event/hunting_trail/weight |
| 동물 흔적 · 판정에 쓰는 스탯 | agility | agility | check/hunting_trail/stat |
| 동물 흔적 · 판정 목표 | 7 | 7 | check/hunting_trail/dc |
| 동물 흔적 · 성공 확률(%) | -1 | -1 | check/hunting_trail/success_pct |
| 동물 흔적 · 판정에 더하는 물건 · 덫 | 3 | 3 | check/hunting_trail/items/snare |
| 동물 흔적 · 판정에 더하는 물건 · 창 | 1 | 1 | check/hunting_trail/items/spear |
| 동물 흔적 · 끝까지 쫓는다 · 체력 | -5 | -5 | event/hunting_trail/choices/risky/effect/hp |
| 동물 흔적 · 끝까지 쫓는다 · 모두 얻는 물건 | dried_meat, dried_meat | dried_meat, dried_meat | event/hunting_trail/choices/risky/reward/cards |
| 동물 흔적 · 굴속까지 쫓아 들어간다 · 판정에 쓰는 스탯 | - | - | event/hunting_trail/choices/gamble/stat |
| 동물 흔적 · 굴속까지 쫓아 들어간다 · 판정 목표 | 10 | 10 | event/hunting_trail/choices/gamble/dc |
| 동물 흔적 · 굴속까지 쫓아 들어간다 · 성공 확률(%) | -1 | -1 | event/hunting_trail/choices/gamble/success_pct |
| 동물 흔적 · 굴속까지 쫓아 들어간다 · 행동력 | -1 | -1 | event/hunting_trail/choices/gamble/effect/ap |
| 동물 흔적 · 굴속까지 쫓아 들어간다 · 유물 확률(%) | 20 | 20 | event/hunting_trail/choices/gamble/relic |
| 동물 흔적 · 굴속까지 쫓아 들어간다 · 모두 얻는 물건 | dried_meat, dried_meat, dried_meat, hide, hide | dried_meat, dried_meat, dried_meat, hide, hide | event/hunting_trail/choices/gamble/reward/cards |
| 동물 흔적 · 굴속까지 쫓아 들어간다 · 이 중 하나 | winter_coat, hunting_rifle, axe | winter_coat, hunting_rifle, axe | event/hunting_trail/choices/gamble/reward/pool |
| 동물 흔적 · 덫을 놓고 기다린다 · 행동력 | -1 | -1 | event/hunting_trail/choices/ambush/effect/ap |
| 동물 흔적 · 덫을 놓고 기다린다 · 남는 흔적 | 1 | 1 | event/hunting_trail/choices/ambush/effect/traces |
| 동물 흔적 · 덫을 놓고 기다린다 · 필요한 물건 · 덫 | 1 | 1 | event/hunting_trail/choices/ambush/needs/snare |
| 동물 흔적 · 덫을 놓고 기다린다 · 모두 얻는 물건 | dried_meat, dried_meat | dried_meat, dried_meat | event/hunting_trail/choices/ambush/reward/cards |
| 동물 흔적 · 주변만 가볍게 둘러본다 · 모두 얻는 물건 | wild_berry | wild_berry | event/hunting_trail/choices/safe/reward/cards |
| 야영지 흔적 · 나오는 비중 | 15 | 15 | event/shrine_camp/weight |
| 야영지 흔적 · 판정에 쓰는 스탯 | willpower | willpower | check/shrine_camp/stat |
| 야영지 흔적 · 판정 목표 | 6 | 6 | check/shrine_camp/dc |
| 야영지 흔적 · 성공 확률(%) | -1 | -1 | check/shrine_camp/success_pct |
| 야영지 흔적 · 판정에 더하는 물건 · 횃불 | 2 | 2 | check/shrine_camp/items/torch |
| 야영지 흔적 · 판정에 더하는 물건 · 초콜릿 | 1 | 1 | check/shrine_camp/items/chocolate |
| 야영지 흔적 · 판정에 더하는 물건 · 손전등 | 1 | 1 | check/shrine_camp/items/flashlight |
| 야영지 흔적 · 남은 짐을 뒤진다 · 정신력 | -5 | -5 | event/shrine_camp/choices/risky/effect/stress |
| 야영지 흔적 · 남은 짐을 뒤진다 · 감염 | 3 | 3 | event/shrine_camp/choices/risky/effect/infection |
| 야영지 흔적 · 남은 짐을 뒤진다 · 유물 확률(%) | 15 | 15 | event/shrine_camp/choices/risky/relic |
| 야영지 흔적 · 남은 짐을 뒤진다 · 적이 다가올 확률(%) | 10 | 10 | event/shrine_camp/choices/risky/approach |
| 야영지 흔적 · 남은 짐을 뒤진다 · 모두 얻는 물건 | matches, cloth | matches, cloth | event/shrine_camp/choices/risky/reward/cards |
| 야영지 흔적 · 남은 짐을 뒤진다 · 이 중 하나 | torch, canned_food, tent | torch, canned_food, tent | event/shrine_camp/choices/risky/reward/pool |
| 야영지 흔적 · 모닥불을 되살려 쉰다 · 체력 | 10 | 10 | event/shrine_camp/choices/fire/effect/hp |
| 야영지 흔적 · 모닥불을 되살려 쉰다 · 남는 흔적 | 1 | 1 | event/shrine_camp/choices/fire/effect/traces |
| 야영지 흔적 · 모닥불을 되살려 쉰다 · 쓰는 물건 · 나뭇가지 | 1 | 1 | event/shrine_camp/choices/fire/items/branch |
| 야영지 흔적 · 모닥불을 되살려 쉰다 · 쓰는 물건 · 불씨 종류 | 1 | 1 | event/shrine_camp/choices/fire/items/@fire |
| 야영지 흔적 · 모닥불을 되살려 쉰다 · 쓰는 물건 · 하나만 있으면 됨 (1 = 예, 0 = 모두 필요) | 0 | 0 | event/shrine_camp/choices/fire/items_any |
| 오래된 우물 · 나오는 비중 | 15 | 15 | event/well_spring/weight |
| 오래된 우물 · 판정에 쓰는 스탯 | agility | agility | check/well_spring/stat |
| 오래된 우물 · 판정 목표 | 7 | 7 | check/well_spring/dc |
| 오래된 우물 · 성공 확률(%) | -1 | -1 | check/well_spring/success_pct |
| 오래된 우물 · 판정에 더하는 물건 · 밧줄 | 3 | 3 | check/well_spring/items/rope |
| 오래된 우물 · 우물 안으로 내려간다 · 체력 | -5 | -5 | event/well_spring/choices/risky/effect/hp |
| 오래된 우물 · 우물 안으로 내려간다 · 감염 | 4 | 4 | event/well_spring/choices/risky/effect/infection |
| 오래된 우물 · 우물 안으로 내려간다 · 모두 얻는 물건 | water_bottle, purification_tablet | water_bottle, purification_tablet | event/well_spring/choices/risky/reward/cards |
| 오래된 우물 · 우물 안으로 내려간다 · 이 중 하나 | water_bottle, rope, grappling_hook | water_bottle, rope, grappling_hook | event/well_spring/choices/risky/reward/pool |
| 오래된 우물 · 밧줄로 두레박을 내린다 · 체력 | -2 | -2 | event/well_spring/choices/bucket/effect/hp |
| 오래된 우물 · 밧줄로 두레박을 내린다 · 필요한 물건 · 밧줄 | 1 | 1 | event/well_spring/choices/bucket/needs/rope |
| 오래된 우물 · 밧줄로 두레박을 내린다 · 모두 얻는 물건 | water_bottle | water_bottle | event/well_spring/choices/bucket/reward/cards |
| 오래된 우물 · 고인 윗물만 떠 마신다 · 갈증 | 15 | 15 | event/well_spring/choices/safe/effect/thirst |
| 오래된 우물 · 고인 윗물만 떠 마신다 · 감염 | 1 | 1 | event/well_spring/choices/safe/effect/infection |
| 구조대 상자 · 나오는 비중 | 14 | 14 | event/signal_flare/weight |
| 구조대 상자 · 판정에 쓰는 스탯 | finesse | finesse | check/signal_flare/stat |
| 구조대 상자 · 판정 목표 | 6 | 6 | check/signal_flare/dc |
| 구조대 상자 · 성공 확률(%) | -1 | -1 | check/signal_flare/success_pct |
| 구조대 상자 · 판정에 더하는 물건 · 부싯돌 | 1 | 1 | check/signal_flare/items/flint |
| 구조대 상자 · 판정에 더하는 물건 · 성냥 | 2 | 2 | check/signal_flare/items/matches |
| 구조대 상자 · 상자를 열어본다 · 체력 | -1 | -1 | event/signal_flare/choices/open/effect/hp |
| 구조대 상자 · 상자를 열어본다 · 함정 확률(%) | 3 | 3 | event/signal_flare/choices/open/trap/chance |
| 구조대 상자 · 상자를 열어본다 · 모두 얻는 물건 | signal_flare | signal_flare | event/signal_flare/choices/open/reward/cards |
| 구조대 상자 · 발사기로 신호를 쏜다 · 소음 | 2 | 2 | event/signal_flare/choices/risky/effect/noise |
| 구조대 상자 · 발사기로 신호를 쏜다 · 유물 확률(%) | 15 | 15 | event/signal_flare/choices/risky/relic |
| 구조대 상자 · 발사기로 신호를 쏜다 · 모두 얻는 물건 | radio_clue, ration_pack | radio_clue, ration_pack | event/signal_flare/choices/risky/reward/cards |
| 구조대 상자 · 신호탄을 모두 쏘아 보급을 부른다 · 판정에 쓰는 스탯 | - | - | event/signal_flare/choices/gamble/stat |
| 구조대 상자 · 신호탄을 모두 쏘아 보급을 부른다 · 판정 목표 | 8 | 8 | event/signal_flare/choices/gamble/dc |
| 구조대 상자 · 신호탄을 모두 쏘아 보급을 부른다 · 성공 확률(%) | -1 | -1 | event/signal_flare/choices/gamble/success_pct |
| 구조대 상자 · 신호탄을 모두 쏘아 보급을 부른다 · 체력 | -4 | -4 | event/signal_flare/choices/gamble/effect/hp |
| 구조대 상자 · 신호탄을 모두 쏘아 보급을 부른다 · 정신력 | -6 | -6 | event/signal_flare/choices/gamble/effect/stress |
| 구조대 상자 · 신호탄을 모두 쏘아 보급을 부른다 · 소음 | 3 | 3 | event/signal_flare/choices/gamble/effect/noise |
| 구조대 상자 · 신호탄을 모두 쏘아 보급을 부른다 · 유물 확률(%) | 25 | 25 | event/signal_flare/choices/gamble/relic |
| 구조대 상자 · 신호탄을 모두 쏘아 보급을 부른다 · 모두 얻는 물건 | ration_pack, medkit, ammo_box, antibiotics | ration_pack, medkit, ammo_box, antibiotics | event/signal_flare/choices/gamble/reward/cards |
| 구조대 상자 · 신호탄을 모두 쏘아 보급을 부른다 · 이 중 하나 | ration_pack, syringe, pistol | ration_pack, syringe, pistol | event/signal_flare/choices/gamble/reward/pool |
| 구호품 낙하 · 나오는 비중 | 14 | 14 | event/quarantine_crate/weight |
| 구호품 낙하 · 판정에 쓰는 스탯 | medicine | medicine | check/quarantine_crate/stat |
| 구호품 낙하 · 판정 목표 | 7 | 7 | check/quarantine_crate/dc |
| 구호품 낙하 · 성공 확률(%) | -1 | -1 | check/quarantine_crate/success_pct |
| 구호품 낙하 · 판정에 더하는 물건 · 구급상자 | 3 | 3 | check/quarantine_crate/items/medkit |
| 구호품 낙하 · 판정에 더하는 물건 · 항생제 | 2 | 2 | check/quarantine_crate/items/antibiotics |
| 구호품 낙하 · 판정에 더하는 물건 · 붕대 | 1 | 1 | check/quarantine_crate/items/bandage |
| 구호품 낙하 · 봉인을 뜯고 열어본다 · 체력 | -5 | -5 | event/quarantine_crate/choices/risky/effect/hp |
| 구호품 낙하 · 봉인을 뜯고 열어본다 · 감염 | 8 | 8 | event/quarantine_crate/choices/risky/effect/infection |
| 구호품 낙하 · 봉인을 뜯고 열어본다 · 소음 | 1 | 1 | event/quarantine_crate/choices/risky/effect/noise |
| 구호품 낙하 · 봉인을 뜯고 열어본다 · 유물 확률(%) | 20 | 20 | event/quarantine_crate/choices/risky/relic |
| 구호품 낙하 · 봉인을 뜯고 열어본다 · 함정 확률(%) | 8 | 8 | event/quarantine_crate/choices/risky/trap/chance |
| 구호품 낙하 · 봉인을 뜯고 열어본다 · 모두 얻는 물건 | antibiotics, medkit | antibiotics, medkit | event/quarantine_crate/choices/risky/reward/cards |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 판정에 쓰는 스탯 | - | - | event/quarantine_crate/choices/gamble/stat |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 판정 목표 | 8 | 8 | event/quarantine_crate/choices/gamble/dc |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 성공 확률(%) | -1 | -1 | event/quarantine_crate/choices/gamble/success_pct |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 체력 | -8 | -8 | event/quarantine_crate/choices/gamble/effect/hp |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 감염 | 14 | 14 | event/quarantine_crate/choices/gamble/effect/infection |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 소음 | 2 | 2 | event/quarantine_crate/choices/gamble/effect/noise |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 유물 확률(%) | 30 | 30 | event/quarantine_crate/choices/gamble/relic |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 함정 확률(%) | 8 | 8 | event/quarantine_crate/choices/gamble/trap/chance |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 모두 얻는 물건 | medkit, antibiotics, syringe, antibiotics | medkit, antibiotics, syringe, antibiotics | event/quarantine_crate/choices/gamble/reward/cards |
| 구호품 낙하 · 맨손으로 냉장함까지 부순다 · 이 중 하나 | medkit, syringe, ration_pack | medkit, syringe, ration_pack | event/quarantine_crate/choices/gamble/reward/pool |
| 구호품 낙하 · 소독하고 천천히 연다 · 체력 | -2 | -2 | event/quarantine_crate/choices/clean/effect/hp |
| 구호품 낙하 · 소독하고 천천히 연다 · 감염 | 2 | 2 | event/quarantine_crate/choices/clean/effect/infection |
| 구호품 낙하 · 소독하고 천천히 연다 · 소음 | 1 | 1 | event/quarantine_crate/choices/clean/effect/noise |
| 구호품 낙하 · 소독하고 천천히 연다 · 함정 확률(%) | 8 | 8 | event/quarantine_crate/choices/clean/trap/chance |
| 구호품 낙하 · 소독하고 천천히 연다 · 쓰는 물건 · 소독약 | 1 | 1 | event/quarantine_crate/choices/clean/items/disinfectant |
| 구호품 낙하 · 소독하고 천천히 연다 · 모두 얻는 물건 | antibiotics, medkit | antibiotics, medkit | event/quarantine_crate/choices/clean/reward/cards |
| 멈춘 자판기 · 나오는 비중 | 11 | 11 | event/vending_machine/weight |
| 멈춘 자판기 · 판정에 쓰는 스탯 | strength | strength | check/vending_machine/stat |
| 멈춘 자판기 · 판정 목표 | 6 | 6 | check/vending_machine/dc |
| 멈춘 자판기 · 성공 확률(%) | -1 | -1 | check/vending_machine/success_pct |
| 멈춘 자판기 · 판정에 더하는 물건 · 지렛대 | 3 | 3 | check/vending_machine/items/crowbar |
| 멈춘 자판기 · 판정에 더하는 물건 · 도끼 | 2 | 2 | check/vending_machine/items/axe |
| 멈춘 자판기 · 흔들어 넘어뜨린다 · 체력 | -5 | -5 | event/vending_machine/choices/risky/effect/hp |
| 멈춘 자판기 · 흔들어 넘어뜨린다 · 소음 | 2 | 2 | event/vending_machine/choices/risky/effect/noise |
| 멈춘 자판기 · 흔들어 넘어뜨린다 · 유물 확률(%) | 8 | 8 | event/vending_machine/choices/risky/relic |
| 멈춘 자판기 · 흔들어 넘어뜨린다 · 모두 얻는 물건 | water_bottle, chocolate | water_bottle, chocolate | event/vending_machine/choices/risky/reward/cards |
| 멈춘 자판기 · 흔들어 넘어뜨린다 · 이 중 하나 | canned_food, water_bottle, chocolate | canned_food, water_bottle, chocolate | event/vending_machine/choices/risky/reward/pool |
| 멈춘 자판기 · 쇠붙이를 동전처럼 밀어 넣는다 · 쓰는 물건 · 고철 | 1 | 1 | event/vending_machine/choices/coin/items/scrap_metal |
| 멈춘 자판기 · 쇠붙이를 동전처럼 밀어 넣는다 · 모두 얻는 물건 | water_bottle | water_bottle | event/vending_machine/choices/coin/reward/cards |
| 무너진 약국 · 나오는 비중 | 11 | 11 | event/ruined_pharmacy/weight |
| 무너진 약국 · 판정에 쓰는 스탯 | medicine | medicine | check/ruined_pharmacy/stat |
| 무너진 약국 · 판정 목표 | 7 | 7 | check/ruined_pharmacy/dc |
| 무너진 약국 · 성공 확률(%) | -1 | -1 | check/ruined_pharmacy/success_pct |
| 무너진 약국 · 판정에 더하는 물건 · 소독약 | 2 | 2 | check/ruined_pharmacy/items/disinfectant |
| 무너진 약국 · 판정에 더하는 물건 · 붕대 | 1 | 1 | check/ruined_pharmacy/items/bandage |
| 무너진 약국 · 쏟아진 약을 골라낸다 · 체력 | -2 | -2 | event/ruined_pharmacy/choices/risky/effect/hp |
| 무너진 약국 · 쏟아진 약을 골라낸다 · 감염 | 4 | 4 | event/ruined_pharmacy/choices/risky/effect/infection |
| 무너진 약국 · 쏟아진 약을 골라낸다 · 유물 확률(%) | 10 | 10 | event/ruined_pharmacy/choices/risky/relic |
| 무너진 약국 · 쏟아진 약을 골라낸다 · 모두 얻는 물건 | painkiller, disinfectant | painkiller, disinfectant | event/ruined_pharmacy/choices/risky/reward/cards |
| 무너진 약국 · 쏟아진 약을 골라낸다 · 이 중 하나 | antibiotics, syringe, bandage | antibiotics, syringe, bandage | event/ruined_pharmacy/choices/risky/reward/pool |
| 무너진 약국 · 무너진 조제실로 기어든다 · 판정에 쓰는 스탯 | - | - | event/ruined_pharmacy/choices/gamble/stat |
| 무너진 약국 · 무너진 조제실로 기어든다 · 판정 목표 | 8 | 8 | event/ruined_pharmacy/choices/gamble/dc |
| 무너진 약국 · 무너진 조제실로 기어든다 · 성공 확률(%) | -1 | -1 | event/ruined_pharmacy/choices/gamble/success_pct |
| 무너진 약국 · 무너진 조제실로 기어든다 · 체력 | -7 | -7 | event/ruined_pharmacy/choices/gamble/effect/hp |
| 무너진 약국 · 무너진 조제실로 기어든다 · 감염 | 6 | 6 | event/ruined_pharmacy/choices/gamble/effect/infection |
| 무너진 약국 · 무너진 조제실로 기어든다 · 행동력 | -1 | -1 | event/ruined_pharmacy/choices/gamble/effect/ap |
| 무너진 약국 · 무너진 조제실로 기어든다 · 소음 | 1 | 1 | event/ruined_pharmacy/choices/gamble/effect/noise |
| 무너진 약국 · 무너진 조제실로 기어든다 · 유물 확률(%) | 25 | 25 | event/ruined_pharmacy/choices/gamble/relic |
| 무너진 약국 · 무너진 조제실로 기어든다 · 모두 얻는 물건 | antibiotics, medkit, syringe | antibiotics, medkit, syringe | event/ruined_pharmacy/choices/gamble/reward/cards |
| 무너진 약국 · 무너진 조제실로 기어든다 · 이 중 하나 | medkit, antibiotics, purification_tablet | medkit, antibiotics, purification_tablet | event/ruined_pharmacy/choices/gamble/reward/pool |
| 무너진 약국 · 문가에 흩어진 것만 줍는다 · 모두 얻는 물건 | cloth | cloth | event/ruined_pharmacy/choices/safe/reward/cards |
| 다친 낯선 사람 · 나오는 비중 | 11 | 11 | event/wounded_stranger/weight |
| 다친 낯선 사람 · 판정에 쓰는 스탯 | medicine | medicine | check/wounded_stranger/stat |
| 다친 낯선 사람 · 판정 목표 | 6 | 6 | check/wounded_stranger/dc |
| 다친 낯선 사람 · 성공 확률(%) | -1 | -1 | check/wounded_stranger/success_pct |
| 다친 낯선 사람 · 판정에 더하는 물건 · 구급상자 | 3 | 3 | check/wounded_stranger/items/medkit |
| 다친 낯선 사람 · 판정에 더하는 물건 · 소독약 | 2 | 2 | check/wounded_stranger/items/disinfectant |
| 다친 낯선 사람 · 판정에 더하는 물건 · 진통제 | 1 | 1 | check/wounded_stranger/items/painkiller |
| 다친 낯선 사람 · 상처를 직접 살펴 준다 · 갈증 | -2 | -2 | event/wounded_stranger/choices/risky/effect/thirst |
| 다친 낯선 사람 · 상처를 직접 살펴 준다 · 감염 | 2 | 2 | event/wounded_stranger/choices/risky/effect/infection |
| 다친 낯선 사람 · 상처를 직접 살펴 준다 · 유물 확률(%) | 15 | 15 | event/wounded_stranger/choices/risky/relic |
| 다친 낯선 사람 · 상처를 직접 살펴 준다 · 모두 얻는 물건 | canned_food | canned_food | event/wounded_stranger/choices/risky/reward/cards |
| 다친 낯선 사람 · 상처를 직접 살펴 준다 · 이 중 하나 | ammo_box, lockpick, flint | ammo_box, lockpick, flint | event/wounded_stranger/choices/risky/reward/pool |
| 다친 낯선 사람 · 감을 것을 건네준다 · 유물 확률(%) | 10 | 10 | event/wounded_stranger/choices/bandage/relic |
| 다친 낯선 사람 · 감을 것을 건네준다 · 쓰는 물건 · 천 조각 | 1 | 1 | event/wounded_stranger/choices/bandage/items/cloth |
| 다친 낯선 사람 · 감을 것을 건네준다 · 쓰는 물건 · 붕대 | 1 | 1 | event/wounded_stranger/choices/bandage/items/bandage |
| 다친 낯선 사람 · 감을 것을 건네준다 · 쓰는 물건 · 하나만 있으면 됨 (1 = 예, 0 = 모두 필요) | 1 | 1 | event/wounded_stranger/choices/bandage/items_any |
| 다친 낯선 사람 · 감을 것을 건네준다 · 모두 얻는 물건 | - | - | event/wounded_stranger/choices/bandage/reward/cards |
| 다친 낯선 사람 · 감을 것을 건네준다 · 이 중 하나 | ration_pack, ammo_box, medkit | ration_pack, ammo_box, medkit | event/wounded_stranger/choices/bandage/reward/pool |
| 다친 낯선 사람 · 짐만 챙겨 떠난다 · 정신력 | -22 | -22 | event/wounded_stranger/choices/rob/effect/stress |
| 다친 낯선 사람 · 짐만 챙겨 떠난다 · 모두 얻는 물건 | canned_food, water_bottle | canned_food, water_bottle | event/wounded_stranger/choices/rob/reward/cards |
| 다친 낯선 사람 · 짐만 챙겨 떠난다 · 이 중 하나 | knife, ammo_box, bandage | knife, ammo_box, bandage | event/wounded_stranger/choices/rob/reward/pool |
| 사냥꾼 망루 · 나오는 비중 | 11 | 11 | event/hunter_stand/weight |
| 사냥꾼 망루 · 판정에 쓰는 스탯 | agility | agility | check/hunter_stand/stat |
| 사냥꾼 망루 · 판정 목표 | 6 | 6 | check/hunter_stand/dc |
| 사냥꾼 망루 · 성공 확률(%) | -1 | -1 | check/hunter_stand/success_pct |
| 사냥꾼 망루 · 판정에 더하는 물건 · 밧줄 | 2 | 2 | check/hunter_stand/items/rope |
| 사냥꾼 망루 · 썩은 사다리를 탄다 · 체력 | -6 | -6 | event/hunter_stand/choices/risky/effect/hp |
| 사냥꾼 망루 · 썩은 사다리를 탄다 · 유물 확률(%) | 12 | 12 | event/hunter_stand/choices/risky/relic |
| 사냥꾼 망루 · 썩은 사다리를 탄다 · 모두 얻는 물건 | dried_meat, cloth | dried_meat, cloth | event/hunter_stand/choices/risky/reward/cards |
| 사냥꾼 망루 · 썩은 사다리를 탄다 · 이 중 하나 | snare, ammo_box, hide, matches, hunting_rifle | snare, ammo_box, hide, matches, hunting_rifle | event/hunter_stand/choices/risky/reward/pool |
| 사냥꾼 망루 · 망루에 기대 주변을 살핀다 · 체력 | 8 | 8 | event/hunter_stand/choices/watch/effect/hp |
| 사냥꾼 망루 · 망루에 기대 주변을 살핀다 · 행동력 | -1 | -1 | event/hunter_stand/choices/watch/effect/ap |
| 사냥꾼 망루 · 떨어진 판자만 줍는다 · 모두 얻는 물건 | branch | branch | event/hunter_stand/choices/safe/reward/cards |
| 반쯤 잠긴 배 · 나오는 비중 | 12 | 12 | event/sunken_boat/weight |
| 반쯤 잠긴 배 · 판정에 쓰는 스탯 | agility | agility | check/sunken_boat/stat |
| 반쯤 잠긴 배 · 판정 목표 | 7 | 7 | check/sunken_boat/dc |
| 반쯤 잠긴 배 · 성공 확률(%) | -1 | -1 | check/sunken_boat/success_pct |
| 반쯤 잠긴 배 · 판정에 더하는 물건 · 밧줄 | 3 | 3 | check/sunken_boat/items/rope |
| 반쯤 잠긴 배 · 판정에 더하는 물건 · 임시 뗏목 | 2 | 2 | check/sunken_boat/items/raft |
| 반쯤 잠긴 배 · 물을 헤치고 들어간다 · 체력 | -3 | -3 | event/sunken_boat/choices/risky/effect/hp |
| 반쯤 잠긴 배 · 물을 헤치고 들어간다 · 정신력 | -3 | -3 | event/sunken_boat/choices/risky/effect/stress |
| 반쯤 잠긴 배 · 물을 헤치고 들어간다 · 감염 | 5 | 5 | event/sunken_boat/choices/risky/effect/infection |
| 반쯤 잠긴 배 · 물을 헤치고 들어간다 · 유물 확률(%) | 18 | 18 | event/sunken_boat/choices/risky/relic |
| 반쯤 잠긴 배 · 물을 헤치고 들어간다 · 모두 얻는 물건 | cloth, canned_food | cloth, canned_food | event/sunken_boat/choices/risky/reward/cards |
| 반쯤 잠긴 배 · 물을 헤치고 들어간다 · 이 중 하나 | signal_flare, ration_pack, flint | signal_flare, ration_pack, flint | event/sunken_boat/choices/risky/reward/pool |
| 반쯤 잠긴 배 · 갈고리로 끌어당긴다 · 체력 | -4 | -4 | event/sunken_boat/choices/hook/effect/hp |
| 반쯤 잠긴 배 · 갈고리로 끌어당긴다 · 소음 | 1 | 1 | event/sunken_boat/choices/hook/effect/noise |
| 반쯤 잠긴 배 · 갈고리로 끌어당긴다 · 유물 확률(%) | 10 | 10 | event/sunken_boat/choices/hook/relic |
| 반쯤 잠긴 배 · 갈고리로 끌어당긴다 · 필요한 물건 · 갈고리 밧줄 | 1 | 1 | event/sunken_boat/choices/hook/needs/grappling_hook |
| 반쯤 잠긴 배 · 갈고리로 끌어당긴다 · 모두 얻는 물건 | canned_food | canned_food | event/sunken_boat/choices/hook/reward/cards |
| 반쯤 잠긴 배 · 갈고리로 끌어당긴다 · 이 중 하나 | signal_flare, duct_tape, purification_tablet | signal_flare, duct_tape, purification_tablet | event/sunken_boat/choices/hook/reward/pool |
| 반쯤 잠긴 배 · 떠내려온 나무만 건진다 · 모두 얻는 물건 | branch | branch | event/sunken_boat/choices/safe/reward/cards |
| 버려진 온실 · 나오는 비중 | 12 | 12 | event/greenhouse/weight |
| 버려진 온실 · 판정에 쓰는 스탯 | investigation | investigation | check/greenhouse/stat |
| 버려진 온실 · 판정 목표 | 6 | 6 | check/greenhouse/dc |
| 버려진 온실 · 성공 확률(%) | -1 | -1 | check/greenhouse/success_pct |
| 버려진 온실 · 판정에 더하는 물건 · 단검 | 1 | 1 | check/greenhouse/items/knife |
| 버려진 온실 · 판정에 더하는 물건 · 조잡한 고철 칼 | 1 | 1 | check/greenhouse/items/scrap_knife |
| 버려진 온실 · 안쪽까지 살펴 캐낸다 · 체력 | -2 | -2 | event/greenhouse/choices/risky/effect/hp |
| 버려진 온실 · 안쪽까지 살펴 캐낸다 · 감염 | 2 | 2 | event/greenhouse/choices/risky/effect/infection |
| 버려진 온실 · 안쪽까지 살펴 캐낸다 · 유물 확률(%) | 5 | 5 | event/greenhouse/choices/risky/relic |
| 버려진 온실 · 안쪽까지 살펴 캐낸다 · 모두 얻는 물건 | wild_herb, wild_herb | wild_herb, wild_herb | event/greenhouse/choices/risky/reward/cards |
| 버려진 온실 · 안쪽까지 살펴 캐낸다 · 이 중 하나 | painkiller, wild_berry, purification_tablet | painkiller, wild_berry, purification_tablet | event/greenhouse/choices/risky/reward/pool |
| 버려진 온실 · 볕이 드는 곳에서 쉰다 · 체력 | 8 | 8 | event/greenhouse/choices/rest/effect/hp |
| 버려진 온실 · 볕이 드는 곳에서 쉰다 · 행동력 | -1 | -1 | event/greenhouse/choices/rest/effect/ap |
| 버려진 온실 · 입구의 열매만 딴다 · 모두 얻는 물건 | wild_berry | wild_berry | event/greenhouse/choices/safe/reward/cards |
| 주인 없는 배낭 · 나오는 비중 | 12 | 12 | event/lost_backpack/weight |
| 주인 없는 배낭 · 판정에 쓰는 스탯 | investigation | investigation | check/lost_backpack/stat |
| 주인 없는 배낭 · 판정 목표 | 5 | 5 | check/lost_backpack/dc |
| 주인 없는 배낭 · 성공 확률(%) | -1 | -1 | check/lost_backpack/success_pct |
| 주인 없는 배낭 · 판정에 더하는 물건 · 횃불 | 1 | 1 | check/lost_backpack/items/torch |
| 주인 없는 배낭 · 판정에 더하는 물건 · 단검 | 1 | 1 | check/lost_backpack/items/knife |
| 주인 없는 배낭 · 안쪽 주머니까지 뒤진다 · 정신력 | -3 | -3 | event/lost_backpack/choices/risky/effect/stress |
| 주인 없는 배낭 · 안쪽 주머니까지 뒤진다 · 유물 확률(%) | 8 | 8 | event/lost_backpack/choices/risky/relic |
| 주인 없는 배낭 · 안쪽 주머니까지 뒤진다 · 함정 확률(%) | 4 | 4 | event/lost_backpack/choices/risky/trap/chance |
| 주인 없는 배낭 · 안쪽 주머니까지 뒤진다 · 모두 얻는 물건 | cloth | cloth | event/lost_backpack/choices/risky/reward/cards |
| 주인 없는 배낭 · 안쪽 주머니까지 뒤진다 · 이 중 하나 | canned_food, bandage, matches, chocolate, lockpick | canned_food, bandage, matches, chocolate, lockpick | event/lost_backpack/choices/risky/reward/pool |
| 주인 없는 배낭 · 앞주머니의 편지를 읽는다 · 갈증 | -1 | -1 | event/lost_backpack/choices/letter/effect/thirst |
| 주인 없는 배낭 · 앞주머니의 편지를 읽는다 · 유물 확률(%) | 5 | 5 | event/lost_backpack/choices/letter/relic |
| 잠긴 금고 · 나오는 비중 | 8 | 8 | event/locked_safe/weight |
| 잠긴 금고 · 판정에 쓰는 스탯 | finesse | finesse | check/locked_safe/stat |
| 잠긴 금고 · 판정 목표 | 7 | 7 | check/locked_safe/dc |
| 잠긴 금고 · 성공 확률(%) | -1 | -1 | check/locked_safe/success_pct |
| 잠긴 금고 · 판정에 더하는 물건 · 자물쇠따개 | 3 | 3 | check/locked_safe/items/lockpick |
| 잠긴 금고 · 판정에 더하는 물건 · 지렛대 | 1 | 1 | check/locked_safe/items/crowbar |
| 잠긴 금고 · 다이얼 소리를 듣고 연다 · 정신력 | -4 | -4 | event/locked_safe/choices/risky/effect/stress |
| 잠긴 금고 · 다이얼 소리를 듣고 연다 · 행동력 | -1 | -1 | event/locked_safe/choices/risky/effect/ap |
| 잠긴 금고 · 다이얼 소리를 듣고 연다 · 유물 확률(%) | 35 | 35 | event/locked_safe/choices/risky/relic |
| 잠긴 금고 · 다이얼 소리를 듣고 연다 · 모두 얻는 물건 | ammo_box | ammo_box | event/locked_safe/choices/risky/reward/cards |
| 잠긴 금고 · 다이얼 소리를 듣고 연다 · 이 중 하나 | pistol, medkit, syringe | pistol, medkit, syringe | event/locked_safe/choices/risky/reward/pool |
| 잠긴 금고 · 도끼로 경첩을 부순다 · 체력 | -9 | -9 | event/locked_safe/choices/smash/effect/hp |
| 잠긴 금고 · 도끼로 경첩을 부순다 · 소음 | 3 | 3 | event/locked_safe/choices/smash/effect/noise |
| 잠긴 금고 · 도끼로 경첩을 부순다 · 유물 확률(%) | 20 | 20 | event/locked_safe/choices/smash/relic |
| 잠긴 금고 · 도끼로 경첩을 부순다 · 필요한 물건 · 도끼 | 1 | 1 | event/locked_safe/choices/smash/needs/axe |
| 잠긴 금고 · 도끼로 경첩을 부순다 · 모두 얻는 물건 | scrap_metal | scrap_metal | event/locked_safe/choices/smash/reward/cards |
| 잠긴 금고 · 도끼로 경첩을 부순다 · 이 중 하나 | pistol, medkit, ammo_box | pistol, medkit, ammo_box | event/locked_safe/choices/smash/reward/pool |
| 약탈자 은닉처 · 나오는 비중 | 10 | 10 | event/raider_stash/weight |
| 약탈자 은닉처 · 판정에 쓰는 스탯 | agility | agility | check/raider_stash/stat |
| 약탈자 은닉처 · 판정 목표 | 7 | 7 | check/raider_stash/dc |
| 약탈자 은닉처 · 성공 확률(%) | -1 | -1 | check/raider_stash/success_pct |
| 약탈자 은닉처 · 판정에 더하는 물건 · 연막탄 | 3 | 3 | check/raider_stash/items/smoke_bomb |
| 약탈자 은닉처 · 판정에 더하는 물건 · 단검 | 1 | 1 | check/raider_stash/items/knife |
| 약탈자 은닉처 · 몰래 다가가 집어 온다 · 정신력 | -7 | -7 | event/raider_stash/choices/risky/effect/stress |
| 약탈자 은닉처 · 몰래 다가가 집어 온다 · 소음 | 1 | 1 | event/raider_stash/choices/risky/effect/noise |
| 약탈자 은닉처 · 몰래 다가가 집어 온다 · 유물 확률(%) | 20 | 20 | event/raider_stash/choices/risky/relic |
| 약탈자 은닉처 · 몰래 다가가 집어 온다 · 함정 확률(%) | 6 | 6 | event/raider_stash/choices/risky/trap/chance |
| 약탈자 은닉처 · 몰래 다가가 집어 온다 · 모두 얻는 물건 | ration_pack, ammo_box | ration_pack, ammo_box | event/raider_stash/choices/risky/reward/cards |
| 약탈자 은닉처 · 몰래 다가가 집어 온다 · 이 중 하나 | medkit, smoke_bomb, crowbar | medkit, smoke_bomb, crowbar | event/raider_stash/choices/risky/reward/pool |
| 약탈자 은닉처 · 숨어서 대화를 엿듣는다 · 정신력 | -3 | -3 | event/raider_stash/choices/listen/effect/stress |
| 약탈자 은닉처 · 숨어서 대화를 엿듣는다 · 행동력 | -1 | -1 | event/raider_stash/choices/listen/effect/ap |
| 약탈자 은닉처 · 숨어서 대화를 엿듣는다 · 모두 얻는 물건 | radio_clue | radio_clue | event/raider_stash/choices/listen/reward/cards |
| 언덕 위 예배당 · 나오는 비중 | 11 | 11 | event/old_chapel/weight |
| 언덕 위 예배당 · 판정에 쓰는 스탯 | willpower | willpower | check/old_chapel/stat |
| 언덕 위 예배당 · 판정 목표 | 6 | 6 | check/old_chapel/dc |
| 언덕 위 예배당 · 성공 확률(%) | -1 | -1 | check/old_chapel/success_pct |
| 언덕 위 예배당 · 판정에 더하는 물건 · 횃불 | 3 | 3 | check/old_chapel/items/torch |
| 언덕 위 예배당 · 판정에 더하는 물건 · 초콜릿 | 1 | 1 | check/old_chapel/items/chocolate |
| 언덕 위 예배당 · 어두운 지하로 내려간다 · 체력 | -5 | -5 | event/old_chapel/choices/risky/effect/hp |
| 언덕 위 예배당 · 어두운 지하로 내려간다 · 정신력 | -8 | -8 | event/old_chapel/choices/risky/effect/stress |
| 언덕 위 예배당 · 어두운 지하로 내려간다 · 유물 확률(%) | 35 | 35 | event/old_chapel/choices/risky/relic |
| 언덕 위 예배당 · 어두운 지하로 내려간다 · 적이 다가올 확률(%) | 10 | 10 | event/old_chapel/choices/risky/approach |
| 언덕 위 예배당 · 어두운 지하로 내려간다 · 모두 얻는 물건 | cloth | cloth | event/old_chapel/choices/risky/reward/cards |
| 언덕 위 예배당 · 어두운 지하로 내려간다 · 이 중 하나 | matches, canned_food, water_bottle, bandage | matches, canned_food, water_bottle, bandage | event/old_chapel/choices/risky/reward/pool |
| 언덕 위 예배당 · 긴 의자에 앉아 마음을 다잡는다 · 체력 | 4 | 4 | event/old_chapel/choices/pray/effect/hp |
| 언덕 위 예배당 · 긴 의자에 앉아 마음을 다잡는다 · 정신력 | 12 | 12 | event/old_chapel/choices/pray/effect/stress |
| 언덕 위 예배당 · 긴 의자에 앉아 마음을 다잡는다 · 행동력 | -1 | -1 | event/old_chapel/choices/pray/effect/ap |
| 언덕 위 예배당 · 문 앞에서 잠시 숨을 돌린다 · 정신력 | 5 | 5 | event/old_chapel/choices/safe/effect/stress |
| 추락한 헬기 · 나오는 비중 | 9 | 9 | event/crashed_helicopter/weight |
| 추락한 헬기 · 판정에 쓰는 스탯 | strength | strength | check/crashed_helicopter/stat |
| 추락한 헬기 · 판정 목표 | 10 | 10 | check/crashed_helicopter/dc |
| 추락한 헬기 · 성공 확률(%) | -1 | -1 | check/crashed_helicopter/success_pct |
| 추락한 헬기 · 판정에 더하는 물건 · 지렛대 | 3 | 3 | check/crashed_helicopter/items/crowbar |
| 추락한 헬기 · 판정에 더하는 물건 · 도끼 | 2 | 2 | check/crashed_helicopter/items/axe |
| 추락한 헬기 · 화물칸 문을 비틀어 연다 · 체력 | -7 | -7 | event/crashed_helicopter/choices/risky/effect/hp |
| 추락한 헬기 · 화물칸 문을 비틀어 연다 · 소음 | 2 | 2 | event/crashed_helicopter/choices/risky/effect/noise |
| 추락한 헬기 · 화물칸 문을 비틀어 연다 · 유물 확률(%) | 20 | 20 | event/crashed_helicopter/choices/risky/relic |
| 추락한 헬기 · 화물칸 문을 비틀어 연다 · 모두 얻는 물건 | medkit, scrap_metal | medkit, scrap_metal | event/crashed_helicopter/choices/risky/reward/cards |
| 추락한 헬기 · 화물칸 문을 비틀어 연다 · 이 중 하나 | ration_pack, signal_flare, ammo_box | ration_pack, signal_flare, ammo_box | event/crashed_helicopter/choices/risky/reward/pool |
| 추락한 헬기 · 끊어진 무전선을 잇는다 · 행동력 | -1 | -1 | event/crashed_helicopter/choices/radio/effect/ap |
| 추락한 헬기 · 끊어진 무전선을 잇는다 · 쓰는 물건 · 덕트 테이프 | 1 | 1 | event/crashed_helicopter/choices/radio/items/duct_tape |
| 추락한 헬기 · 끊어진 무전선을 잇는다 · 모두 얻는 물건 | radio_clue | radio_clue | event/crashed_helicopter/choices/radio/reward/cards |
| 추락한 헬기 · 끊어진 무전선을 잇는다 · 이 중 하나 | signal_flare, ration_pack | signal_flare, ration_pack | event/crashed_helicopter/choices/radio/reward/pool |
| 추락한 헬기 · 매달린 조종석까지 기어오른다 · 판정에 쓰는 스탯 | agility | agility | event/crashed_helicopter/choices/gamble/stat |
| 추락한 헬기 · 매달린 조종석까지 기어오른다 · 판정 목표 | 8 | 8 | event/crashed_helicopter/choices/gamble/dc |
| 추락한 헬기 · 매달린 조종석까지 기어오른다 · 성공 확률(%) | -1 | -1 | event/crashed_helicopter/choices/gamble/success_pct |
| 추락한 헬기 · 매달린 조종석까지 기어오른다 · 체력 | -10 | -10 | event/crashed_helicopter/choices/gamble/effect/hp |
| 추락한 헬기 · 매달린 조종석까지 기어오른다 · 행동력 | -1 | -1 | event/crashed_helicopter/choices/gamble/effect/ap |
| 추락한 헬기 · 매달린 조종석까지 기어오른다 · 소음 | 2 | 2 | event/crashed_helicopter/choices/gamble/effect/noise |
| 추락한 헬기 · 매달린 조종석까지 기어오른다 · 유물 확률(%) | 35 | 35 | event/crashed_helicopter/choices/gamble/relic |
| 추락한 헬기 · 매달린 조종석까지 기어오른다 · 모두 얻는 물건 | medkit, radio_clue | medkit, radio_clue | event/crashed_helicopter/choices/gamble/reward/cards |
| 추락한 헬기 · 매달린 조종석까지 기어오른다 · 이 중 하나 | pistol, smoke_bomb, binoculars | pistol, smoke_bomb, binoculars | event/crashed_helicopter/choices/gamble/reward/pool |
| 추락한 헬기 · 흩어진 조각만 줍는다 · 모두 얻는 물건 | scrap_metal | scrap_metal | event/crashed_helicopter/choices/safe/reward/cards |
| 굶주린 개 · 나오는 비중 | 11 | 11 | event/stray_dog/weight |
| 굶주린 개 · 판정에 쓰는 스탯 | willpower | willpower | check/stray_dog/stat |
| 굶주린 개 · 판정 목표 | 8 | 8 | check/stray_dog/dc |
| 굶주린 개 · 성공 확률(%) | -1 | -1 | check/stray_dog/success_pct |
| 굶주린 개 · 판정에 더하는 물건 · 육포 | 1 | 1 | check/stray_dog/items/dried_meat |
| 굶주린 개 · 판정에 더하는 물건 · 생고기 | 1 | 1 | check/stray_dog/items/raw_meat |
| 굶주린 개 · 천천히 손을 내민다 · 유물 확률(%) | 10 | 10 | event/stray_dog/choices/risky/relic |
| 굶주린 개 · 천천히 손을 내민다 · 모두 얻는 물건 | - | - | event/stray_dog/choices/risky/reward/cards |
| 굶주린 개 · 천천히 손을 내민다 · 이 중 하나 | rope, canned_food, cloth | rope, canned_food, cloth | event/stray_dog/choices/risky/reward/pool |
| 굶주린 개 · 먹을 것을 나눠 준다 · 유물 확률(%) | 15 | 15 | event/stray_dog/choices/feed/relic |
| 굶주린 개 · 먹을 것을 나눠 준다 · 쓰는 물건 · 생고기 | 1 | 1 | event/stray_dog/choices/feed/items/raw_meat |
| 굶주린 개 · 먹을 것을 나눠 준다 · 쓰는 물건 · 음식 종류 | 1 | 1 | event/stray_dog/choices/feed/items/@food |
| 굶주린 개 · 먹을 것을 나눠 준다 · 쓰는 물건 · 하나만 있으면 됨 (1 = 예, 0 = 모두 필요) | 1 | 1 | event/stray_dog/choices/feed/items_any |
| 굶주린 개 · 먹을 것을 나눠 준다 · 모두 얻는 물건 | - | - | event/stray_dog/choices/feed/reward/cards |
| 굶주린 개 · 먹을 것을 나눠 준다 · 이 중 하나 | knife, rope, bandage | knife, rope, bandage | event/stray_dog/choices/feed/reward/pool |
| 굶주린 개 · 눈을 피하고 비켜 간다 · 적이 다가올 확률(%) | 10 | 10 | event/stray_dog/choices/safe/approach |
| 지뢰밭 표지판 · 나오는 비중 | 12 | 12 | event/minefield/weight |
| 지뢰밭 표지판 · 판정에 쓰는 스탯 | finesse | finesse | check/minefield/stat |
| 지뢰밭 표지판 · 판정 목표 | 8 | 8 | check/minefield/dc |
| 지뢰밭 표지판 · 성공 확률(%) | -1 | -1 | check/minefield/success_pct |
| 지뢰밭 표지판 · 판정에 더하는 물건 · 단검 | 2 | 2 | check/minefield/items/knife |
| 지뢰밭 표지판 · 판정에 더하는 물건 · 나뭇가지 | 1 | 1 | check/minefield/items/branch |
| 지뢰밭 표지판 · 땅을 짚어 가며 건너간다 · 체력 | -3 | -3 | event/minefield/choices/risky/effect/hp |
| 지뢰밭 표지판 · 땅을 짚어 가며 건너간다 · 정신력 | -8 | -8 | event/minefield/choices/risky/effect/stress |
| 지뢰밭 표지판 · 땅을 짚어 가며 건너간다 · 유물 확률(%) | 20 | 20 | event/minefield/choices/risky/relic |
| 지뢰밭 표지판 · 땅을 짚어 가며 건너간다 · 모두 얻는 물건 | ammo_box, ration_pack | ammo_box, ration_pack | event/minefield/choices/risky/reward/cards |
| 지뢰밭 표지판 · 땅을 짚어 가며 건너간다 · 이 중 하나 | smoke_bomb, signal_flare, medkit | smoke_bomb, signal_flare, medkit | event/minefield/choices/risky/reward/pool |
| 지뢰밭 표지판 · 돌을 던져 먼저 터뜨린다 · 소음 | 3 | 3 | event/minefield/choices/stone/effect/noise |
| 지뢰밭 표지판 · 돌을 던져 먼저 터뜨린다 · 쓰는 물건 · 돌멩이 | 1 | 1 | event/minefield/choices/stone/items/stone |
| 지뢰밭 표지판 · 돌을 던져 먼저 터뜨린다 · 모두 얻는 물건 | scrap_metal | scrap_metal | event/minefield/choices/stone/reward/cards |
| 지뢰밭 표지판 · 돌을 던져 먼저 터뜨린다 · 이 중 하나 | ammo_box, ration_pack, smoke_bomb | ammo_box, ration_pack, smoke_bomb | event/minefield/choices/stone/reward/pool |
| 빗물받이 통 · 나오는 비중 | 11 | 11 | event/rain_barrel/weight |
| 빗물받이 통 · 판정에 쓰는 스탯 | investigation | investigation | check/rain_barrel/stat |
| 빗물받이 통 · 판정 목표 | 6 | 6 | check/rain_barrel/dc |
| 빗물받이 통 · 성공 확률(%) | -1 | -1 | check/rain_barrel/success_pct |
| 빗물받이 통 · 판정에 더하는 물건 · 정수 알약 | 2 | 2 | check/rain_barrel/items/purification_tablet |
| 빗물받이 통 · 판정에 더하는 물건 · 밧줄 | 2 | 2 | check/rain_barrel/items/rope |
| 빗물받이 통 · 물을 거르며 바닥을 더듬는다 · 체력 | -1 | -1 | event/rain_barrel/choices/risky/effect/hp |
| 빗물받이 통 · 물을 거르며 바닥을 더듬는다 · 감염 | 2 | 2 | event/rain_barrel/choices/risky/effect/infection |
| 빗물받이 통 · 물을 거르며 바닥을 더듬는다 · 유물 확률(%) | 6 | 6 | event/rain_barrel/choices/risky/relic |
| 빗물받이 통 · 물을 거르며 바닥을 더듬는다 · 모두 얻는 물건 | water_bottle | water_bottle | event/rain_barrel/choices/risky/reward/cards |
| 빗물받이 통 · 물을 거르며 바닥을 더듬는다 · 이 중 하나 | purification_tablet, knife, water_bottle | purification_tablet, knife, water_bottle | event/rain_barrel/choices/risky/reward/pool |
| 빗물받이 통 · 얼굴과 손을 씻는다 · 정신력 | 3 | 3 | event/rain_barrel/choices/wash/effect/stress |
| 빗물받이 통 · 얼굴과 손을 씻는다 · 남는 흔적 | -1 | -1 | event/rain_barrel/choices/wash/effect/traces |
| 빗물받이 통 · 그 자리에서 떠 마신다 · 갈증 | 18 | 18 | event/rain_barrel/choices/safe/effect/thirst |
| 폐광 입구 · 나오는 비중 | 12 | 12 | event/old_mine/weight |
| 폐광 입구 · 판정에 쓰는 스탯 | strength | strength | check/old_mine/stat |
| 폐광 입구 · 판정 목표 | 8 | 8 | check/old_mine/dc |
| 폐광 입구 · 성공 확률(%) | -1 | -1 | check/old_mine/success_pct |
| 폐광 입구 · 판정에 더하는 물건 · 횃불 | 2 | 2 | check/old_mine/items/torch |
| 폐광 입구 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | check/old_mine/items/crowbar |
| 폐광 입구 · 판정에 더하는 물건 · 밧줄 | 1 | 1 | check/old_mine/items/rope |
| 폐광 입구 · 버팀목을 밀고 들어간다 · 체력 | -9 | -9 | event/old_mine/choices/risky/effect/hp |
| 폐광 입구 · 버팀목을 밀고 들어간다 · 정신력 | -5 | -5 | event/old_mine/choices/risky/effect/stress |
| 폐광 입구 · 버팀목을 밀고 들어간다 · 유물 확률(%) | 30 | 30 | event/old_mine/choices/risky/relic |
| 폐광 입구 · 버팀목을 밀고 들어간다 · 모두 얻는 물건 | scrap_metal, flint | scrap_metal, flint | event/old_mine/choices/risky/reward/cards |
| 폐광 입구 · 버팀목을 밀고 들어간다 · 이 중 하나 | crowbar, torch, ammo_box | crowbar, torch, ammo_box | event/old_mine/choices/risky/reward/pool |
| 폐광 입구 · 횃불을 던져 안을 밝힌다 · 체력 | -2 | -2 | event/old_mine/choices/torch/effect/hp |
| 폐광 입구 · 횃불을 던져 안을 밝힌다 · 유물 확률(%) | 25 | 25 | event/old_mine/choices/torch/relic |
| 폐광 입구 · 횃불을 던져 안을 밝힌다 · 쓰는 물건 · 횃불 | 1 | 1 | event/old_mine/choices/torch/items/torch |
| 폐광 입구 · 횃불을 던져 안을 밝힌다 · 모두 얻는 물건 | scrap_metal | scrap_metal | event/old_mine/choices/torch/reward/cards |
| 폐광 입구 · 횃불을 던져 안을 밝힌다 · 이 중 하나 | crowbar, ammo_box, rope | crowbar, ammo_box, rope | event/old_mine/choices/torch/reward/pool |
| 폐광 입구 · 입구의 돌만 줍는다 · 모두 얻는 물건 | stone | stone | event/old_mine/choices/safe/reward/cards |
| 도와 달라는 목소리 · 나오는 비중 | 10 | 10 | event/cry_for_help/weight |
| 도와 달라는 목소리 · 판정에 쓰는 스탯 | investigation | investigation | check/cry_for_help/stat |
| 도와 달라는 목소리 · 판정 목표 | 10 | 10 | check/cry_for_help/dc |
| 도와 달라는 목소리 · 성공 확률(%) | -1 | -1 | check/cry_for_help/success_pct |
| 도와 달라는 목소리 · 판정에 더하는 물건 · 조명탄 | 2 | 2 | check/cry_for_help/items/signal_flare |
| 도와 달라는 목소리 · 판정에 더하는 물건 · 횃불 | 1 | 1 | check/cry_for_help/items/torch |
| 도와 달라는 목소리 · 발자국을 확인하며 다가간다 · 체력 | -2 | -2 | event/cry_for_help/choices/risky/effect/hp |
| 도와 달라는 목소리 · 발자국을 확인하며 다가간다 · 유물 확률(%) | 20 | 20 | event/cry_for_help/choices/risky/relic |
| 도와 달라는 목소리 · 발자국을 확인하며 다가간다 · 모두 얻는 물건 | ration_pack | ration_pack | event/cry_for_help/choices/risky/reward/cards |
| 도와 달라는 목소리 · 발자국을 확인하며 다가간다 · 이 중 하나 | medkit, ammo_box, water_bottle | medkit, ammo_box, water_bottle | event/cry_for_help/choices/risky/reward/pool |
| 도와 달라는 목소리 · 연막을 터뜨리고 뛰어든다 · 체력 | -3 | -3 | event/cry_for_help/choices/smoke/effect/hp |
| 도와 달라는 목소리 · 연막을 터뜨리고 뛰어든다 · 소음 | 1 | 1 | event/cry_for_help/choices/smoke/effect/noise |
| 도와 달라는 목소리 · 연막을 터뜨리고 뛰어든다 · 유물 확률(%) | 20 | 20 | event/cry_for_help/choices/smoke/relic |
| 도와 달라는 목소리 · 연막을 터뜨리고 뛰어든다 · 쓰는 물건 · 연막탄 | 1 | 1 | event/cry_for_help/choices/smoke/items/smoke_bomb |
| 도와 달라는 목소리 · 연막을 터뜨리고 뛰어든다 · 모두 얻는 물건 | ration_pack | ration_pack | event/cry_for_help/choices/smoke/reward/cards |
| 도와 달라는 목소리 · 연막을 터뜨리고 뛰어든다 · 이 중 하나 | medkit, ammo_box | medkit, ammo_box | event/cry_for_help/choices/smoke/reward/pool |
| 도와 달라는 목소리 · 못 들은 척 떠난다 · 정신력 | -10 | -10 | event/cry_for_help/choices/safe/effect/stress |
| 도와 달라는 목소리 · 못 들은 척 떠난다 · 적이 다가올 확률(%) | 10 | 10 | event/cry_for_help/choices/safe/approach |
| 다시 만난 사람 · 나오는 비중 | 0 | 0 | event/stranger_return/weight |
| 다시 만난 사람 · 판정에 쓰는 스탯 | investigation | investigation | check/stranger_return/stat |
| 다시 만난 사람 · 판정 목표 | 7 | 7 | check/stranger_return/dc |
| 다시 만난 사람 · 성공 확률(%) | -1 | -1 | check/stranger_return/success_pct |
| 다시 만난 사람 · 판정에 더하는 물건 · 횃불 | 1 | 1 | check/stranger_return/items/torch |
| 다시 만난 사람 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | check/stranger_return/items/crowbar |
| 다시 만난 사람 · 함께 근처를 뒤진다 · 체력 | -2 | -2 | event/stranger_return/choices/risky/effect/hp |
| 다시 만난 사람 · 함께 근처를 뒤진다 · 유물 확률(%) | 15 | 15 | event/stranger_return/choices/risky/relic |
| 다시 만난 사람 · 함께 근처를 뒤진다 · 모두 얻는 물건 | canned_food | canned_food | event/stranger_return/choices/risky/reward/cards |
| 다시 만난 사람 · 함께 근처를 뒤진다 · 이 중 하나 | ammo_box, medkit, rope | ammo_box, medkit, rope | event/stranger_return/choices/risky/reward/pool |
| 다시 만난 사람 · 숨겨 둔 은신처를 묻는다 · 정신력 | 5 | 5 | event/stranger_return/choices/map/effect/stress |
| 다시 만난 사람 · 먹을 것을 나누며 무리에 소개받는다 · 정신력 | 5 | 5 | event/stranger_return/choices/join/effect/stress |
| 다시 만난 사람 · 먹을 것을 나누며 무리에 소개받는다 · 소음 | 1 | 1 | event/stranger_return/choices/join/effect/noise |
| 다시 만난 사람 · 먹을 것을 나누며 무리에 소개받는다 · 쓰는 물건 · 음식 종류 | 1 | 1 | event/stranger_return/choices/join/items/@food |
| 다시 만난 사람 · 무사해서 다행이라고 전한다 · 정신력 | 5 | 5 | event/stranger_return/choices/safe/effect/stress |
| 그 사람의 은신처 · 나오는 비중 | 0 | 0 | event/stranger_hideout/weight |
| 그 사람의 은신처 · 판정에 쓰는 스탯 | finesse | finesse | check/stranger_hideout/stat |
| 그 사람의 은신처 · 판정 목표 | 6 | 6 | check/stranger_hideout/dc |
| 그 사람의 은신처 · 성공 확률(%) | -1 | -1 | check/stranger_hideout/success_pct |
| 그 사람의 은신처 · 판정에 더하는 물건 · 자물쇠따개 | 2 | 2 | check/stranger_hideout/items/lockpick |
| 그 사람의 은신처 · 판정에 더하는 물건 · 단검 | 1 | 1 | check/stranger_hideout/items/knife |
| 그 사람의 은신처 · 잠긴 궤짝까지 연다 · 체력 | -2 | -2 | event/stranger_hideout/choices/risky/effect/hp |
| 그 사람의 은신처 · 잠긴 궤짝까지 연다 · 유물 확률(%) | 30 | 30 | event/stranger_hideout/choices/risky/relic |
| 그 사람의 은신처 · 잠긴 궤짝까지 연다 · 모두 얻는 물건 | ration_pack, bandage | ration_pack, bandage | event/stranger_hideout/choices/risky/reward/cards |
| 그 사람의 은신처 · 잠긴 궤짝까지 연다 · 이 중 하나 | pistol, medkit, ammo_box | pistol, medkit, ammo_box | event/stranger_hideout/choices/risky/reward/pool |
| 그 사람의 은신처 · 문을 닫고 푹 쉰다 · 체력 | 12 | 12 | event/stranger_hideout/choices/rest/effect/hp |
| 그 사람의 은신처 · 문을 닫고 푹 쉰다 · 정신력 | 10 | 10 | event/stranger_hideout/choices/rest/effect/stress |
| 그 사람의 은신처 · 문을 닫고 푹 쉰다 · 행동력 | -1 | -1 | event/stranger_hideout/choices/rest/effect/ap |
| 그 사람의 은신처 · 돌아온 그 사람과 함께 떠난다 · 쓰는 물건 · 음식 종류 | 1 | 1 | event/stranger_hideout/choices/travel/items/@food |
| 그 사람의 은신처 · 꼭 필요한 것만 가져간다 · 모두 얻는 물건 | canned_food, water_bottle | canned_food, water_bottle | event/stranger_hideout/choices/safe/reward/cards |
| 뒤를 밟은 사람 · 나오는 비중 | 0 | 0 | event/stranger_revenge/weight |
| 뒤를 밟은 사람 · 판정에 쓰는 스탯 | willpower | willpower | check/stranger_revenge/stat |
| 뒤를 밟은 사람 · 판정 목표 | 7 | 7 | check/stranger_revenge/dc |
| 뒤를 밟은 사람 · 성공 확률(%) | -1 | -1 | check/stranger_revenge/success_pct |
| 뒤를 밟은 사람 · 눈을 피하지 않고 맞선다 · 유물 확률(%) | 10 | 10 | event/stranger_revenge/choices/risky/relic |
| 뒤를 밟은 사람 · 눈을 피하지 않고 맞선다 · 모두 얻는 물건 | - | - | event/stranger_revenge/choices/risky/reward/cards |
| 뒤를 밟은 사람 · 눈을 피하지 않고 맞선다 · 이 중 하나 | ammo_box, knife, bandage | ammo_box, knife, bandage | event/stranger_revenge/choices/risky/reward/pool |
| 뒤를 밟은 사람 · 먹을 것을 돌려주고 사과한다 · 쓰는 물건 · 음식 종류 | 1 | 1 | event/stranger_revenge/choices/return/items/@food |
| 뒤를 밟은 사람 · 뒤돌아 힘껏 달아난다 · 체력 | -6 | -6 | event/stranger_revenge/choices/safe/effect/hp |
| 뒤를 밟은 사람 · 뒤돌아 힘껏 달아난다 · 허기 | -6 | -6 | event/stranger_revenge/choices/safe/effect/hunger |
| 뒤를 밟은 사람 · 뒤돌아 힘껏 달아난다 · 갈증 | -6 | -6 | event/stranger_revenge/choices/safe/effect/thirst |
| 뒤를 밟은 사람 · 뒤돌아 힘껏 달아난다 · 소음 | 2 | 2 | event/stranger_revenge/choices/safe/effect/noise |
| 따라오는 개 · 나오는 비중 | 0 | 0 | event/dog_friend/weight |
| 따라오는 개 · 판정에 쓰는 스탯 | agility | agility | check/dog_friend/stat |
| 따라오는 개 · 판정 목표 | 5 | 5 | check/dog_friend/dc |
| 따라오는 개 · 성공 확률(%) | -1 | -1 | check/dog_friend/success_pct |
| 따라오는 개 · 판정에 더하는 물건 · 육포 | 1 | 1 | check/dog_friend/items/dried_meat |
| 따라오는 개 · 판정에 더하는 물건 · 조리된 고기 | 1 | 1 | check/dog_friend/items/cooked_meat |
| 따라오는 개 · 판정에 더하는 물건 · 밧줄 | 1 | 1 | check/dog_friend/items/rope |
| 따라오는 개 · 개가 이끄는 대로 뛰어간다 · 체력 | -3 | -3 | event/dog_friend/choices/risky/effect/hp |
| 따라오는 개 · 개가 이끄는 대로 뛰어간다 · 유물 확률(%) | 8 | 8 | event/dog_friend/choices/risky/relic |
| 따라오는 개 · 개가 이끄는 대로 뛰어간다 · 모두 얻는 물건 | dried_meat | dried_meat | event/dog_friend/choices/risky/reward/cards |
| 따라오는 개 · 개가 이끄는 대로 뛰어간다 · 이 중 하나 | hide, rope, cloth | hide, rope, cloth | event/dog_friend/choices/risky/reward/pool |
| 따라오는 개 · 먹을 것을 나누고 함께 걷는다 · 쓰는 물건 · 생고기 | 1 | 1 | event/dog_friend/choices/feed/items/raw_meat |
| 따라오는 개 · 먹을 것을 나누고 함께 걷는다 · 쓰는 물건 · 음식 종류 | 1 | 1 | event/dog_friend/choices/feed/items/@food |
| 따라오는 개 · 먹을 것을 나누고 함께 걷는다 · 쓰는 물건 · 하나만 있으면 됨 (1 = 예, 0 = 모두 필요) | 1 | 1 | event/dog_friend/choices/feed/items_any |
| 따라오는 개 · 곁에 두고 함께 다닌다 · 쓰는 물건 · 생고기 | 1 | 1 | event/dog_friend/choices/adopt/items/raw_meat |
| 따라오는 개 · 곁에 두고 함께 다닌다 · 쓰는 물건 · 음식 종류 | 1 | 1 | event/dog_friend/choices/adopt/items/@food |
| 따라오는 개 · 곁에 두고 함께 다닌다 · 쓰는 물건 · 하나만 있으면 됨 (1 = 예, 0 = 모두 필요) | 1 | 1 | event/dog_friend/choices/adopt/items_any |
| 개가 지키던 집 · 나오는 비중 | 0 | 0 | event/dog_home/weight |
| 개가 지키던 집 · 판정에 쓰는 스탯 | strength | strength | check/dog_home/stat |
| 개가 지키던 집 · 판정 목표 | 6 | 6 | check/dog_home/dc |
| 개가 지키던 집 · 성공 확률(%) | -1 | -1 | check/dog_home/success_pct |
| 개가 지키던 집 · 판정에 더하는 물건 · 지렛대 | 3 | 3 | check/dog_home/items/crowbar |
| 개가 지키던 집 · 판정에 더하는 물건 · 도끼 | 2 | 2 | check/dog_home/items/axe |
| 개가 지키던 집 · 무너진 들보를 들어 올린다 · 체력 | -6 | -6 | event/dog_home/choices/risky/effect/hp |
| 개가 지키던 집 · 무너진 들보를 들어 올린다 · 유물 확률(%) | 35 | 35 | event/dog_home/choices/risky/relic |
| 개가 지키던 집 · 무너진 들보를 들어 올린다 · 모두 얻는 물건 | canned_food, matches | canned_food, matches | event/dog_home/choices/risky/reward/cards |
| 개가 지키던 집 · 무너진 들보를 들어 올린다 · 이 중 하나 | winter_coat, medkit, hunting_rifle | winter_coat, medkit, hunting_rifle | event/dog_home/choices/risky/reward/pool |
| 개가 지키던 집 · 주인을 묻어 주고 곁을 지킨다 · 행동력 | -1 | -1 | event/dog_home/choices/bury/effect/ap |
| 개가 지키던 집 · 주인을 묻어 주고 곁을 지킨다 · 유물 확률(%) | 20 | 20 | event/dog_home/choices/bury/relic |
| 개가 지키던 집 · 문가의 물건만 챙긴다 · 모두 얻는 물건 | cloth, canned_food | cloth, canned_food | event/dog_home/choices/safe/reward/cards |
| 배낭의 주인 · 나오는 비중 | 0 | 0 | event/backpack_owner/weight |
| 배낭의 주인 · 판정에 쓰는 스탯 | willpower | willpower | check/backpack_owner/stat |
| 배낭의 주인 · 판정 목표 | 7 | 7 | check/backpack_owner/dc |
| 배낭의 주인 · 성공 확률(%) | -1 | -1 | check/backpack_owner/success_pct |
| 배낭의 주인 · 판정에 더하는 물건 · 초콜릿 | 2 | 2 | check/backpack_owner/items/chocolate |
| 배낭의 주인 · 주운 사정을 차분히 설명한다 · 유물 확률(%) | 12 | 12 | event/backpack_owner/choices/risky/relic |
| 배낭의 주인 · 주운 사정을 차분히 설명한다 · 모두 얻는 물건 | - | - | event/backpack_owner/choices/risky/reward/cards |
| 배낭의 주인 · 주운 사정을 차분히 설명한다 · 이 중 하나 | flint, lockpick, canned_food | flint, lockpick, canned_food | event/backpack_owner/choices/risky/reward/pool |
| 배낭의 주인 · 비슷한 것으로 갚는다 · 쓰는 물건 · 천 조각 | 1 | 1 | event/backpack_owner/choices/return/items/cloth |
| 배낭의 주인 · 비슷한 것으로 갚는다 · 모두 얻는 물건 | water_bottle | water_bottle | event/backpack_owner/choices/return/reward/cards |
| 배낭의 주인 · 모른 척 서둘러 떠난다 · 정신력 | -8 | -8 | event/backpack_owner/choices/safe/effect/stress |
| 배낭의 주인 · 모른 척 서둘러 떠난다 · 남는 흔적 | 1 | 1 | event/backpack_owner/choices/safe/effect/traces |
| 편지에 적힌 집 · 나오는 비중 | 0 | 0 | event/letter_house/weight |
| 편지에 적힌 집 · 판정에 쓰는 스탯 | investigation | investigation | check/letter_house/stat |
| 편지에 적힌 집 · 판정 목표 | 7 | 7 | check/letter_house/dc |
| 편지에 적힌 집 · 성공 확률(%) | -1 | -1 | check/letter_house/success_pct |
| 편지에 적힌 집 · 판정에 더하는 물건 · 횃불 | 2 | 2 | check/letter_house/items/torch |
| 편지에 적힌 집 · 판정에 더하는 물건 · 지렛대 | 1 | 1 | check/letter_house/items/crowbar |
| 편지에 적힌 집 · 마룻바닥 밑을 뒤진다 · 체력 | -2 | -2 | event/letter_house/choices/risky/effect/hp |
| 편지에 적힌 집 · 마룻바닥 밑을 뒤진다 · 정신력 | -6 | -6 | event/letter_house/choices/risky/effect/stress |
| 편지에 적힌 집 · 마룻바닥 밑을 뒤진다 · 유물 확률(%) | 25 | 25 | event/letter_house/choices/risky/relic |
| 편지에 적힌 집 · 마룻바닥 밑을 뒤진다 · 모두 얻는 물건 | canned_food | canned_food | event/letter_house/choices/risky/reward/cards |
| 편지에 적힌 집 · 마룻바닥 밑을 뒤진다 · 이 중 하나 | medkit, pistol, ration_pack | medkit, pistol, ration_pack | event/letter_house/choices/risky/reward/pool |
| 편지에 적힌 집 · 편지를 식탁에 두고 나온다 · 정신력 | 20 | 20 | event/letter_house/choices/leave/effect/stress |
| 편지에 적힌 집 · 잠시 앉아 쉰다 · 정신력 | 5 | 5 | event/letter_house/choices/safe/effect/stress |
| 편지를 기다리던 사람 · 나오는 비중 | 0 | 0 | event/letter_sender/weight |
| 편지를 기다리던 사람 · 판정에 쓰는 스탯 | willpower | willpower | check/letter_sender/stat |
| 편지를 기다리던 사람 · 판정 목표 | 5 | 5 | check/letter_sender/dc |
| 편지를 기다리던 사람 · 성공 확률(%) | -1 | -1 | check/letter_sender/success_pct |
| 편지를 기다리던 사람 · 판정에 더하는 물건 · 초콜릿 | 2 | 2 | check/letter_sender/items/chocolate |
| 편지를 기다리던 사람 · 긴 이야기를 끝까지 들어 준다 · 소음 | 1 | 1 | event/letter_sender/choices/risky/effect/noise |
| 편지를 기다리던 사람 · 긴 이야기를 끝까지 들어 준다 · 유물 확률(%) | 25 | 25 | event/letter_sender/choices/risky/relic |
| 편지를 기다리던 사람 · 긴 이야기를 끝까지 들어 준다 · 모두 얻는 물건 | ration_pack | ration_pack | event/letter_sender/choices/risky/reward/cards |
| 편지를 기다리던 사람 · 긴 이야기를 끝까지 들어 준다 · 이 중 하나 | medkit, winter_coat, antibiotics | medkit, winter_coat, antibiotics | event/letter_sender/choices/risky/reward/pool |
| 편지를 기다리던 사람 · 생존자 무리가 있는 곳을 알려 준다 · 정신력 | 5 | 5 | event/letter_sender/choices/guide/effect/stress |
| 편지를 기다리던 사람 · 생존자 무리가 있는 곳을 알려 준다 · 행동력 | -1 | -1 | event/letter_sender/choices/guide/effect/ap |
| 편지를 기다리던 사람 · 함께 떠나자고 한다 · 갈증 | -3 | -3 | event/letter_sender/choices/travel/effect/thirst |
| 편지를 기다리던 사람 · 함께 떠나자고 한다 · 행동력 | -1 | -1 | event/letter_sender/choices/travel/effect/ap |
| 편지를 기다리던 사람 · 고개를 숙여 인사한다 · 모두 얻는 물건 | water_bottle | water_bottle | event/letter_sender/choices/safe/reward/cards |
| 약탈자들의 접선 장소 · 나오는 비중 | 0 | 0 | event/raider_meeting/weight |
| 약탈자들의 접선 장소 · 판정에 쓰는 스탯 | agility | agility | check/raider_meeting/stat |
| 약탈자들의 접선 장소 · 판정 목표 | 8 | 8 | check/raider_meeting/dc |
| 약탈자들의 접선 장소 · 성공 확률(%) | -1 | -1 | check/raider_meeting/success_pct |
| 약탈자들의 접선 장소 · 판정에 더하는 물건 · 연막탄 | 3 | 3 | check/raider_meeting/items/smoke_bomb |
| 약탈자들의 접선 장소 · 판정에 더하는 물건 · 단검 | 1 | 1 | check/raider_meeting/items/knife |
| 약탈자들의 접선 장소 · 다투는 틈에 짐을 빼낸다 · 정신력 | -6 | -6 | event/raider_meeting/choices/risky/effect/stress |
| 약탈자들의 접선 장소 · 다투는 틈에 짐을 빼낸다 · 소음 | 1 | 1 | event/raider_meeting/choices/risky/effect/noise |
| 약탈자들의 접선 장소 · 다투는 틈에 짐을 빼낸다 · 유물 확률(%) | 30 | 30 | event/raider_meeting/choices/risky/relic |
| 약탈자들의 접선 장소 · 다투는 틈에 짐을 빼낸다 · 적이 다가올 확률(%) | 10 | 10 | event/raider_meeting/choices/risky/approach |
| 약탈자들의 접선 장소 · 다투는 틈에 짐을 빼낸다 · 모두 얻는 물건 | ammo_box, medkit | ammo_box, medkit | event/raider_meeting/choices/risky/reward/cards |
| 약탈자들의 접선 장소 · 다투는 틈에 짐을 빼낸다 · 이 중 하나 | pistol, shotgun, ration_pack | pistol, shotgun, ration_pack | event/raider_meeting/choices/risky/reward/pool |
| 약탈자들의 접선 장소 · 돌을 던져 싸움을 붙인다 · 소음 | 2 | 2 | event/raider_meeting/choices/stone/effect/noise |
| 약탈자들의 접선 장소 · 돌을 던져 싸움을 붙인다 · 유물 확률(%) | 12 | 12 | event/raider_meeting/choices/stone/relic |
| 약탈자들의 접선 장소 · 돌을 던져 싸움을 붙인다 · 적이 다가올 확률(%) | 10 | 10 | event/raider_meeting/choices/stone/approach |
| 약탈자들의 접선 장소 · 돌을 던져 싸움을 붙인다 · 쓰는 물건 · 돌멩이 | 1 | 1 | event/raider_meeting/choices/stone/items/stone |
| 약탈자들의 접선 장소 · 돌을 던져 싸움을 붙인다 · 모두 얻는 물건 | ammo_box | ammo_box | event/raider_meeting/choices/stone/reward/cards |
| 약탈자들의 접선 장소 · 돌을 던져 싸움을 붙인다 · 이 중 하나 | knife, bandage, canned_food | knife, bandage, canned_food | event/raider_meeting/choices/stone/reward/pool |
| 쫓아온 약탈자들 · 나오는 비중 | 0 | 0 | event/raider_hunt/weight |
| 쫓아온 약탈자들 · 판정에 쓰는 스탯 | agility | agility | check/raider_hunt/stat |
| 쫓아온 약탈자들 · 판정 목표 | 7 | 7 | check/raider_hunt/dc |
| 쫓아온 약탈자들 · 성공 확률(%) | -1 | -1 | check/raider_hunt/success_pct |
| 쫓아온 약탈자들 · 판정에 더하는 물건 · 연막탄 | 3 | 3 | check/raider_hunt/items/smoke_bomb |
| 쫓아온 약탈자들 · 그늘을 골라 빠져나간다 · 유물 확률(%) | 10 | 10 | event/raider_hunt/choices/risky/relic |
| 쫓아온 약탈자들 · 그늘을 골라 빠져나간다 · 모두 얻는 물건 | - | - | event/raider_hunt/choices/risky/reward/cards |
| 쫓아온 약탈자들 · 그늘을 골라 빠져나간다 · 이 중 하나 | ammo_box, matches, knife | ammo_box, matches, knife | event/raider_hunt/choices/risky/reward/pool |
| 쫓아온 약탈자들 · 훔친 것을 두고 물러난다 · 쓰는 물건 · 탄약 상자 | 1 | 1 | event/raider_hunt/choices/bribe/items/ammo_box |
| 쫓아온 약탈자들 · 하루 거리를 돌아서 간다 · 허기 | -9 | -9 | event/raider_hunt/choices/safe/effect/hunger |
| 쫓아온 약탈자들 · 하루 거리를 돌아서 간다 · 갈증 | -9 | -9 | event/raider_hunt/choices/safe/effect/thirst |
| 조종사의 신호 · 나오는 비중 | 0 | 0 | event/pilot_signal/weight |
| 조종사의 신호 · 판정에 쓰는 스탯 | strength | strength | check/pilot_signal/stat |
| 조종사의 신호 · 판정 목표 | 7 | 7 | check/pilot_signal/dc |
| 조종사의 신호 · 성공 확률(%) | -1 | -1 | check/pilot_signal/success_pct |
| 조종사의 신호 · 판정에 더하는 물건 · 밧줄 | 3 | 3 | check/pilot_signal/items/rope |
| 조종사의 신호 · 판정에 더하는 물건 · 단검 | 2 | 2 | check/pilot_signal/items/knife |
| 조종사의 신호 · 판정에 더하는 물건 · 도끼 | 1 | 1 | check/pilot_signal/items/axe |
| 조종사의 신호 · 나무에 올라 끌어내린다 · 체력 | -4 | -4 | event/pilot_signal/choices/risky/effect/hp |
| 조종사의 신호 · 나무에 올라 끌어내린다 · 유물 확률(%) | 12 | 12 | event/pilot_signal/choices/risky/relic |
| 조종사의 신호 · 나무에 올라 끌어내린다 · 모두 얻는 물건 | cloth | cloth | event/pilot_signal/choices/risky/reward/cards |
| 조종사의 신호 · 나무에 올라 끌어내린다 · 이 중 하나 | signal_flare, ammo_box, flashlight | signal_flare, ammo_box, flashlight | event/pilot_signal/choices/risky/reward/pool |
| 조종사의 신호 · 줄을 끊고 상처를 치료한다 · 쓰는 물건 · 붕대 | 1 | 1 | event/pilot_signal/choices/treat/items/bandage |
| 조종사의 신호 · 줄을 끊고 상처를 치료한다 · 필요한 물건 · 날붙이 종류 | 1 | 1 | event/pilot_signal/choices/treat/needs/@blade |
| 조종사의 신호 · 줄을 끊고 상처를 치료한다 · 모두 얻는 물건 | signal_flare | signal_flare | event/pilot_signal/choices/treat/reward/cards |
| 조종사의 신호 · 상처를 감아 주고 함께 간다 · 쓰는 물건 · 천 조각 | 1 | 1 | event/pilot_signal/choices/travel/items/cloth |
| 조종사의 신호 · 상처를 감아 주고 함께 간다 · 쓰는 물건 · 붕대 | 1 | 1 | event/pilot_signal/choices/travel/items/bandage |
| 조종사의 신호 · 상처를 감아 주고 함께 간다 · 쓰는 물건 · 하나만 있으면 됨 (1 = 예, 0 = 모두 필요) | 1 | 1 | event/pilot_signal/choices/travel/items_any |
| 조종사의 신호 · 늘어진 천만 걷어 간다 · 모두 얻는 물건 | cloth, rope | cloth, rope | event/pilot_signal/choices/safe/reward/cards |
| 약속한 보급 · 나오는 비중 | 0 | 0 | event/pilot_drop/weight |
| 약속한 보급 · 판정에 쓰는 스탯 | strength | strength | check/pilot_drop/stat |
| 약속한 보급 · 판정 목표 | 7 | 7 | check/pilot_drop/dc |
| 약속한 보급 · 성공 확률(%) | -1 | -1 | check/pilot_drop/success_pct |
| 약속한 보급 · 판정에 더하는 물건 · 지렛대 | 3 | 3 | check/pilot_drop/items/crowbar |
| 약속한 보급 · 판정에 더하는 물건 · 도끼 | 2 | 2 | check/pilot_drop/items/axe |
| 약속한 보급 · 그 자리에서 모두 뜯어낸다 · 체력 | -3 | -3 | event/pilot_drop/choices/risky/effect/hp |
| 약속한 보급 · 그 자리에서 모두 뜯어낸다 · 소음 | 2 | 2 | event/pilot_drop/choices/risky/effect/noise |
| 약속한 보급 · 그 자리에서 모두 뜯어낸다 · 유물 확률(%) | 45 | 45 | event/pilot_drop/choices/risky/relic |
| 약속한 보급 · 그 자리에서 모두 뜯어낸다 · 모두 얻는 물건 | medkit, ration_pack, ammo_box | medkit, ration_pack, ammo_box | event/pilot_drop/choices/risky/reward/cards |
| 약속한 보급 · 그 자리에서 모두 뜯어낸다 · 이 중 하나 | hunting_rifle, winter_coat, bulletproof_vest | hunting_rifle, winter_coat, bulletproof_vest | event/pilot_drop/choices/risky/reward/pool |
| 약속한 보급 · 겉에 묶인 것만 조용히 챙긴다 · 모두 얻는 물건 | ration_pack, medkit | ration_pack, medkit | event/pilot_drop/choices/safe/reward/cards |
| 구해 준 사람들 · 나오는 비중 | 0 | 0 | event/rescued_family/weight |
| 구해 준 사람들 · 판정에 쓰는 스탯 | finesse | finesse | check/rescued_family/stat |
| 구해 준 사람들 · 판정 목표 | 6 | 6 | check/rescued_family/dc |
| 구해 준 사람들 · 성공 확률(%) | -1 | -1 | check/rescued_family/success_pct |
| 구해 준 사람들 · 판정에 더하는 물건 · 덕트 테이프 | 2 | 2 | check/rescued_family/items/duct_tape |
| 구해 준 사람들 · 판정에 더하는 물건 · 만능 공구 | 3 | 3 | check/rescued_family/items/multitool |
| 구해 준 사람들 · 망가진 수레를 고쳐 준다 · 체력 | -3 | -3 | event/rescued_family/choices/risky/effect/hp |
| 구해 준 사람들 · 망가진 수레를 고쳐 준다 · 유물 확률(%) | 25 | 25 | event/rescued_family/choices/risky/relic |
| 구해 준 사람들 · 망가진 수레를 고쳐 준다 · 모두 얻는 물건 | canned_food, water_bottle | canned_food, water_bottle | event/rescued_family/choices/risky/reward/cards |
| 구해 준 사람들 · 망가진 수레를 고쳐 준다 · 이 중 하나 | medkit, winter_coat, ammo_box | medkit, winter_coat, ammo_box | event/rescued_family/choices/risky/reward/pool |
| 구해 준 사람들 · 무리가 있는 곳까지 바래다준다 · 갈증 | -4 | -4 | event/rescued_family/choices/escort/effect/thirst |
| 구해 준 사람들 · 무리가 있는 곳까지 바래다준다 · 행동력 | -1 | -1 | event/rescued_family/choices/escort/effect/ap |
| 구해 준 사람들 · 한 사람과 함께 길을 나선다 · 갈증 | -4 | -4 | event/rescued_family/choices/travel/effect/thirst |
| 구해 준 사람들 · 한 사람과 함께 길을 나선다 · 행동력 | -1 | -1 | event/rescued_family/choices/travel/effect/ap |
| 구해 준 사람들 · 아이의 선물만 고맙게 받는다 · 모두 얻는 물건 | chocolate | chocolate | event/rescued_family/choices/safe/reward/cards |
| 더는 들리지 않는 소리 · 나오는 비중 | 0 | 0 | event/silent_voice/weight |
| 더는 들리지 않는 소리 · 판정에 쓰는 스탯 | willpower | willpower | check/silent_voice/stat |
| 더는 들리지 않는 소리 · 판정 목표 | 6 | 6 | check/silent_voice/dc |
| 더는 들리지 않는 소리 · 성공 확률(%) | -1 | -1 | check/silent_voice/success_pct |
| 더는 들리지 않는 소리 · 판정에 더하는 물건 · 횃불 | 2 | 2 | check/silent_voice/items/torch |
| 더는 들리지 않는 소리 · 판정에 더하는 물건 · 초콜릿 | 1 | 1 | check/silent_voice/items/chocolate |
| 더는 들리지 않는 소리 · 안으로 들어가 확인한다 · 유물 확률(%) | 25 | 25 | event/silent_voice/choices/risky/relic |
| 더는 들리지 않는 소리 · 안으로 들어가 확인한다 · 모두 얻는 물건 | cloth | cloth | event/silent_voice/choices/risky/reward/cards |
| 더는 들리지 않는 소리 · 안으로 들어가 확인한다 · 이 중 하나 | medkit, ration_pack, ammo_box | medkit, ration_pack, ammo_box | event/silent_voice/choices/risky/reward/pool |
| 더는 들리지 않는 소리 · 불을 밝혀 두고 명복을 빈다 · 쓰는 물건 · 불씨 종류 | 1 | 1 | event/silent_voice/choices/mourn/items/@fire |
| 더는 들리지 않는 소리 · 이번에도 고개를 돌린다 · 정신력 | -7 | -7 | event/silent_voice/choices/safe/effect/stress |
| 지나친 사람의 자리 · 나오는 비중 | 0 | 0 | event/stranger_trace/weight |
| 지나친 사람의 자리 · 판정에 쓰는 스탯 | investigation | investigation | check/stranger_trace/stat |
| 지나친 사람의 자리 · 판정 목표 | 6 | 6 | check/stranger_trace/dc |
| 지나친 사람의 자리 · 성공 확률(%) | -1 | -1 | check/stranger_trace/success_pct |
| 지나친 사람의 자리 · 판정에 더하는 물건 · 횃불 | 2 | 2 | check/stranger_trace/items/torch |
| 지나친 사람의 자리 · 판정에 더하는 물건 · 손전등 | 2 | 2 | check/stranger_trace/items/flashlight |
| 지나친 사람의 자리 · 남은 발자국을 따라가 본다 · 유물 확률(%) | 18 | 18 | event/stranger_trace/choices/risky/relic |
| 지나친 사람의 자리 · 남은 발자국을 따라가 본다 · 모두 얻는 물건 | cloth | cloth | event/stranger_trace/choices/risky/reward/cards |
| 지나친 사람의 자리 · 남은 발자국을 따라가 본다 · 이 중 하나 | knife, bandage, ammo_box | knife, bandage, ammo_box | event/stranger_trace/choices/risky/reward/pool |
| 지나친 사람의 자리 · 담요 위에 먹을 것을 두고 간다 · 쓰는 물건 · 음식 종류 | 1 | 1 | event/stranger_trace/choices/leave/items/@food |
| 지나친 사람의 자리 · 못 본 척 지나간다 · 정신력 | -6 | -6 | event/stranger_trace/choices/safe/effect/stress |
| 개가 물어 온 것 · 나오는 비중 | 0 | 0 | event/dog_gift/weight |
| 개가 물어 온 것 · 판정에 쓰는 스탯 | investigation | investigation | check/dog_gift/stat |
| 개가 물어 온 것 · 판정 목표 | 5 | 5 | check/dog_gift/dc |
| 개가 물어 온 것 · 성공 확률(%) | -1 | -1 | check/dog_gift/success_pct |
| 개가 물어 온 것 · 판정에 더하는 물건 · 횃불 | 1 | 1 | check/dog_gift/items/torch |
| 개가 물어 온 것 · 판정에 더하는 물건 · 밧줄 | 1 | 1 | check/dog_gift/items/rope |
| 개가 물어 온 것 · 개가 온 길을 되짚어 본다 · 체력 | -3 | -3 | event/dog_gift/choices/risky/effect/hp |
| 개가 물어 온 것 · 개가 온 길을 되짚어 본다 · 유물 확률(%) | 15 | 15 | event/dog_gift/choices/risky/relic |
| 개가 물어 온 것 · 개가 온 길을 되짚어 본다 · 모두 얻는 물건 | dried_meat | dried_meat | event/dog_gift/choices/risky/reward/cards |
| 개가 물어 온 것 · 개가 온 길을 되짚어 본다 · 이 중 하나 | hide, rope, matches | hide, rope, matches | event/dog_gift/choices/risky/reward/pool |
| 개가 물어 온 것 · 먹을 것을 나눠 준다 · 유물 확률(%) | 20 | 20 | event/dog_gift/choices/feed/relic |
| 개가 물어 온 것 · 먹을 것을 나눠 준다 · 쓰는 물건 · 생고기 | 1 | 1 | event/dog_gift/choices/feed/items/raw_meat |
| 개가 물어 온 것 · 먹을 것을 나눠 준다 · 쓰는 물건 · 음식 종류 | 1 | 1 | event/dog_gift/choices/feed/items/@food |
| 개가 물어 온 것 · 먹을 것을 나눠 준다 · 쓰는 물건 · 하나만 있으면 됨 (1 = 예, 0 = 모두 필요) | 1 | 1 | event/dog_gift/choices/feed/items_any |
| 개가 물어 온 것 · 먹을 것을 나눠 준다 · 모두 얻는 물건 | dried_meat | dried_meat | event/dog_gift/choices/feed/reward/cards |
| 개가 물어 온 것 · 고맙게 받고 놓아준다 · 모두 얻는 물건 | dried_meat | dried_meat | event/dog_gift/choices/safe/reward/cards |
| 두고 온 조종사 · 나오는 비중 | 0 | 0 | event/pilot_left/weight |
| 두고 온 조종사 · 판정에 쓰는 스탯 | willpower | willpower | check/pilot_left/stat |
| 두고 온 조종사 · 판정 목표 | 6 | 6 | check/pilot_left/dc |
| 두고 온 조종사 · 성공 확률(%) | -1 | -1 | check/pilot_left/success_pct |
| 두고 온 조종사 · 판정에 더하는 물건 · 초콜릿 | 2 | 2 | check/pilot_left/items/chocolate |
| 두고 온 조종사 · 핑계 대지 않고 사과한다 · 유물 확률(%) | 10 | 10 | event/pilot_left/choices/risky/relic |
| 두고 온 조종사 · 핑계 대지 않고 사과한다 · 모두 얻는 물건 | - | - | event/pilot_left/choices/risky/reward/cards |
| 두고 온 조종사 · 핑계 대지 않고 사과한다 · 이 중 하나 | signal_flare, ammo_box, flashlight | signal_flare, ammo_box, flashlight | event/pilot_left/choices/risky/reward/pool |
| 두고 온 조종사 · 늦었지만 다리를 치료해 준다 · 쓰는 물건 · 붕대 | 1 | 1 | event/pilot_left/choices/treat/items/bandage |
| 두고 온 조종사 · 말없이 지나친다 · 정신력 | -8 | -8 | event/pilot_left/choices/safe/effect/stress |
| 생존자 무리 · 판정에 쓰는 스탯 | willpower | willpower | roll/survivor_group/stat |
| 생존자 무리 · 성공 확률(%) | -1 | -1 | roll/survivor_group/success_pct |
| 생존자 무리 · 판정에 더하는 물건 · 구급상자 | 2 | 2 | roll/survivor_group/items/medkit |
| 생존자 무리 · 판정에 더하는 물건 · 무전 단서 | 1 | 1 | roll/survivor_group/items/radio_clue |
| 생존자 무리 · 판정에 더하는 물건 · 초콜릿 | 1 | 1 | roll/survivor_group/items/chocolate |
| 변이의 징후 · 판정에 쓰는 스탯 | willpower | willpower | roll/mutation/stat |
| 변이의 징후 · 판정 목표 | 6 | 6 | roll/mutation/dc |
| 변이의 징후 · 성공 확률(%) | -1 | -1 | roll/mutation/success_pct |
| 변이의 징후 · 판정에 더하는 물건 · 진통제 | 2 | 2 | roll/mutation/items/painkiller |
| 동료들의 다툼 · 판정에 쓰는 스탯 | willpower | willpower | roll/companion_quarrel/stat |
| 동료들의 다툼 · 판정 목표 | 7 | 7 | roll/companion_quarrel/dc |
| 동료들의 다툼 · 성공 확률(%) | -1 | -1 | roll/companion_quarrel/success_pct |
| 동료들의 다툼 · 판정에 더하는 물건 · 초콜릿 | 2 | 2 | roll/companion_quarrel/items/chocolate |
| 토끼 발견 · 판정에 쓰는 스탯 | agility | agility | roll/hunt_rabbit/stat |
| 토끼 발견 · 판정 목표 | 7 | 7 | roll/hunt_rabbit/dc |
| 토끼 발견 · 성공 확률(%) | -1 | -1 | roll/hunt_rabbit/success_pct |
| 토끼 발견 · 판정에 더하는 물건 · 창 | 2 | 2 | roll/hunt_rabbit/items/spear |
| 토끼 발견 · 판정에 더하는 물건 · 단검 | 1 | 1 | roll/hunt_rabbit/items/knife |
| 토끼 발견 · 판정에 더하는 물건 · 조잡한 고철 칼 | 1 | 1 | roll/hunt_rabbit/items/scrap_knife |
| 토끼 발견 · 판정에 더하는 물건 · 마체테 | 1 | 1 | roll/hunt_rabbit/items/machete |
| 토끼 발견 · 판정에 더하는 물건 · 권총 | 3 | 3 | roll/hunt_rabbit/items/pistol |
| 토끼 발견 · 판정에 더하는 물건 · 사냥용 소총 | 5 | 5 | roll/hunt_rabbit/items/hunting_rifle |
| 토끼 발견 · 판정에 더하는 물건 · 산탄총 | 6 | 6 | roll/hunt_rabbit/items/shotgun |
| 사슴 발견 · 판정에 쓰는 스탯 | agility | agility | roll/hunt_deer/stat |
| 사슴 발견 · 판정 목표 | 10 | 10 | roll/hunt_deer/dc |
| 사슴 발견 · 성공 확률(%) | -1 | -1 | roll/hunt_deer/success_pct |
| 사슴 발견 · 판정에 더하는 물건 · 창 | 2 | 2 | roll/hunt_deer/items/spear |
| 사슴 발견 · 판정에 더하는 물건 · 단검 | 1 | 1 | roll/hunt_deer/items/knife |
| 사슴 발견 · 판정에 더하는 물건 · 조잡한 고철 칼 | 1 | 1 | roll/hunt_deer/items/scrap_knife |
| 사슴 발견 · 판정에 더하는 물건 · 마체테 | 1 | 1 | roll/hunt_deer/items/machete |
| 사슴 발견 · 판정에 더하는 물건 · 권총 | 3 | 3 | roll/hunt_deer/items/pistol |
| 사슴 발견 · 판정에 더하는 물건 · 산탄총 | 5 | 5 | roll/hunt_deer/items/shotgun |
| 사슴 발견 · 판정에 더하는 물건 · 사냥용 소총 | 6 | 6 | roll/hunt_deer/items/hunting_rifle |
| 종합병원 · 심층 수색 · 판정에 쓰는 스탯 | auto | auto | roll/deep_hospital/stat |
| 종합병원 · 심층 수색 · 판정 목표 | 8 | 8 | roll/deep_hospital/dc |
| 종합병원 · 심층 수색 · 성공 확률(%) | -1 | -1 | roll/deep_hospital/success_pct |
| 종합병원 · 심층 수색 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | roll/deep_hospital/items/crowbar |
| 종합병원 · 심층 수색 · 판정에 더하는 물건 · 자물쇠따개 | 2 | 2 | roll/deep_hospital/items/lockpick |
| 군부대 · 심층 수색 · 판정에 쓰는 스탯 | auto | auto | roll/deep_military_base/stat |
| 군부대 · 심층 수색 · 판정 목표 | 8 | 8 | roll/deep_military_base/dc |
| 군부대 · 심층 수색 · 성공 확률(%) | -1 | -1 | roll/deep_military_base/success_pct |
| 군부대 · 심층 수색 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | roll/deep_military_base/items/crowbar |
| 군부대 · 심층 수색 · 판정에 더하는 물건 · 자물쇠따개 | 2 | 2 | roll/deep_military_base/items/lockpick |
| 연구소 · 심층 수색 · 판정에 쓰는 스탯 | auto | auto | roll/deep_research_lab/stat |
| 연구소 · 심층 수색 · 판정 목표 | 8 | 8 | roll/deep_research_lab/dc |
| 연구소 · 심층 수색 · 성공 확률(%) | -1 | -1 | roll/deep_research_lab/success_pct |
| 연구소 · 심층 수색 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | roll/deep_research_lab/items/crowbar |
| 연구소 · 심층 수색 · 판정에 더하는 물건 · 자물쇠따개 | 2 | 2 | roll/deep_research_lab/items/lockpick |
| 쓰레기장 · 심층 수색 · 판정에 쓰는 스탯 | auto | auto | roll/deep_junkyard/stat |
| 쓰레기장 · 심층 수색 · 판정 목표 | 5 | 5 | roll/deep_junkyard/dc |
| 쓰레기장 · 심층 수색 · 성공 확률(%) | -1 | -1 | roll/deep_junkyard/success_pct |
| 쓰레기장 · 심층 수색 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | roll/deep_junkyard/items/crowbar |
| 쓰레기장 · 심층 수색 · 판정에 더하는 물건 · 자물쇠따개 | 2 | 2 | roll/deep_junkyard/items/lockpick |
| 통신탑 · 심층 수색 · 판정에 쓰는 스탯 | auto | auto | roll/deep_radio_tower/stat |
| 통신탑 · 심층 수색 · 판정 목표 | 7 | 7 | roll/deep_radio_tower/dc |
| 통신탑 · 심층 수색 · 성공 확률(%) | -1 | -1 | roll/deep_radio_tower/success_pct |
| 통신탑 · 심층 수색 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | roll/deep_radio_tower/items/crowbar |
| 통신탑 · 심층 수색 · 판정에 더하는 물건 · 자물쇠따개 | 2 | 2 | roll/deep_radio_tower/items/lockpick |
| 약탈꾼 마을 · 심층 수색 · 판정에 쓰는 스탯 | auto | auto | roll/deep_raider_village/stat |
| 약탈꾼 마을 · 심층 수색 · 판정 목표 | 8 | 8 | roll/deep_raider_village/dc |
| 약탈꾼 마을 · 심층 수색 · 성공 확률(%) | -1 | -1 | roll/deep_raider_village/success_pct |
| 약탈꾼 마을 · 심층 수색 · 판정에 더하는 물건 · 지렛대 | 2 | 2 | roll/deep_raider_village/items/crowbar |
| 약탈꾼 마을 · 심층 수색 · 판정에 더하는 물건 · 자물쇠따개 | 2 | 2 | roll/deep_raider_village/items/lockpick |

## 얻는 물건

| 항목 | 지금 값 | 기본값 | 경로 |
|---|---|---|---|
| 평지 · 채집에 드는 행동 | 1 | 1 | forage/plain/ap_cost |
| 평지 · 남는 흔적 | 0 | 0 | forage/plain/traces |
| 평지 · 나뭇가지 | 10 | 10 | forage/plain/drops/branch |
| 평지 · 야생 약초 | 30 | 30 | forage/plain/drops/wild_herb |
| 평지 · 천 조각 | 15 | 15 | forage/plain/drops/cloth |
| 평지 · 산딸기 | 10 | 10 | forage/plain/drops/wild_berry |
| 숲 · 채집에 드는 행동 | 1 | 1 | forage/forest/ap_cost |
| 숲 · 남는 흔적 | 0 | 0 | forage/forest/traces |
| 숲 · 나뭇가지 | 65 | 65 | forage/forest/drops/branch |
| 숲 · 산딸기 | 20 | 20 | forage/forest/drops/wild_berry |
| 숲 · 밧줄 | 15 | 15 | forage/forest/drops/rope |
| 숲 · 나뭇가지 2개 (%) | 20 | 20 | count/forage/forest/branch/2 |
| 언덕 · 채집에 드는 행동 | 1 | 1 | forage/hill/ap_cost |
| 언덕 · 남는 흔적 | 0 | 0 | forage/hill/traces |
| 언덕 · 돌멩이 | 40 | 40 | forage/hill/drops/stone |
| 언덕 · 부싯돌 | 25 | 25 | forage/hill/drops/flint |
| 언덕 · 나뭇가지 | 20 | 20 | forage/hill/drops/branch |
| 언덕 · 야생 약초 | 15 | 15 | forage/hill/drops/wild_herb |
| 언덕 · 야생 약초 2개 (%) | 20 | 20 | count/forage/hill/wild_herb/2 |
| 습지 · 채집에 드는 행동 | 1 | 1 | forage/marsh/ap_cost |
| 습지 · 남는 흔적 | 0 | 0 | forage/marsh/traces |
| 습지 · 야생 약초 | 45 | 45 | forage/marsh/drops/wild_herb |
| 습지 · 산딸기 | 20 | 20 | forage/marsh/drops/wild_berry |
| 습지 · 나뭇가지 | 20 | 20 | forage/marsh/drops/branch |
| 습지 · 생수병 | 15 | 15 | forage/marsh/drops/water_bottle |
| 습지 · 빈 물병 | 10 | 10 | forage/marsh/drops/empty_bottle |
| 폐허 · 채집에 드는 행동 | 1 | 1 | forage/ruins/ap_cost |
| 폐허 · 남는 흔적 | 1 | 1 | forage/ruins/traces |
| 폐허 · 고철 | 35 | 35 | forage/ruins/drops/scrap_metal |
| 폐허 · 천 조각 | 25 | 25 | forage/ruins/drops/cloth |
| 폐허 · 밧줄 | 15 | 15 | forage/ruins/drops/rope |
| 폐허 · 덕트 테이프 | 10 | 10 | forage/ruins/drops/duct_tape |
| 폐허 · 통조림 | 8 | 8 | forage/ruins/drops/canned_food |
| 폐허 · 붕대 | 7 | 7 | forage/ruins/drops/bandage |
| 폐허 · 성냥 | 8 | 8 | forage/ruins/drops/matches |
| 폐허 · 도끼 | 5 | 5 | forage/ruins/drops/axe |
| 폐허 · 쇠파이프 | 6 | 6 | forage/ruins/drops/iron_pipe |
| 농지 · 채집에 드는 행동 | 1 | 1 | forage/farmland/ap_cost |
| 농지 · 남는 흔적 | 0 | 0 | forage/farmland/traces |
| 농지 · 산딸기 | 55 | 55 | forage/farmland/drops/wild_berry |
| 농지 · 야생 약초 | 20 | 20 | forage/farmland/drops/wild_herb |
| 농지 · 통조림 | 10 | 10 | forage/farmland/drops/canned_food |
| 농지 · 산딸기 2개 (%) | 15 | 15 | count/forage/farmland/wild_berry/2 |
| 농지 · 산딸기 3개 (%) | 5 | 5 | count/forage/farmland/wild_berry/3 |
| 도시 · 채집에 드는 행동 | 1 | 1 | forage/city/ap_cost |
| 도시 · 남는 흔적 | 2 | 2 | forage/city/traces |
| 도시 · 붕대 | 16 | 16 | forage/city/drops/bandage |
| 도시 · 통조림 | 14 | 14 | forage/city/drops/canned_food |
| 도시 · 주사기 | 8 | 8 | forage/city/drops/syringe |
| 도시 · 항생제 | 7 | 7 | forage/city/drops/antibiotics |
| 도시 · 구급상자 | 5 | 5 | forage/city/drops/medkit |
| 도시 · 손전등 | 5 | 5 | forage/city/drops/flashlight |
| 도시 · 만능 공구 | 5 | 5 | forage/city/drops/multitool |
| 도시 · 지렛대 | 10 | 10 | forage/city/drops/crowbar |
| 도시 · 자물쇠따개 | 8 | 8 | forage/city/drops/lockpick |
| 도시 · 덕트 테이프 | 10 | 10 | forage/city/drops/duct_tape |
| 도시 · 갈고리 밧줄 | 5 | 5 | forage/city/drops/grappling_hook |
| 도시 · 통조림 2개 (%) | 10 | 10 | count/forage/city/canned_food/2 |
| 도시 · 항생제 2개 (%) | 10 | 10 | count/forage/city/antibiotics/2 |
| 도시 · 덕트 테이프 2개 (%) | 10 | 10 | count/forage/city/duct_tape/2 |
| 폐가 · 통조림 | 25 | 25 | poi/house/canned_food |
| 폐가 · 붕대 | 10 | 10 | poi/house/bandage |
| 폐가 · 진통제 | 15 | 15 | poi/house/painkiller |
| 폐가 · 생수병 | 10 | 10 | poi/house/water_bottle |
| 폐가 · 덕트 테이프 | 5 | 5 | poi/house/duct_tape |
| 폐가 · 성냥 | 12 | 12 | poi/house/matches |
| 폐가 · 에너지 음료 | 6 | 6 | poi/house/energy_drink |
| 폐가 · 손전등 | 6 | 6 | poi/house/flashlight |
| 폐가 · 가죽 재킷 | 4 | 4 | poi/house/leather_vest |
| 폐가 · 초콜릿 | 6 | 6 | poi/house/chocolate |
| 폐가 · 커피 | 4 | 4 | poi/house/coffee |
| 폐가 · 책 | 4 | 4 | poi/house/book |
| 야영 텐트 · 성냥 | 15 | 15 | poi/tent/matches |
| 야영 텐트 · 육포 | 20 | 20 | poi/tent/dried_meat |
| 야영 텐트 · 생수병 | 20 | 20 | poi/tent/water_bottle |
| 야영 텐트 · 붕대 | 15 | 15 | poi/tent/bandage |
| 야영 텐트 · 밧줄 | 15 | 15 | poi/tent/rope |
| 야영 텐트 · 단검 | 25 | 25 | poi/tent/knife |
| 야영 텐트 · 나침반 | 6 | 6 | poi/tent/compass |
| 야영 텐트 · 초콜릿 | 5 | 5 | poi/tent/chocolate |
| 야영 텐트 · 카드 한 벌 | 4 | 4 | poi/tent/playing_cards |
| 야영 텐트 · 육포 2개 (%) | 5 | 5 | count/poi/tent/dried_meat/2 |
| 보급 초소 · 통조림 | 25 | 25 | poi/supply_post/canned_food |
| 보급 초소 · 구급상자 | 20 | 20 | poi/supply_post/medkit |
| 보급 초소 · 생수병 | 20 | 20 | poi/supply_post/water_bottle |
| 보급 초소 · 항생제 | 15 | 15 | poi/supply_post/antibiotics |
| 보급 초소 · 연막탄 | 15 | 15 | poi/supply_post/smoke_bomb |
| 보급 초소 · 주사기 | 10 | 10 | poi/supply_post/syringe |
| 보급 초소 · 에너지 음료 | 10 | 10 | poi/supply_post/energy_drink |
| 보급 초소 · 헬멧 | 5 | 5 | poi/supply_post/helmet |
| 보급 초소 · 쌍안경 | 5 | 5 | poi/supply_post/binoculars |
| 보급 초소 · 초콜릿 | 6 | 6 | poi/supply_post/chocolate |
| 보급 초소 · 커피 | 5 | 5 | poi/supply_post/coffee |
| 보급 초소 · 연막탄 2개 (%) | 10 | 10 | count/poi/supply_post/smoke_bomb/2 |
| 보급 초소 · 연막탄 3개 (%) | 5 | 5 | count/poi/supply_post/smoke_bomb/3 |
| 풍차 · 휴대용 펌프 | 10 | 10 | poi/windmill/hand_pump |
| 풍차 · 밧줄 | 45 | 45 | poi/windmill/rope |
| 풍차 · 나뭇가지 | 20 | 20 | poi/windmill/branch |
| 풍차 · 도끼 | 12 | 12 | poi/windmill/axe |
| 풍차 · 덕트 테이프 | 10 | 10 | poi/windmill/duct_tape |
| 풍차 · 고철 | 10 | 10 | poi/windmill/scrap_metal |
| 풍차 · 밧줄 2개 (%) | 10 | 10 | count/poi/windmill/rope/2 |
| 연구소 · 항생제 | 30 | 30 | poi/lab/antibiotics |
| 연구소 · 주사기 | 30 | 30 | poi/lab/syringe |
| 연구소 · 소독약 | 25 | 25 | poi/lab/disinfectant |
| 연구소 · 진통제 | 15 | 15 | poi/lab/painkiller |
| 연구소 · 책 | 30 | 30 | poi/lab/book |
| 연구소 · 배양 시약 | 5 | 5 | poi/lab/culture_reagent |
| 연구소 · 에너지 음료 | 20 | 20 | poi/lab/energy_drink |
| 연구소 · 방한 외투 | 2 | 2 | poi/lab/winter_coat |
| 연구소 · 책 2개 (%) | 10 | 10 | count/poi/lab/book/2 |
| 동굴 · 부싯돌 | 30 | 30 | poi/cave/flint |
| 동굴 · 돌멩이 | 40 | 40 | poi/cave/stone |
| 동굴 · 횃불 | 20 | 20 | poi/cave/torch |
| 동굴 · 밧줄 | 15 | 15 | poi/cave/rope |
| 동굴 · 갈고리 밧줄 | 10 | 10 | poi/cave/grappling_hook |
| 동굴 · 성냥 | 10 | 10 | poi/cave/matches |
| 동굴 · 조명탄 | 10 | 10 | poi/cave/signal_flare |
| 고대 거목 · 야생 약초 | 45 | 45 | special/ancient_grove/wild_herb |
| 고대 거목 · 산딸기 | 35 | 35 | special/ancient_grove/wild_berry |
| 고대 거목 · 나뭇가지 | 20 | 20 | special/ancient_grove/branch |
| 고대 거목 · 쌍안경 | 10 | 10 | special/ancient_grove/binoculars |
| 고대 거목 · 산딸기 2개 (%) | 50 | 50 | count/special/ancient_grove/wild_berry/2 |
| 고대 거목 · 산딸기 3개 (%) | 50 | 50 | count/special/ancient_grove/wild_berry/3 |
| 종합병원 · 붕대 | 25 | 25 | special/hospital/bandage |
| 종합병원 · 항생제 | 20 | 20 | special/hospital/antibiotics |
| 종합병원 · 진통제 | 20 | 20 | special/hospital/painkiller |
| 종합병원 · 소독약 | 20 | 20 | special/hospital/disinfectant |
| 종합병원 · 구급상자 | 15 | 15 | special/hospital/medkit |
| 종합병원 · 주사기 | 10 | 10 | special/hospital/syringe |
| 종합병원 · 붕대 2개 (%) | 10 | 10 | count/special/hospital/bandage/2 |
| 종합병원 · 항생제 2개 (%) | 10 | 10 | count/special/hospital/antibiotics/2 |
| 종합병원 · 진통제 2개 (%) | 10 | 10 | count/special/hospital/painkiller/2 |
| 종합병원 · 소독약 2개 (%) | 10 | 10 | count/special/hospital/disinfectant/2 |
| 군부대 · 전투식량 | 30 | 30 | special/military_base/ration_pack |
| 군부대 · 탄약 상자 | 22 | 22 | special/military_base/ammo_box |
| 군부대 · 붕대 | 15 | 15 | special/military_base/bandage |
| 군부대 · 연막탄 | 12 | 12 | special/military_base/smoke_bomb |
| 군부대 · 조명탄 | 10 | 10 | special/military_base/signal_flare |
| 군부대 · 권총 | 8 | 8 | special/military_base/pistol |
| 군부대 · 에너지 음료 | 8 | 8 | special/military_base/energy_drink |
| 군부대 · 헬멧 | 6 | 6 | special/military_base/helmet |
| 군부대 · 초콜릿 | 5 | 5 | special/military_base/chocolate |
| 군부대 · 카드 한 벌 | 4 | 4 | special/military_base/playing_cards |
| 군부대 · 연막탄 2개 (%) | 10 | 10 | count/special/military_base/smoke_bomb/2 |
| 군부대 · 권총 2개 (%) | 10 | 10 | count/special/military_base/pistol/2 |
| 군부대 · 카드 한 벌 2개 (%) | 10 | 10 | count/special/military_base/playing_cards/2 |
| 쓰레기장 · 빈 물병 | 28 | 28 | special/junkyard/empty_bottle |
| 쓰레기장 · 고철 | 28 | 28 | special/junkyard/scrap_metal |
| 쓰레기장 · 천 조각 | 22 | 22 | special/junkyard/cloth |
| 쓰레기장 · 덕트 테이프 | 22 | 22 | special/junkyard/duct_tape |
| 쓰레기장 · 휴대용 펌프 | 6 | 6 | special/junkyard/hand_pump |
| 쓰레기장 · 쇠파이프 | 8 | 8 | special/junkyard/iron_pipe |
| 쓰레기장 · 빈 물병 2개 (%) | 10 | 10 | count/special/junkyard/empty_bottle/2 |
| 쓰레기장 · 고철 2개 (%) | 20 | 20 | count/special/junkyard/scrap_metal/2 |
| 쓰레기장 · 고철 3개 (%) | 10 | 10 | count/special/junkyard/scrap_metal/3 |
| 쓰레기장 · 천 조각 2개 (%) | 10 | 10 | count/special/junkyard/cloth/2 |
| 통신탑 · 무전 단서 | 20 | 20 | special/radio_tower/radio_clue |
| 통신탑 · 고철 | 25 | 25 | special/radio_tower/scrap_metal |
| 통신탑 · 덕트 테이프 | 20 | 20 | special/radio_tower/duct_tape |
| 통신탑 · 통조림 | 20 | 20 | special/radio_tower/canned_food |
| 통신탑 · 손전등 | 10 | 10 | special/radio_tower/flashlight |
| 통신탑 · 쌍안경 | 10 | 10 | special/radio_tower/binoculars |
| 약탈꾼 마을 · 통조림 | 22 | 22 | special/raider_village/canned_food |
| 약탈꾼 마을 · 생수병 | 18 | 18 | special/raider_village/water_bottle |
| 약탈꾼 마을 · 탄약 상자 | 18 | 18 | special/raider_village/ammo_box |
| 약탈꾼 마을 · 밧줄 | 14 | 14 | special/raider_village/rope |
| 약탈꾼 마을 · 단검 | 10 | 10 | special/raider_village/knife |
| 약탈꾼 마을 · 도끼 | 10 | 10 | special/raider_village/axe |
| 약탈꾼 마을 · 마체테 | 8 | 8 | special/raider_village/machete |
| 약탈꾼 마을 · 권총 | 8 | 8 | special/raider_village/pistol |
| 약탈꾼 마을 · 초콜릿 | 6 | 6 | special/raider_village/chocolate |
| 약탈꾼 마을 · 책 | 5 | 5 | special/raider_village/book |
| 약탈꾼 마을 · 통조림 2개 (%) | 10 | 10 | count/special/raider_village/canned_food/2 |
| 약탈꾼 마을 · 단검 2개 (%) | 10 | 10 | count/special/raider_village/knife/2 |
| 완전 오염 지대 · 변이 샘플 | 20 | 20 | special/contaminated_zone/mutation_sample |
| 완전 오염 지대 · 고철 | 25 | 25 | special/contaminated_zone/scrap_metal |
| 완전 오염 지대 · 천 조각 | 20 | 20 | special/contaminated_zone/cloth |
| 완전 오염 지대 · 소독약 | 20 | 20 | special/contaminated_zone/disinfectant |
| 완전 오염 지대 · 오염수 | 10 | 10 | special/contaminated_zone/polluted_water |
| 완전 오염 지대 · 오염수 2개 (%) | 10 | 10 | count/special/contaminated_zone/polluted_water/2 |
| 종합병원 · 심층 수색 · 구급상자 | 24 | 24 | deep/hospital/medkit |
| 종합병원 · 심층 수색 · 항생제 | 24 | 24 | deep/hospital/antibiotics |
| 종합병원 · 심층 수색 · 주사기 | 18 | 18 | deep/hospital/syringe |
| 종합병원 · 심층 수색 · 진통제 | 12 | 12 | deep/hospital/painkiller |
| 종합병원 · 심층 수색 · 소독약 | 12 | 12 | deep/hospital/disinfectant |
| 종합병원 · 심층 수색 · 변이 샘플 | 12 | 12 | deep/hospital/mutation_sample |
| 종합병원 · 심층 수색 · 구급상자 2개 (%) | 10 | 10 | count/deep/hospital/medkit/2 |
| 종합병원 · 심층 수색 · 항생제 2개 (%) | 10 | 10 | count/deep/hospital/antibiotics/2 |
| 종합병원 · 심층 수색 · 주사기 2개 (%) | 10 | 10 | count/deep/hospital/syringe/2 |
| 종합병원 · 심층 수색 · 진통제 2개 (%) | 10 | 10 | count/deep/hospital/painkiller/2 |
| 군부대 · 심층 수색 · 탄약 상자 | 28 | 28 | deep/military_base/ammo_box |
| 군부대 · 심층 수색 · 전투식량 | 22 | 22 | deep/military_base/ration_pack |
| 군부대 · 심층 수색 · 권총 | 14 | 14 | deep/military_base/pistol |
| 군부대 · 심층 수색 · 산탄총 | 10 | 10 | deep/military_base/shotgun |
| 군부대 · 심층 수색 · 사냥용 소총 | 10 | 10 | deep/military_base/hunting_rifle |
| 군부대 · 심층 수색 · 구급상자 | 10 | 10 | deep/military_base/medkit |
| 군부대 · 심층 수색 · 조명탄 | 6 | 6 | deep/military_base/signal_flare |
| 군부대 · 심층 수색 · 배양 시약 | 18 | 18 | deep/military_base/culture_reagent |
| 군부대 · 심층 수색 · 방탄조끼 | 9 | 9 | deep/military_base/bulletproof_vest |
| 군부대 · 심층 수색 · 헬멧 | 8 | 8 | deep/military_base/helmet |
| 군부대 · 심층 수색 · 쌍안경 | 8 | 8 | deep/military_base/binoculars |
| 군부대 · 심층 수색 · 전투식량 2개 (%) | 10 | 10 | count/deep/military_base/ration_pack/2 |
| 군부대 · 심층 수색 · 권총 2개 (%) | 10 | 10 | count/deep/military_base/pistol/2 |
| 연구소 · 심층 수색 · 항생제 | 28 | 28 | deep/research_lab/antibiotics |
| 연구소 · 심층 수색 · 주사기 | 26 | 26 | deep/research_lab/syringe |
| 연구소 · 심층 수색 · 구급상자 | 20 | 20 | deep/research_lab/medkit |
| 연구소 · 심층 수색 · 정수 알약 | 14 | 14 | deep/research_lab/purification_tablet |
| 연구소 · 심층 수색 · 소독약 | 12 | 12 | deep/research_lab/disinfectant |
| 연구소 · 심층 수색 · 배양 시약 | 5 | 5 | deep/research_lab/culture_reagent |
| 쓰레기장 · 심층 수색 · 고철 | 26 | 26 | deep/junkyard/scrap_metal |
| 쓰레기장 · 심층 수색 · 덕트 테이프 | 24 | 24 | deep/junkyard/duct_tape |
| 쓰레기장 · 심층 수색 · 천 조각 | 18 | 18 | deep/junkyard/cloth |
| 쓰레기장 · 심층 수색 · 빈 물병 | 14 | 14 | deep/junkyard/empty_bottle |
| 쓰레기장 · 심층 수색 · 밧줄 | 10 | 10 | deep/junkyard/rope |
| 쓰레기장 · 심층 수색 · 지렛대 | 8 | 8 | deep/junkyard/crowbar |
| 쓰레기장 · 심층 수색 · 쇠파이프 | 8 | 8 | deep/junkyard/iron_pipe |
| 쓰레기장 · 심층 수색 · 만능 공구 | 8 | 8 | deep/junkyard/multitool |
| 쓰레기장 · 심층 수색 · 고철 2개 (%) | 10 | 10 | count/deep/junkyard/scrap_metal/2 |
| 쓰레기장 · 심층 수색 · 고철 3개 (%) | 10 | 10 | count/deep/junkyard/scrap_metal/3 |
| 쓰레기장 · 심층 수색 · 덕트 테이프 2개 (%) | 10 | 10 | count/deep/junkyard/duct_tape/2 |
| 쓰레기장 · 심층 수색 · 덕트 테이프 3개 (%) | 10 | 10 | count/deep/junkyard/duct_tape/3 |
| 쓰레기장 · 심층 수색 · 천 조각 2개 (%) | 10 | 10 | count/deep/junkyard/cloth/2 |
| 쓰레기장 · 심층 수색 · 천 조각 3개 (%) | 10 | 10 | count/deep/junkyard/cloth/3 |
| 쓰레기장 · 심층 수색 · 빈 물병 2개 (%) | 10 | 10 | count/deep/junkyard/empty_bottle/2 |
| 통신탑 · 심층 수색 · 무전 단서 | 14 | 14 | deep/radio_tower/radio_clue |
| 통신탑 · 심층 수색 · 조명탄 | 20 | 20 | deep/radio_tower/signal_flare |
| 통신탑 · 심층 수색 · 덕트 테이프 | 20 | 20 | deep/radio_tower/duct_tape |
| 통신탑 · 심층 수색 · 고철 | 20 | 20 | deep/radio_tower/scrap_metal |
| 통신탑 · 심층 수색 · 전투식량 | 14 | 14 | deep/radio_tower/ration_pack |
| 통신탑 · 심층 수색 · 나침반 | 12 | 12 | deep/radio_tower/compass |
| 통신탑 · 심층 수색 · 쌍안경 | 10 | 10 | deep/radio_tower/binoculars |
| 약탈꾼 마을 · 심층 수색 · 탄약 상자 | 24 | 24 | deep/raider_village/ammo_box |
| 약탈꾼 마을 · 심층 수색 · 산탄총 | 12 | 12 | deep/raider_village/shotgun |
| 약탈꾼 마을 · 심층 수색 · 권총 | 12 | 12 | deep/raider_village/pistol |
| 약탈꾼 마을 · 심층 수색 · 사냥용 소총 | 10 | 10 | deep/raider_village/hunting_rifle |
| 약탈꾼 마을 · 심층 수색 · 도끼 | 12 | 12 | deep/raider_village/axe |
| 약탈꾼 마을 · 심층 수색 · 전투식량 | 16 | 16 | deep/raider_village/ration_pack |
| 약탈꾼 마을 · 심층 수색 · 구급상자 | 14 | 14 | deep/raider_village/medkit |
| 약탈꾼 마을 · 심층 수색 · 배양 시약 | 10 | 10 | deep/raider_village/culture_reagent |
| 약탈꾼 마을 · 심층 수색 · 마체테 | 8 | 8 | deep/raider_village/machete |
| 약탈꾼 마을 · 심층 수색 · 방탄조끼 | 5 | 5 | deep/raider_village/bulletproof_vest |
| 약탈꾼 마을 · 심층 수색 · 음악 상자 | 5 | 5 | deep/raider_village/music_box |

## 적

| 항목 | 지금 값 | 기본값 | 경로 |
|---|---|---|---|
| 적 상한 시작값(1일차) | 8 | 8 | enemy_cap_min |
| 적 상한 최대값 | 20 | 20 | enemy_cap_max |
| 하룻밤 최대 등장 수 | 6 | 6 | enemy_spawn_per_turn |
| 이동 중 등장 확률(%) | 30 | 30 | move_spawn_pct |
| 새 칸의 배회 적 확률(%) | 15 | 15 | wander_spawn_pct |
| 위기 간격(일) | 10 | 10 | crisis_interval |
| 덫 피해 | 8 | 8 | trap_damage |
| 둥지 간격(일) | 7 | 7 | nest_interval |
| 둥지를 태울 때 유물 확률(%) | 30 | 30 | nest_relic_pct |
| 경계가 시작되는 날 | 4 | 4 | scaling/start_day/alert |
| 위기가 시작되는 날 | 14 | 14 | scaling/start_day/crisis |
| 좀비 · 나오는 비율(%) | 110 | 110 | enemy_share/zombie |
| 좀비 · 체력 | 18 | 18 | enemy/zombie/max_hp |
| 좀비 · 공격력 | 4 | 4 | enemy/zombie/attack |
| 좀비 · 방어력 | 1 | 1 | enemy/zombie/defense |
| 좀비 · 민첩 | 1 | 1 | enemy/zombie/agility |
| 좀비 · 전리품 | cloth, polluted_water | cloth, polluted_water | enemy/zombie/reward_cards |
| 약탈자 · 나오는 비율(%) | 90 | 90 | enemy_share/raider |
| 약탈자 · 체력 | 24 | 24 | enemy/raider/max_hp |
| 약탈자 · 공격력 | 5 | 5 | enemy/raider/attack |
| 약탈자 · 방어력 | 2 | 2 | enemy/raider/defense |
| 약탈자 · 민첩 | 3 | 3 | enemy/raider/agility |
| 약탈자 · 전리품 | canned_food, bandage, scrap_knife | canned_food, bandage, scrap_knife | enemy/raider/reward_cards |
| 야생 들개 · 나오는 비율(%) | 100 | 100 | enemy_share/feral_dog |
| 야생 들개 · 체력 | 17 | 17 | enemy/feral_dog/max_hp |
| 야생 들개 · 공격력 | 4 | 4 | enemy/feral_dog/attack |
| 야생 들개 · 방어력 | 0 | 0 | enemy/feral_dog/defense |
| 야생 들개 · 민첩 | 4 | 4 | enemy/feral_dog/agility |
| 야생 들개 · 전리품 | wild_herb, raw_meat | wild_herb, raw_meat | enemy/feral_dog/reward_cards |
| 방랑 약탈꾼 · 나오는 비율(%) | 80 | 80 | enemy_share/scavenger |
| 방랑 약탈꾼 · 체력 | 22 | 22 | enemy/scavenger/max_hp |
| 방랑 약탈꾼 · 공격력 | 4 | 4 | enemy/scavenger/attack |
| 방랑 약탈꾼 · 방어력 | 1 | 1 | enemy/scavenger/defense |
| 방랑 약탈꾼 · 민첩 | 2 | 2 | enemy/scavenger/agility |
| 방랑 약탈꾼 · 전리품 | water_bottle, matches, rope | water_bottle, matches, rope | enemy/scavenger/reward_cards |
| 감염된 거구 · 나오는 비율(%) | 30 | 30 | enemy_share/infected_brute |
| 감염된 거구 · 체력 | 40 | 40 | enemy/infected_brute/max_hp |
| 감염된 거구 · 공격력 | 7 | 7 | enemy/infected_brute/attack |
| 감염된 거구 · 방어력 | 3 | 3 | enemy/infected_brute/defense |
| 감염된 거구 · 민첩 | 1 | 1 | enemy/infected_brute/agility |
| 감염된 거구 · 전리품 | polluted_water, mutation_sample | polluted_water, mutation_sample | enemy/infected_brute/reward_cards |
| 장갑 추적자 · 나오는 비율(%) | 50 | 50 | enemy_share/armored_stalker |
| 장갑 추적자 · 체력 | 33 | 33 | enemy/armored_stalker/max_hp |
| 장갑 추적자 · 공격력 | 5 | 5 | enemy/armored_stalker/attack |
| 장갑 추적자 · 방어력 | 3 | 3 | enemy/armored_stalker/defense |
| 장갑 추적자 · 민첩 | 3 | 3 | enemy/armored_stalker/agility |
| 장갑 추적자 · 전리품 | canned_food, ration_pack, iron_pipe, scrap_metal | canned_food, ration_pack, iron_pipe, scrap_metal | enemy/armored_stalker/reward_cards |
| 무리 우두머리 · 나오는 비율(%) | 50 | 50 | enemy_share/pack_alpha |
| 무리 우두머리 · 체력 | 30 | 30 | enemy/pack_alpha/max_hp |
| 무리 우두머리 · 공격력 | 6 | 6 | enemy/pack_alpha/attack |
| 무리 우두머리 · 방어력 | 1 | 1 | enemy/pack_alpha/defense |
| 무리 우두머리 · 민첩 | 4 | 4 | enemy/pack_alpha/agility |
| 무리 우두머리 · 전리품 | wild_herb, raw_meat, raw_meat, hide | wild_herb, raw_meat, raw_meat, hide | enemy/pack_alpha/reward_cards |

## 장비

| 항목 | 지금 값 | 기본값 | 경로 |
|---|---|---|---|
| 돌멩이 · 공격력 | 1 | 1 | gear/stone/weapon_bonus |
| 돌멩이 · 명중에서 빼는 값 | 0 | 0 | gear/stone/hit_penalty |
| 돌멩이 · 근력 | 0 | 0 | gear/stone/strength_bonus |
| 돌멩이 · 민첩 | 0 | 0 | gear/stone/agility_bonus |
| 돌멩이 · 조사 | 0 | 0 | gear/stone/investigation_bonus |
| 돌멩이 · 손재주 | 0 | 0 | gear/stone/finesse_bonus |
| 돌멩이 · 시야(칸) | 0 | 0 | gear/stone/vision_bonus |
| 돌멩이 · 도주 확률 | 0 | 0 | gear/stone/flee_bonus_pct |
| 조잡한 고철 칼 · 공격력 | 2 | 2 | gear/scrap_knife/weapon_bonus |
| 조잡한 고철 칼 · 명중에서 빼는 값 | 0 | 0 | gear/scrap_knife/hit_penalty |
| 조잡한 고철 칼 · 근력 | 0 | 0 | gear/scrap_knife/strength_bonus |
| 조잡한 고철 칼 · 민첩 | 0 | 0 | gear/scrap_knife/agility_bonus |
| 조잡한 고철 칼 · 조사 | 0 | 0 | gear/scrap_knife/investigation_bonus |
| 조잡한 고철 칼 · 손재주 | 0 | 0 | gear/scrap_knife/finesse_bonus |
| 조잡한 고철 칼 · 시야(칸) | 0 | 0 | gear/scrap_knife/vision_bonus |
| 조잡한 고철 칼 · 도주 확률 | 0 | 0 | gear/scrap_knife/flee_bonus_pct |
| 단검 · 공격력 | 2 | 2 | gear/knife/weapon_bonus |
| 단검 · 명중에서 빼는 값 | 0 | 0 | gear/knife/hit_penalty |
| 단검 · 근력 | 0 | 0 | gear/knife/strength_bonus |
| 단검 · 민첩 | 1 | 1 | gear/knife/agility_bonus |
| 단검 · 조사 | 0 | 0 | gear/knife/investigation_bonus |
| 단검 · 손재주 | 0 | 0 | gear/knife/finesse_bonus |
| 단검 · 시야(칸) | 0 | 0 | gear/knife/vision_bonus |
| 단검 · 도주 확률 | 0 | 0 | gear/knife/flee_bonus_pct |
| 지렛대 · 공격력 | 3 | 3 | gear/crowbar/weapon_bonus |
| 지렛대 · 명중에서 빼는 값 | 0 | 0 | gear/crowbar/hit_penalty |
| 지렛대 · 근력 | 1 | 1 | gear/crowbar/strength_bonus |
| 지렛대 · 민첩 | 0 | 0 | gear/crowbar/agility_bonus |
| 지렛대 · 조사 | 0 | 0 | gear/crowbar/investigation_bonus |
| 지렛대 · 손재주 | 0 | 0 | gear/crowbar/finesse_bonus |
| 지렛대 · 시야(칸) | 0 | 0 | gear/crowbar/vision_bonus |
| 지렛대 · 도주 확률 | 0 | 0 | gear/crowbar/flee_bonus_pct |
| 창 · 공격력 | 3 | 3 | gear/spear/weapon_bonus |
| 창 · 명중에서 빼는 값 | 0 | 0 | gear/spear/hit_penalty |
| 창 · 근력 | 1 | 1 | gear/spear/strength_bonus |
| 창 · 민첩 | -1 | -1 | gear/spear/agility_bonus |
| 창 · 조사 | 0 | 0 | gear/spear/investigation_bonus |
| 창 · 손재주 | 0 | 0 | gear/spear/finesse_bonus |
| 창 · 시야(칸) | 0 | 0 | gear/spear/vision_bonus |
| 창 · 도주 확률 | 0 | 0 | gear/spear/flee_bonus_pct |
| 쇠파이프 · 공격력 | 3 | 3 | gear/iron_pipe/weapon_bonus |
| 쇠파이프 · 명중에서 빼는 값 | 0 | 0 | gear/iron_pipe/hit_penalty |
| 쇠파이프 · 근력 | 0 | 0 | gear/iron_pipe/strength_bonus |
| 쇠파이프 · 민첩 | 0 | 0 | gear/iron_pipe/agility_bonus |
| 쇠파이프 · 조사 | 0 | 0 | gear/iron_pipe/investigation_bonus |
| 쇠파이프 · 손재주 | 0 | 0 | gear/iron_pipe/finesse_bonus |
| 쇠파이프 · 시야(칸) | 0 | 0 | gear/iron_pipe/vision_bonus |
| 쇠파이프 · 도주 확률 | 0 | 0 | gear/iron_pipe/flee_bonus_pct |
| 마체테 · 공격력 | 4 | 4 | gear/machete/weapon_bonus |
| 마체테 · 명중에서 빼는 값 | 2 | 2 | gear/machete/hit_penalty |
| 마체테 · 근력 | 0 | 0 | gear/machete/strength_bonus |
| 마체테 · 민첩 | 0 | 0 | gear/machete/agility_bonus |
| 마체테 · 조사 | 0 | 0 | gear/machete/investigation_bonus |
| 마체테 · 손재주 | 0 | 0 | gear/machete/finesse_bonus |
| 마체테 · 시야(칸) | 0 | 0 | gear/machete/vision_bonus |
| 마체테 · 도주 확률 | 0 | 0 | gear/machete/flee_bonus_pct |
| 도끼 · 공격력 | 5 | 5 | gear/axe/weapon_bonus |
| 도끼 · 명중에서 빼는 값 | 4 | 4 | gear/axe/hit_penalty |
| 도끼 · 근력 | 1 | 1 | gear/axe/strength_bonus |
| 도끼 · 민첩 | -1 | -1 | gear/axe/agility_bonus |
| 도끼 · 조사 | 0 | 0 | gear/axe/investigation_bonus |
| 도끼 · 손재주 | 0 | 0 | gear/axe/finesse_bonus |
| 도끼 · 시야(칸) | 0 | 0 | gear/axe/vision_bonus |
| 도끼 · 도주 확률 | 0 | 0 | gear/axe/flee_bonus_pct |
| 권총 · 공격력 | 6 | 6 | gear/pistol/weapon_bonus |
| 권총 · 명중에서 빼는 값 | 0 | 0 | gear/pistol/hit_penalty |
| 권총 · 첫 공격 보너스 | 0 | 0 | gear/pistol/first_shot_bonus |
| 권총 · 다른 적 피해(%) | 0 | 0 | gear/pistol/splash_pct |
| 권총 · 탄약 상자당 발수 | 6 | 6 | gear/pistol/reload_amount |
| 권총 · 근력 | 0 | 0 | gear/pistol/strength_bonus |
| 권총 · 민첩 | 0 | 0 | gear/pistol/agility_bonus |
| 권총 · 조사 | 0 | 0 | gear/pistol/investigation_bonus |
| 권총 · 손재주 | 0 | 0 | gear/pistol/finesse_bonus |
| 권총 · 시야(칸) | 0 | 0 | gear/pistol/vision_bonus |
| 권총 · 도주 확률 | 0 | 0 | gear/pistol/flee_bonus_pct |
| 산탄총 · 공격력 | 10 | 10 | gear/shotgun/weapon_bonus |
| 산탄총 · 명중에서 빼는 값 | 0 | 0 | gear/shotgun/hit_penalty |
| 산탄총 · 첫 공격 보너스 | 0 | 0 | gear/shotgun/first_shot_bonus |
| 산탄총 · 다른 적 피해(%) | 50 | 50 | gear/shotgun/splash_pct |
| 산탄총 · 탄약 상자당 발수 | 2 | 2 | gear/shotgun/reload_amount |
| 산탄총 · 근력 | 0 | 0 | gear/shotgun/strength_bonus |
| 산탄총 · 민첩 | 0 | 0 | gear/shotgun/agility_bonus |
| 산탄총 · 조사 | 0 | 0 | gear/shotgun/investigation_bonus |
| 산탄총 · 손재주 | 0 | 0 | gear/shotgun/finesse_bonus |
| 산탄총 · 시야(칸) | 0 | 0 | gear/shotgun/vision_bonus |
| 산탄총 · 도주 확률 | 0 | 0 | gear/shotgun/flee_bonus_pct |
| 사냥용 소총 · 공격력 | 8 | 8 | gear/hunting_rifle/weapon_bonus |
| 사냥용 소총 · 명중에서 빼는 값 | 0 | 0 | gear/hunting_rifle/hit_penalty |
| 사냥용 소총 · 첫 공격 보너스 | 3 | 3 | gear/hunting_rifle/first_shot_bonus |
| 사냥용 소총 · 다른 적 피해(%) | 0 | 0 | gear/hunting_rifle/splash_pct |
| 사냥용 소총 · 탄약 상자당 발수 | 4 | 4 | gear/hunting_rifle/reload_amount |
| 사냥용 소총 · 근력 | 0 | 0 | gear/hunting_rifle/strength_bonus |
| 사냥용 소총 · 민첩 | -1 | -1 | gear/hunting_rifle/agility_bonus |
| 사냥용 소총 · 조사 | 0 | 0 | gear/hunting_rifle/investigation_bonus |
| 사냥용 소총 · 손재주 | 0 | 0 | gear/hunting_rifle/finesse_bonus |
| 사냥용 소총 · 시야(칸) | 0 | 0 | gear/hunting_rifle/vision_bonus |
| 사냥용 소총 · 도주 확률 | 0 | 0 | gear/hunting_rifle/flee_bonus_pct |
| 방한 외투 · 방어력 | 1 | 1 | gear/winter_coat/defense_bonus |
| 방한 외투 · 보온(℃) | 8 | 8 | gear/winter_coat/warmth |
| 방한 외투 · 근력 | 0 | 0 | gear/winter_coat/strength_bonus |
| 방한 외투 · 민첩 | 0 | 0 | gear/winter_coat/agility_bonus |
| 방한 외투 · 조사 | 0 | 0 | gear/winter_coat/investigation_bonus |
| 방한 외투 · 손재주 | 0 | 0 | gear/winter_coat/finesse_bonus |
| 방한 외투 · 시야(칸) | 0 | 0 | gear/winter_coat/vision_bonus |
| 방한 외투 · 도주 확률 | 0 | 0 | gear/winter_coat/flee_bonus_pct |
| 누더기 옷 · 방어력 | 1 | 1 | gear/rag_clothes/defense_bonus |
| 누더기 옷 · 보온(℃) | 2 | 2 | gear/rag_clothes/warmth |
| 누더기 옷 · 근력 | 0 | 0 | gear/rag_clothes/strength_bonus |
| 누더기 옷 · 민첩 | 0 | 0 | gear/rag_clothes/agility_bonus |
| 누더기 옷 · 조사 | 0 | 0 | gear/rag_clothes/investigation_bonus |
| 누더기 옷 · 손재주 | 0 | 0 | gear/rag_clothes/finesse_bonus |
| 누더기 옷 · 시야(칸) | 0 | 0 | gear/rag_clothes/vision_bonus |
| 누더기 옷 · 도주 확률 | 0 | 0 | gear/rag_clothes/flee_bonus_pct |
| 가죽 재킷 · 방어력 | 2 | 2 | gear/leather_vest/defense_bonus |
| 가죽 재킷 · 보온(℃) | 4 | 4 | gear/leather_vest/warmth |
| 가죽 재킷 · 근력 | 0 | 0 | gear/leather_vest/strength_bonus |
| 가죽 재킷 · 민첩 | 0 | 0 | gear/leather_vest/agility_bonus |
| 가죽 재킷 · 조사 | 0 | 0 | gear/leather_vest/investigation_bonus |
| 가죽 재킷 · 손재주 | 0 | 0 | gear/leather_vest/finesse_bonus |
| 가죽 재킷 · 시야(칸) | 0 | 0 | gear/leather_vest/vision_bonus |
| 가죽 재킷 · 도주 확률 | 0 | 0 | gear/leather_vest/flee_bonus_pct |
| 헬멧 · 방어력 | 3 | 3 | gear/helmet/defense_bonus |
| 헬멧 · 보온(℃) | 0 | 0 | gear/helmet/warmth |
| 헬멧 · 근력 | 0 | 0 | gear/helmet/strength_bonus |
| 헬멧 · 민첩 | 0 | 0 | gear/helmet/agility_bonus |
| 헬멧 · 조사 | -1 | -1 | gear/helmet/investigation_bonus |
| 헬멧 · 손재주 | 0 | 0 | gear/helmet/finesse_bonus |
| 헬멧 · 시야(칸) | 0 | 0 | gear/helmet/vision_bonus |
| 헬멧 · 도주 확률 | 0 | 0 | gear/helmet/flee_bonus_pct |
| 방탄조끼 · 방어력 | 4 | 4 | gear/bulletproof_vest/defense_bonus |
| 방탄조끼 · 보온(℃) | 2 | 2 | gear/bulletproof_vest/warmth |
| 방탄조끼 · 근력 | 0 | 0 | gear/bulletproof_vest/strength_bonus |
| 방탄조끼 · 민첩 | -1 | -1 | gear/bulletproof_vest/agility_bonus |
| 방탄조끼 · 조사 | 0 | 0 | gear/bulletproof_vest/investigation_bonus |
| 방탄조끼 · 손재주 | 0 | 0 | gear/bulletproof_vest/finesse_bonus |
| 방탄조끼 · 시야(칸) | 0 | 0 | gear/bulletproof_vest/vision_bonus |
| 방탄조끼 · 도주 확률 | 0 | 0 | gear/bulletproof_vest/flee_bonus_pct |
| 나침반 · 근력 | 0 | 0 | gear/compass/strength_bonus |
| 나침반 · 민첩 | 1 | 1 | gear/compass/agility_bonus |
| 나침반 · 조사 | 0 | 0 | gear/compass/investigation_bonus |
| 나침반 · 손재주 | 0 | 0 | gear/compass/finesse_bonus |
| 나침반 · 시야(칸) | 0 | 0 | gear/compass/vision_bonus |
| 나침반 · 도주 확률 | 5 | 5 | gear/compass/flee_bonus_pct |
| 손전등 · 근력 | 0 | 0 | gear/flashlight/strength_bonus |
| 손전등 · 민첩 | 0 | 0 | gear/flashlight/agility_bonus |
| 손전등 · 조사 | 1 | 1 | gear/flashlight/investigation_bonus |
| 손전등 · 손재주 | 0 | 0 | gear/flashlight/finesse_bonus |
| 손전등 · 시야(칸) | 0 | 0 | gear/flashlight/vision_bonus |
| 손전등 · 도주 확률 | 5 | 5 | gear/flashlight/flee_bonus_pct |
| 쌍안경 · 근력 | 0 | 0 | gear/binoculars/strength_bonus |
| 쌍안경 · 민첩 | 0 | 0 | gear/binoculars/agility_bonus |
| 쌍안경 · 조사 | 2 | 2 | gear/binoculars/investigation_bonus |
| 쌍안경 · 손재주 | 0 | 0 | gear/binoculars/finesse_bonus |
| 쌍안경 · 시야(칸) | 0 | 0 | gear/binoculars/vision_bonus |
| 쌍안경 · 도주 확률 | 0 | 0 | gear/binoculars/flee_bonus_pct |
| 만능 공구 · 근력 | 0 | 0 | gear/multitool/strength_bonus |
| 만능 공구 · 민첩 | 0 | 0 | gear/multitool/agility_bonus |
| 만능 공구 · 조사 | 0 | 0 | gear/multitool/investigation_bonus |
| 만능 공구 · 손재주 | 2 | 2 | gear/multitool/finesse_bonus |
| 만능 공구 · 시야(칸) | 0 | 0 | gear/multitool/vision_bonus |
| 만능 공구 · 도주 확률 | 0 | 0 | gear/multitool/flee_bonus_pct |
| 갈고리 밧줄 · 근력 | 0 | 0 | gear/grappling_hook/strength_bonus |
| 갈고리 밧줄 · 민첩 | 1 | 1 | gear/grappling_hook/agility_bonus |
| 갈고리 밧줄 · 조사 | 0 | 0 | gear/grappling_hook/investigation_bonus |
| 갈고리 밧줄 · 손재주 | 0 | 0 | gear/grappling_hook/finesse_bonus |
| 갈고리 밧줄 · 시야(칸) | 0 | 0 | gear/grappling_hook/vision_bonus |
| 갈고리 밧줄 · 도주 확률 | 0 | 0 | gear/grappling_hook/flee_bonus_pct |

## 음식·약

| 항목 | 지금 값 | 기본값 | 경로 |
|---|---|---|---|
| 통조림 · 체력 | 4 | 4 | item/canned_food/hp |
| 통조림 · 정신력 | 0 | 0 | item/canned_food/stress |
| 통조림 · 허기 | 22 | 22 | item/canned_food/hunger |
| 통조림 · 갈증 | 4 | 4 | item/canned_food/thirst |
| 통조림 · 감염 | 0 | 0 | item/canned_food/infection |
| 통조림 · 행동력 | 0 | 0 | item/canned_food/ap |
| 육포 · 체력 | 2 | 2 | item/dried_meat/hp |
| 육포 · 정신력 | 0 | 0 | item/dried_meat/stress |
| 육포 · 허기 | 22 | 22 | item/dried_meat/hunger |
| 육포 · 갈증 | -4 | -4 | item/dried_meat/thirst |
| 육포 · 감염 | 0 | 0 | item/dried_meat/infection |
| 육포 · 행동력 | 0 | 0 | item/dried_meat/ap |
| 전투식량 · 체력 | 6 | 6 | item/ration_pack/hp |
| 전투식량 · 정신력 | 0 | 0 | item/ration_pack/stress |
| 전투식량 · 허기 | 40 | 40 | item/ration_pack/hunger |
| 전투식량 · 갈증 | 6 | 6 | item/ration_pack/thirst |
| 전투식량 · 감염 | 0 | 0 | item/ration_pack/infection |
| 전투식량 · 행동력 | 0 | 0 | item/ration_pack/ap |
| 산딸기 · 체력 | 0 | 0 | item/wild_berry/hp |
| 산딸기 · 정신력 | 0 | 0 | item/wild_berry/stress |
| 산딸기 · 허기 | 12 | 12 | item/wild_berry/hunger |
| 산딸기 · 갈증 | 8 | 8 | item/wild_berry/thirst |
| 산딸기 · 감염 | 0 | 0 | item/wild_berry/infection |
| 산딸기 · 행동력 | 0 | 0 | item/wild_berry/ap |
| 생수병 · 체력 | 0 | 0 | item/water_bottle/hp |
| 생수병 · 정신력 | 0 | 0 | item/water_bottle/stress |
| 생수병 · 허기 | 0 | 0 | item/water_bottle/hunger |
| 생수병 · 갈증 | 30 | 30 | item/water_bottle/thirst |
| 생수병 · 감염 | 0 | 0 | item/water_bottle/infection |
| 생수병 · 행동력 | 0 | 0 | item/water_bottle/ap |
| 오염수 · 체력 | -5 | -5 | item/polluted_water/hp |
| 오염수 · 정신력 | -4 | -4 | item/polluted_water/stress |
| 오염수 · 허기 | 0 | 0 | item/polluted_water/hunger |
| 오염수 · 갈증 | 15 | 15 | item/polluted_water/thirst |
| 오염수 · 감염 | 10 | 10 | item/polluted_water/infection |
| 오염수 · 행동력 | 0 | 0 | item/polluted_water/ap |
| 초콜릿 · 체력 | 0 | 0 | item/chocolate/hp |
| 초콜릿 · 정신력 | 14 | 14 | item/chocolate/stress |
| 초콜릿 · 허기 | 5 | 5 | item/chocolate/hunger |
| 초콜릿 · 갈증 | -2 | -2 | item/chocolate/thirst |
| 초콜릿 · 감염 | 0 | 0 | item/chocolate/infection |
| 초콜릿 · 행동력 | 0 | 0 | item/chocolate/ap |
| 커피 · 체력 | 0 | 0 | item/coffee/hp |
| 커피 · 정신력 | 10 | 10 | item/coffee/stress |
| 커피 · 허기 | 0 | 0 | item/coffee/hunger |
| 커피 · 갈증 | 6 | 6 | item/coffee/thirst |
| 커피 · 감염 | 0 | 0 | item/coffee/infection |
| 커피 · 행동력 | 0 | 0 | item/coffee/ap |
| 책 · 체력 | 0 | 0 | item/book/hp |
| 책 · 정신력 | 5 | 5 | item/book/stress |
| 책 · 허기 | 0 | 0 | item/book/hunger |
| 책 · 갈증 | 0 | 0 | item/book/thirst |
| 책 · 감염 | 0 | 0 | item/book/infection |
| 책 · 행동력 | 0 | 0 | item/book/ap |
| 카드 한 벌 · 체력 | 0 | 0 | item/playing_cards/hp |
| 카드 한 벌 · 정신력 | 10 | 10 | item/playing_cards/stress |
| 카드 한 벌 · 허기 | 0 | 0 | item/playing_cards/hunger |
| 카드 한 벌 · 갈증 | 0 | 0 | item/playing_cards/thirst |
| 카드 한 벌 · 감염 | 0 | 0 | item/playing_cards/infection |
| 카드 한 벌 · 행동력 | 0 | 0 | item/playing_cards/ap |
| 음악 상자 · 체력 | 0 | 0 | item/music_box/hp |
| 음악 상자 · 정신력 | 10 | 10 | item/music_box/stress |
| 음악 상자 · 허기 | 0 | 0 | item/music_box/hunger |
| 음악 상자 · 갈증 | 0 | 0 | item/music_box/thirst |
| 음악 상자 · 감염 | 0 | 0 | item/music_box/infection |
| 음악 상자 · 행동력 | 0 | 0 | item/music_box/ap |
| 야생 약초 · 체력 | 10 | 10 | item/wild_herb/hp |
| 야생 약초 · 정신력 | 0 | 0 | item/wild_herb/stress |
| 야생 약초 · 허기 | 2 | 2 | item/wild_herb/hunger |
| 야생 약초 · 갈증 | 0 | 0 | item/wild_herb/thirst |
| 야생 약초 · 감염 | 0 | 0 | item/wild_herb/infection |
| 야생 약초 · 행동력 | 0 | 0 | item/wild_herb/ap |
| 붕대 · 체력 | 20 | 20 | item/bandage/hp |
| 붕대 · 정신력 | 0 | 0 | item/bandage/stress |
| 붕대 · 허기 | 0 | 0 | item/bandage/hunger |
| 붕대 · 갈증 | 0 | 0 | item/bandage/thirst |
| 붕대 · 감염 | 0 | 0 | item/bandage/infection |
| 붕대 · 행동력 | 0 | 0 | item/bandage/ap |
| 조명탄 · 체력 | 0 | 0 | item/signal_flare/hp |
| 조명탄 · 정신력 | 0 | 0 | item/signal_flare/stress |
| 조명탄 · 허기 | 0 | 0 | item/signal_flare/hunger |
| 조명탄 · 갈증 | 0 | 0 | item/signal_flare/thirst |
| 조명탄 · 감염 | 0 | 0 | item/signal_flare/infection |
| 조명탄 · 행동력 | 0 | 0 | item/signal_flare/ap |
| 주사기 · 체력 | 30 | 30 | item/syringe/hp |
| 주사기 · 정신력 | 0 | 0 | item/syringe/stress |
| 주사기 · 허기 | 0 | 0 | item/syringe/hunger |
| 주사기 · 갈증 | 0 | 0 | item/syringe/thirst |
| 주사기 · 감염 | -25 | -25 | item/syringe/infection |
| 주사기 · 행동력 | 0 | 0 | item/syringe/ap |
| 구급상자 · 체력 | 45 | 45 | item/medkit/hp |
| 구급상자 · 정신력 | 0 | 0 | item/medkit/stress |
| 구급상자 · 허기 | 0 | 0 | item/medkit/hunger |
| 구급상자 · 갈증 | 0 | 0 | item/medkit/thirst |
| 구급상자 · 감염 | 0 | 0 | item/medkit/infection |
| 구급상자 · 행동력 | 0 | 0 | item/medkit/ap |
| 항생제 · 체력 | 15 | 15 | item/antibiotics/hp |
| 항생제 · 정신력 | 0 | 0 | item/antibiotics/stress |
| 항생제 · 허기 | 0 | 0 | item/antibiotics/hunger |
| 항생제 · 갈증 | 0 | 0 | item/antibiotics/thirst |
| 항생제 · 감염 | -35 | -35 | item/antibiotics/infection |
| 항생제 · 행동력 | 0 | 0 | item/antibiotics/ap |
| 소독약 · 체력 | 12 | 12 | item/disinfectant/hp |
| 소독약 · 정신력 | 0 | 0 | item/disinfectant/stress |
| 소독약 · 허기 | 0 | 0 | item/disinfectant/hunger |
| 소독약 · 갈증 | 0 | 0 | item/disinfectant/thirst |
| 소독약 · 감염 | -20 | -20 | item/disinfectant/infection |
| 소독약 · 행동력 | 0 | 0 | item/disinfectant/ap |
| 진통제 · 체력 | 8 | 8 | item/painkiller/hp |
| 진통제 · 정신력 | 0 | 0 | item/painkiller/stress |
| 진통제 · 허기 | 0 | 0 | item/painkiller/hunger |
| 진통제 · 갈증 | -2 | -2 | item/painkiller/thirst |
| 진통제 · 감염 | 0 | 0 | item/painkiller/infection |
| 진통제 · 행동력 | 0 | 0 | item/painkiller/ap |
| 무전 단서 · 체력 | 0 | 0 | item/radio_clue/hp |
| 무전 단서 · 정신력 | 0 | 0 | item/radio_clue/stress |
| 무전 단서 · 허기 | 0 | 0 | item/radio_clue/hunger |
| 무전 단서 · 갈증 | 0 | 0 | item/radio_clue/thirst |
| 무전 단서 · 감염 | 0 | 0 | item/radio_clue/infection |
| 무전 단서 · 행동력 | 0 | 0 | item/radio_clue/ap |
| 생고기 · 체력 | 0 | 0 | item/raw_meat/hp |
| 생고기 · 정신력 | -3 | -3 | item/raw_meat/stress |
| 생고기 · 허기 | 12 | 12 | item/raw_meat/hunger |
| 생고기 · 갈증 | 0 | 0 | item/raw_meat/thirst |
| 생고기 · 감염 | 8 | 8 | item/raw_meat/infection |
| 생고기 · 행동력 | 0 | 0 | item/raw_meat/ap |
| 조리된 고기 · 체력 | 4 | 4 | item/cooked_meat/hp |
| 조리된 고기 · 정신력 | 0 | 0 | item/cooked_meat/stress |
| 조리된 고기 · 허기 | 24 | 24 | item/cooked_meat/hunger |
| 조리된 고기 · 갈증 | 0 | 0 | item/cooked_meat/thirst |
| 조리된 고기 · 감염 | 0 | 0 | item/cooked_meat/infection |
| 조리된 고기 · 행동력 | 0 | 0 | item/cooked_meat/ap |
| 에너지 음료 · 체력 | 0 | 0 | item/energy_drink/hp |
| 에너지 음료 · 정신력 | -3 | -3 | item/energy_drink/stress |
| 에너지 음료 · 허기 | 0 | 0 | item/energy_drink/hunger |
| 에너지 음료 · 갈증 | 4 | 4 | item/energy_drink/thirst |
| 에너지 음료 · 감염 | 0 | 0 | item/energy_drink/infection |
| 에너지 음료 · 행동력 | 1 | 1 | item/energy_drink/ap |

## 생존

| 항목 | 지금 값 | 기본값 | 경로 |
|---|---|---|---|
| 안전한 잠의 정신력 회복 | 4 | 4 | sleep_sanity |
| 죄책감 | 6 | 6 | guilt_sanity |
| 수면 후 허기 소모 | 8 | 8 | sleep_hunger |
| 수면 후 갈증 소모 | 10 | 10 | sleep_thirst |
| 발자국 발견 확률(%) | 50 | 50 | track_pct |
| 한파 때 AP 1당 체온 감소(℃) | 0.3 | 0.3 | cold_ap_drop |
| 성냥 없이 불 피우는 AP | 1 | 1 | campfire_ap |
| 무리하기 체력 비용 | 20 | 20 | overtime_hp |
| 연달아 무리할 때 더 드는 체력 | 10 | 10 | overtime_hp_step |
| 한 턴에 무리할 수 있는 횟수 | 2 | 2 | overtime_per_turn |
| 첫 한파가 오는 날 | 15 | 15 | coldwave_first |
| 한파 간격(일) | 15 | 15 | coldwave_gap |
| 한파 길이(일) | 4 | 4 | coldwave_nights |
| 한파 세기(%) | 100 | 100 | coldwave_power_pct |
| 마지막 한파 세기(%) | 130 | 130 | coldwave_last_pct |
| 최후의 대폭풍 강도(%) | 100 | 100 | final_storm_pct |
| 하루 기온 하강(℃) | 0.5 | 0.5 | daily_temp_drop |
| 모닥불 옆 잠의 체온 회복(℃) | 0.5 | 0.5 | sleep_fire_temp |
| 허기·갈증 0일 때 체력 감소 | 8 | 8 | starve_hp |
| 성장 +1에 필요한 경험 | 30 | 30 | growth_step1 |
| 성장 +2에 필요한 경험 | 70 | 70 | growth_step2 |
| 성장 +3에 필요한 경험 | 140 | 140 | growth_step3 |
| 스탯 하나의 하루 경험 한도 | 6 | 6 | growth_daily_cap |
| 스탯 성장 최대치 | 3 | 3 | growth_cap |
| 근력·민첩 성장 최대치 | 3 | 3 | growth_cap_combat |
| 캠프 칸 전투 공격 보너스 | 1 | 1 | camp_attack |
| 캠프 칸 전투 방어 보너스 | 1 | 1 | camp_defense |
| growth/melee_hit/stat | strength | strength | growth/melee_hit/stat |
| growth/melee_hit/exp | 1 | 1 | growth/melee_hit/exp |
| growth/dodge/stat | agility | agility | growth/dodge/stat |
| growth/dodge/exp | 2 | 2 | growth/dodge/exp |
| growth/flee/stat | agility | agility | growth/flee/stat |
| growth/flee/exp | 3 | 3 | growth/flee/exp |
| growth/forage/stat | investigation | investigation | growth/forage/stat |
| growth/forage/exp | 1 | 1 | growth/forage/exp |
| growth/medicine/stat | medicine | medicine | growth/medicine/stat |
| growth/medicine/exp | 3 | 3 | growth/medicine/exp |
| growth/craft/stat | finesse | finesse | growth/craft/stat |
| growth/craft/exp | 2 | 2 | growth/craft/exp |
| growth/dismantle/stat | finesse | finesse | growth/dismantle/stat |
| growth/dismantle/exp | 1 | 1 | growth/dismantle/exp |
| growth/rough_night/stat | willpower | willpower | growth/rough_night/stat |
| growth/rough_night/exp | 2 | 2 | growth/rough_night/exp |

## 엔딩

| 항목 | 지금 값 | 기본값 | 경로 |
|---|---|---|---|
| 생존자 합류에 필요한 신뢰도 | 10 | 10 | trust_goal |
| 생존자를 만나는 첫날 | 5 | 5 | survivor_first_day |
| 다시 만나기까지(일) | 3 | 3 | survivor_cooldown |
| 이동할 때 만날 확률(%) | 10 | 10 | survivor_pct |
| 함께 수색 판정 목표 | 7 | 7 | survivor_dc |

## 물건과 스탯의 이름표

- auto: 조사·손재주 중 높은 쪽
- strength: 근력
- agility: 민첩
- investigation: 조사
- medicine: 의술
- finesse: 손재주
- willpower: 정신력
- canned_food: 통조림
- dried_meat: 육포
- ration_pack: 전투식량
- wild_berry: 산딸기
- water_bottle: 생수병
- polluted_water: 오염수
- empty_bottle: 빈 물병
- purification_tablet: 정수 알약
- chocolate: 초콜릿
- coffee: 커피
- book: 책
- playing_cards: 카드 한 벌
- music_box: 음악 상자
- wild_herb: 야생 약초
- bandage: 붕대
- smoke_bomb: 연막탄
- signal_flare: 조명탄
- syringe: 주사기
- medkit: 구급상자
- antibiotics: 항생제
- disinfectant: 소독약
- painkiller: 진통제
- radio_clue: 무전 단서
- branch: 나뭇가지
- rope: 밧줄
- duct_tape: 덕트 테이프
- scrap_metal: 고철
- cloth: 천 조각
- raw_meat: 생고기
- cooked_meat: 조리된 고기
- hide: 가죽
- stone: 돌멩이
- hand_pump: 휴대용 펌프
- energy_drink: 에너지 음료
- matches: 성냥
- flint: 부싯돌
- campfire: 모닥불
- crowbar: 지렛대
- snare: 덫
- lockpick: 자물쇠따개
- raft: 임시 뗏목
- grappling_hook: 갈고리 밧줄
- torch: 횃불
- knife: 단검
- scrap_knife: 조잡한 고철 칼
- axe: 도끼
- pistol: 권총
- shotgun: 산탄총
- hunting_rifle: 사냥용 소총
- ammo_box: 탄약 상자
- mutation_sample: 변이 샘플
- culture_reagent: 배양 시약
- spear: 창
- tent: 야영 텐트
- winter_coat: 방한 외투
- rag_clothes: 누더기 옷
- leather_vest: 가죽 재킷
- helmet: 헬멧
- bulletproof_vest: 방탄조끼
- iron_pipe: 쇠파이프
- machete: 마체테
- compass: 나침반
- flashlight: 손전등
- binoculars: 쌍안경
- multitool: 만능 공구
- @weapon: 무기 종류 (scrap_knife, iron_pipe, crowbar, knife, spear, machete, axe, pistol, hunting_rifle, shotgun)
- @blade: 날붙이 종류 (scrap_knife, knife, machete, axe)
- @firearm: 총 종류 (pistol, hunting_rifle, shotgun)
- @food: 음식 종류 (wild_berry, dried_meat, cooked_meat, canned_food, ration_pack)
- @medicine: 약 종류 (wild_herb, bandage, painkiller, disinfectant, syringe, antibiotics, medkit)
- @luxury: 사치품 종류 (playing_cards, book, coffee, chocolate, music_box)
- @fire: 불씨 종류 (matches, flint, torch)
- @light: 조명 종류 (torch, flashlight)
- @tool: 공구 종류 (crowbar, lockpick, multitool)
- @material: 재료 종류 (branch, stone, cloth, scrap_metal, rope, hide, duct_tape)

<!-- WILDCAMP-SETTINGS-END -->
