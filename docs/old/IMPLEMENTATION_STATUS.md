# 구현 현황 비교표 (IMPLEMENTATION_STATUS)

- 확인일: 2026-12-22 / 기준 커밋: `14375e8` (main)
- 비교 대상: `docs/`의 기준 문서·GDD v0.3.6·AGENTS·ART_ASSETS ↔ `godot/` 소스
- "기준"은 `wildcamp-bealonereborn-통합-현황-및-백로그-총정리.md`입니다. 숫자는 확인 시점의 행 번호입니다.
- 함수가 있어도 실제 플레이에서 호출되지 않거나 기본 화면에 보이지 않으면 "일부 구현"으로 분류했습니다.

## 1. 요약

| 범위 | 1) 구현됨 | 2) 일부 | 3) 미구현 | 불확실 | 합계 |
| --- | --- | --- | --- | --- | --- |
| 기준 문서 §2 `[~]` | 10 | 9 | 0 | 0 | 19 |
| V2-01~V2-17 | 0 | 10 | 6 | 1 | 17 |
| §4-B 시안 B | 0 | 3 | 0 | 0 | 3 |
| §4-C 과거 백로그 | 9 | 3 | 2 | 0 | 14 |
| **필수 판정 합계** | 19 | 25 | 8 | 1 | 53 |
| 참고: 기준 문서 §1·§3 재확인 | 6 | 5 | 1 | 0 | 12 |

4) 구현됐는데 문서에 없음: **19개** (§4). 이 중 3개는 일부 효과가 표시만 됩니다.

**먼저 볼 문제**

1. 시안 B 화면에서 좌측 정보창, 좌하단 막대·스탯, 로그 바가 기본 숨김입니다. UI-01·UI-04·UI-06·V2-01·B-12와 `[내 위치]`가 모두 이 때문에 "일부"입니다.
2. 스탯을 바꾸는 경로가 없어 STAT-01·STAT-02 보정이 늘 0입니다.
3. "무한 엔딩" 모드는 엔딩 함수가 연결되지 않아 이길 수 없습니다.
4. 전투·이벤트 중 사망은 RECORDS에 기록되지 않습니다.
5. 오염도를 올리는 코드가 없어 씻기가 사실상 효과가 없습니다.
6. 거점(`set_has_shelter`)과 유물(`add_relic`)은 테스트에서만 호출됩니다.
7. 평지 수면의 안전 판정이 값 불일치(`low` ↔ `safe`)로 실행되지 않습니다.

## 2. 필수 판정

### 2.1 기준 문서 §2 `[~]` 항목

| ID/항목 | 판정 | 문서 위치 | 소스 파일:함수 | 비고 |
| --- | --- | --- | --- | --- |
| 이벤트 모달 강제화 | 1) 구현됨 | 기준 §2(33행), GDD §6(67행) | survival_hud.gd:1529 `present_map_event`, `_try_run_map_event`; hex_map_view.gd:208 `set_interaction_locked` | 이동·채집 뒤 호출되고, 선택 전까지 맵 입력을 잠급니다. V2-07과는 방향이 충돌합니다(§5). |
| 전리품 [획득]/[취소] 다이얼로그 | 1) 구현됨 | 기준 §2(33행), GDD §6(67행) | survival_hud.gd:10009 `present_loot_offer`, `accept_loot_offer`, `cancel_loot_offer` | 채집·전투 보상에 연결됐습니다. 버튼 문구는 `TAKE ALL TO BACKPACK`/`SKIP / CONTINUE`입니다. 이벤트 보상(foraging_system.gd:1862 `resolve_map_event`)은 이 창 없이 바로 지급됩니다. |
| STAT-01 근력 → 카드 한도 | 2) 일부 구현 | 기준 §2(34행), GDD §3(40행) | game_state.gd:596 `get_card_limit` | 계산과 이동 제한은 연결됐습니다. 그러나 스탯을 바꾸는 `apply_stat_modifier`(838)·`set_base_stat`(762)를 테스트만 호출해, 새 게임에서는 항상 기본값 2(한도 40)입니다. |
| STAT-02 민첩 → 도주·소음 | 2) 일부 구현 | 기준 §2(34행), GDD §3(41행) | combat_session.gd:357 `compute_flee_chance`, `_resolve_flee`; foraging_system.gd:1176 `_get_agility_noise_decay_bonus` | 공식은 전투·소음에 연결됐고 장비 민첩 보너스는 전투에 반영됩니다. 기본 민첩은 STAT-01과 같은 이유로 고정이라 소음 보정은 늘 0입니다. |
| STAT-03 독립 판정·분해 내역 | 2) 일부 구현 | 기준 §2(34행), GDD §3(42행) | dice_combat.gd:803 `roll_check`; survival_hud.gd:4632 `trigger_skill_check`, 1576 | `trigger_skill_check`는 테스트만 호출합니다. 이벤트 쪽 분기는 있으나 `MAP_EVENTS`에 `check_type`이 없어 실제 플레이에서는 실행되지 않습니다. |
| 저장 모드 normal / ironman | 1) 구현됨 | 기준 §2(35행), GDD §6(66행) | game_state.gd:1123 `set_save_mode`; survival_hud.gd:1961 `_handle_sleep_autosave`, 1978 `_handle_ironman_autosave` | `auto_save_enabled` 기본값은 false지만 `_ready`(575)에서 켜집니다. 수면·행동별 저장 호출을 확인했습니다. |
| 런 종료 상세 기록 로그 | 2) 일부 구현 | 기준 §2(35행), GDD §6(66행) | survival_hud.gd:2149 `get_run_summary`, 6911 `_record_run_history_once`; game_state.gd:1943 `append_run_history` | 종료 요약 화면은 동작합니다. 이력 파일 기록은 턴 종료 경로(862·866)에서만 호출되어, 전투·이벤트 중 사망은 RECORDS에 남지 않습니다. |
| i18n 키 헬퍼 | 1) 구현됨 | 기준 §2(35행), GDD §6(71행) | game_state.gd:1320 `t`/`translate_key`; survival_hud.gd:1892 `_tr`, 975 `_ensure_card_translations_loaded` | 헬퍼는 연결됐지만 적용 범위는 일부입니다. HUD에 한국어·영어 하드코딩 문자열이 많습니다. cards 번역은 project.godot에 없고 런타임에 로드합니다. |
| UI-01 이미 지나간 타일 안내 | 2) 일부 구현 | 기준 §2(37행), GDD §1(7행) | hex_grid.gd:772 `is_already_passed`; survival_hud.gd:4784 `update_tile_info` | 문구가 나오는 좌측 정보창이 기본 숨김입니다. 메뉴의 "타일 상세창 보기"를 켜야 보입니다. 맵에는 방문 횟수 표시만 있습니다. |
| UI-02 동적 해상도 스케일링 | 1) 구현됨 | 기준 §2(38행), GDD §1(8행) | survival_hud.gd:2428 `compute_responsive_metrics`, 2477 `apply_responsive_layout` | viewport `size_changed`에 연결됐습니다. 실제 기기 가독성은 미확인입니다(§6). |
| UI-03 배낭 카드 행렬 모달 | 1) 구현됨 | 기준 §2(39행), GDD §1(9행) | survival_hud.gd:7604 `open_backpack_modal`, 7949 `_ensure_backpack_modal` | BAG 버튼에 연결됐습니다. |
| UI-04 생존 막대·색 전환 | 2) 일부 구현 | 기준 §2(40행), GDD §1(10행)·§2 | survival_hud.gd:3951 `_create_vital_bar_row`, 4542 `get_vital_bar_color` | 막대가 든 좌하단 독은 시안 B에서 숨겨집니다. 상단 리본은 텍스트 수치이고, 막대는 배낭 안에만 보입니다. 색 임계치도 GDD와 다릅니다(§5). |
| UI-05 치명 경고 팝업 | 1) 구현됨 | 기준 §2(41행), GDD §1(11행) | survival_hud.gd:9742 `evaluate_critical_danger`, 9793 `check_and_show_death_warning` | 수치 갱신 때마다 호출됩니다. |
| UI-06 스탯 ▲/▼ 표시 | 2) 일부 구현 | 기준 §2(42행), GDD §1(12행) | survival_hud.gd:4574 `format_stat_badge` | 표시 위치가 숨겨진 좌하단 독입니다. 배낭의 스탯 줄은 ▲/▼ 없이 숫자만 보이며, 스탯이 변하는 경로도 없습니다. |
| 드래그 패닝·[내 위치] | 2) 일부 구현 | 기준 §2(43행), GDD §5(62행) | hex_map_view.gd:344 `set_pan_offset`, 356 `center_on_player`; survival_hud.gd:4984 `trigger_center_on_player` | 패닝과 12px 임계치는 동작합니다. `[내 위치]` 버튼은 기본 숨김인 좌측 정보창 안에 있고, GDD의 30칸 제한은 없습니다. |
| 2단계 탭 이동 | 1) 구현됨 | 기준 §2(43행), GDD §5(61행) | hex_map_view.gd:459 `handle_tile_tap` | 1회 탭은 선택, 재탭은 이동입니다. |
| 물통 잔량·비우기·채수·정수 | 1) 구현됨 | 기준 §2(43행), GDD §8(96행) | foraging_system.gd:1633 `use_card_at`, 1700 `empty_container_at`, 1776 `collect_polluted_water` | 정수 레시피 2종(정수 알약, 모닥불)을 확인했습니다. |
| 강 5타일 펼침·베지어 오토타일링 | 1) 구현됨 | 기준 §2(43행), GDD §9·§11(116·135행) | hex_grid.gd:1158 `_carve_river_chain`; hex_map_view.gd:914 `get_modular_overlay_spec` | 모듈형 오버레이를 우선 쓰고, 없으면 베지어로 그립니다. 화면상 이음새 품질은 미확인입니다(§6). |
| 배낭 적용 전 수치 미리보기 | 2) 일부 구현 | 기준 §2(43행), GDD §8(104행) | survival_hud.gd:4486 `set_vital_preview`, 9189 `_refresh_backpack_preview_and_action` | 배낭에 효과 수치가 글자로 나옵니다. 반투명 변화 구간은 숨겨진 독의 막대에만 그려집니다. |

### 2.2 V2-01 ~ V2-17

| ID/항목 | 판정 | 문서 위치 | 소스 파일:함수 | 비고 |
| --- | --- | --- | --- | --- |
| V2-01 타일 선택 시 좌측 정보창 | 2) 일부 구현 | 기준 §4-A(79행) | survival_hud.gd:4784 `update_tile_info`, 2389 `_apply_style_b_board_visibility` | 패널과 내용은 있으나 기본 숨김이며, 타일을 선택해도 자동으로 열리지 않습니다. |
| V2-02 적 경로를 이동 거리만큼 표시 | 2) 일부 구현 | 기준 §4-A(80행) | hex_grid.gd:440 `get_enemy_turn_steps`, 711 `get_all_enemy_expected_paths`; hex_map_view.gd `get_rendered_enemy_path_specs` | 실제 이동은 유닛별 1~2칸입니다. 화살표는 `steps=2` 고정이라 1칸 유닛도 2칸으로 표시됩니다. |
| V2-03 모든 다이얼로그 우상단 X | 2) 일부 구현 | 기준 §4-A(81행) | survival_hud.gd:3756, 11385 | ✕는 액션 토스트와 전투 퀵 아이템 창 2곳뿐입니다. 나머지는 하단 버튼으로 닫습니다. |
| V2-04 버튼 아이콘 확대 | 불확실 | 기준 §4-A(82행) | survival_hud.gd:3789 `_apply_button_icon` | 하단 버튼 22px, 전투 버튼 26px입니다. 문서에 목표 크기가 없고, 이 함수는 최신 커밋 14375e8에서 처음 들어와 비교할 이전 값도 없습니다. |
| V2-05 하단 버튼 순서 변경 | 3) 미구현 | 기준 §4-A(83행) | survival_hud.gd:3707~3734 `BottomFourButtonBar` | 현재 순서는 MENU / ACTION / BAG / END TURN입니다. |
| V2-06 액션 팝업 우측 고정·유지 | 2) 일부 구현 | 기준 §4-A(84행) | survival_hud.gd:6183 `toggle_action_toast`, 6212 `_on_forage_pressed`, 2682~ | 토글과 ✕는 있습니다. 위치는 하단 중앙이고, 행동 4종 실행 후 모두 자동으로 닫힙니다. |
| V2-07 이벤트 우측 양피지 패널 | 3) 미구현 | 기준 §4-A(85행) | survival_hud.gd:1529 `present_map_event` | 중앙 전체화면 모달이며 X와 토글이 없습니다. |
| V2-08 상단 게이지 확대·버프 축소 | 2) 일부 구현 | 기준 §4-A(86행) | survival_hud.gd:3048 `_build_active_effects_tab` | 상단 리본에 큰 글자 수치와 작은 버프 칩은 있으나 게이지(막대)가 없습니다. |
| V2-09 좌측 정보창 확대 | 3) 미구현 | 기준 §4-A(87행) | survival_hud.gd:12 `LEFT_PANEL_WIDTH`, 3347 `_build_left_status_panel` | 폭은 12-19 이후 250으로 변화가 없고, 글자 크기 지정값은 11~12입니다. 기본 숨김이기도 합니다. |
| V2-10 도로 타일 기능 | 2) 일부 구현 | 기준 §4-A(88행) | hex_grid.gd:216 `get_move_cost`, `set_tile_road` | 생성·저장·렌더링만 됩니다. 이동 AP, 소음·조우, 정보창 어디에도 도로가 쓰이지 않습니다. |
| V2-11 WildCamp·난이도·엔딩·메인화면 | 2) 일부 구현 | 기준 §4-A(89행) | survival_hud.gd:6453~6640 메인 메뉴; game_state.gd:913 `trigger_ending_victory` | 메인화면 5개 버튼만 구현됐습니다. WildCamp 명칭·로고와 난이도는 없고, 엔딩 함수는 테스트만 호출합니다. 그래서 "무한 엔딩" 모드에는 승리 경로가 없습니다. |
| V2-12 말 이동 연출 | 3) 미구현 | 기준 §4-A(90행) | hex_map_view.gd `_draw_board_miniature_piece` | 트윈이나 프레임 갱신이 없습니다. 말은 즉시 이동하고 그림자는 고정입니다. |
| V2-13 전투·판정 연출 | 3) 미구현 | 기준 §4-A(91행) | survival_hud.gd:5358, 5473, 5519 | `create_tween`은 팝업 페이드 3곳뿐입니다. |
| V2-14 이벤트 마커·인카운터 10종 | 2) 일부 구현 | 기준 §4-A(92행) | hex_map_view.gd:1305 `_draw_tile_markers`; foraging_system.gd:1830 `roll_map_event_offer` | "!" 마커는 있으나 실제 이벤트 발생은 마커와 무관한 확률입니다. 이벤트는 3종입니다. |
| V2-15 로드 시 저장 좌표로 카메라 포커스 | 3) 미구현 | 기준 §4-A(93행) | survival_hud.gd:1988 `_restore_saved_coord_to_map`, 2048 `trigger_load` | 좌표만 복원하고 `center_on_player()`를 호출하지 않습니다. |
| V2-16 신규 타일 4종·이음새 개선 | 2) 일부 구현 | 기준 §4-A(94행) | hex_grid.gd:75~80 `TERRAIN_TABLE`; hex_map_view.gd:1132 `_draw_edge_seam_connectors` | 신규 지형 4종은 코드에 없습니다. 강·도로 이음새 보강만 있습니다. |
| V2-17 소음 이벤트 패널·접근 스폰 | 2) 일부 구현 | 기준 §4-A(95행) | foraging_system.gd:932 `roll_loud_noise_event`; hex_grid.gd:569 `spawn_dynamic_enemies_for_day` | 소음 임계 도달 시 자동 전투가 열리고, 소음 6 이상이면 턴 종료 스폰 상한이 1 늘어납니다. 소음용 2지선다 패널과 즉시 주변 스폰은 없습니다. |

### 2.3 §4-B UI 시안 B

| ID/항목 | 판정 | 문서 위치 | 소스 파일:함수 | 비고 |
| --- | --- | --- | --- | --- |
| B 종이 지도·오크 프레임·브라스 코너 | 2) 일부 구현 | 기준 §4-B(99행) | hex_map_view.gd:523 `_draw_tabletop_board_backdrop`; ui_theme_b.gd:10~20 | 세 요소 모두 그려지고, 크림·골드 UI 색은 지정값과 같습니다. 우드 프레임은 약 #8C613B(맵)·#9A6B45(UI)로 지정 범위(#C89E68~#A87C4C)를 벗어납니다. |
| B 타일 레이어링·다중 말 오프셋 | 2) 일부 구현 | 기준 §4-B(100행) | hex_map_view.gd `_draw`; hex_grid.gd:339 `set_tile_entity` | POI 배경 위에 말을 그리는 레이어링은 있습니다. 타일당 엔티티가 1개라 여러 말의 오프셋 정렬은 없습니다. |
| B 말 베이스 링 색 고정 | 2) 일부 구현 | 기준 §4-B(101행) | hex_map_view.gd `_resolve_enemy_board_ring_path`; assets/pieces/base_ring_*.png | 플레이어 골드만 맞습니다. 적 링은 종류가 아니라 위협도 기준(초록/주황/빨강)이며, 늑대인간·괴물 종은 없습니다. |

### 2.4 §4-C 과거 GDD·백로그

| ID/항목 | 판정 | 문서 위치 | 소스 파일:함수 | 비고 |
| --- | --- | --- | --- | --- |
| B-01 수면 스트레스 감소 차등 | 1) 구현됨 | 기준 §4-C(108행) | game_state.gd:2197 `evaluate_sleep_zone`, 2250 `apply_sleep_rest_recovery` | 안전 -16 / 위험 -5로 연결됐습니다. **결함:** 함수는 위험도 `low`를 찾지만 맵 값은 `safe`라서, 평지의 "평온한 지형" 분기가 실행되지 않습니다. |
| B-02 완만한 기온 하강·임계치 HP 감소 | 1) 구현됨 | 기준 §4-C(109행), GDD §11(138행) | game_state.gd:511 `compute_vital_threshold_hp_loss`, 533 `advance_day` | 20℃에서 시작해 하루 0.6℃씩 내려갑니다. |
| 동굴·모닥불 수치표 | 2) 일부 구현 | 기준 §4-C(110행) | foraging_system.gd:2671 `use_campfire`; data/pois.json | 모닥불은 +1.5℃로 동작합니다. 동굴은 카드·미니어처 데이터만 있고 맵에 나오지 않으며 효과도 없습니다. |
| B-05 숲 은엄폐 | 1) 구현됨 | 기준 §4-C(112행), GDD §11(137행) | hex_grid.gd:257 `can_enemy_detect_target` | 적 탐지 차단이 동작합니다. 이동 2 AP와 시야 -1은 남아 있습니다. "대신"을 "패널티의 보상으로"라고 읽은 판정입니다(§6). |
| 동적 확장·재방문 확률·POI 고갈 | 1) 구현됨 | 기준 §4-C(113행), GDD §6(70행) | hex_grid.gd:1313 `expand_around`, 840 `consume_tile_drop`; foraging_system.gd:629 `get_forage_success_chance_for_visits` | 모두 연결됐습니다. 시작 지도(반경 3)에는 POI가 없고 확장 타일에만 생깁니다. |
| 드롭 테이블 분리 | 1) 구현됨 | 기준 §4-C(114행), GDD §8(95행) | foraging_system.gd `FORAGE_TABLE`, `POI_DROP_TABLES`, `MAP_EVENTS`; dice_combat.gd `ENEMY_PRESETS` | 지형·POI·이벤트·적별로 나뉘어 있습니다. |
| B-09 배낭 카드 3단·clip_contents | 1) 구현됨 | 기준 §4-C(116행), GDD §11(140행) | survival_hud.gd:8404 `_refresh_backpack_modal`, 8519 | 이미지·이름·설명 노드와 `clip_contents = true`를 확인했습니다. |
| B-10 잔여 AP 턴 종료 확인 | 1) 구현됨 | 기준 §4-C(117행), GDD §11(141행) | survival_hud.gd:6416 `request_next_day_with_confirmation` | END TURN 버튼에 연결됐습니다. |
| B-12 로그 인플레이스 확장 | 2) 일부 구현 | 기준 §4-C(118행), GDD §11(143행) | survival_hud.gd:5781 `_render_log_lines` | 확장과 상시 스크롤바는 구현됐지만, 로그 바가 기본 숨김이라 메뉴에서 켜야 합니다. |
| 로드 확인 다이얼로그 | 1) 구현됨 | 기준 §4-C(119행), GDD §9(114행) | survival_hud.gd:7425 `request_load_with_confirmation` | 메뉴의 로드 버튼에 연결됐습니다. 메인 화면 CONTINUE와 세이브 슬롯 LOAD는 확인 없이 바로 로드합니다. |
| 초기 지급·빈 물병 채수 | 1) 구현됨 | 기준 §4-C(120행), GDD §11(139행) | game_state.gd `DEFAULT_STARTING_ITEMS`; foraging_system.gd:1776 `collect_polluted_water` | 통조림·나뭇가지·생수를 지급하고, 빈 물병이 없으면 채수를 막습니다. |
| 멀티 엔딩 | 3) 미구현 | 기준 §4-C(122행), GDD §6(71행) | game_state.gd:913 `trigger_ending_victory` | 엔딩 5종의 조건이나 분기가 없습니다. 범용 승리 함수만 있고 테스트에서만 호출됩니다. |
| 장비 슬롯·패시브 유물 슬롯 | 2) 일부 구현 | 기준 §4-C(123행) | game_state.gd:2511 `equip_card_at`, 2560 `add_relic` | 무기·방어구·도구 3칸은 동작합니다. 보조 슬롯은 없고, 방한복은 체온에 영향을 주지 않습니다. 유물은 화면만 있고 얻는 경로가 없습니다. |
| 악기·배탈 확률·사냥/발자국 | 3) 미구현 | 기준 §4-C(124행) | (없음) | 하모니카는 카드 이미지만 있고 items.json에 없습니다. |

## 3. 참고: "완료" 표시와 에셋 재확인 (기준 문서 §1·§3)

| ID/항목 | 판정 | 문서 위치 | 소스 파일:함수 | 비고 |
| --- | --- | --- | --- | --- |
| 코어 턴·AP 루프 | 1) 구현됨 | 기준 §1(18행) | game_state.gd:533 `advance_day` | 스모크 재실행 통과. |
| 맵 & 헥스 그리드 | 2) 일부 구현 | 기준 §1(19행) | hex_grid.gd:1005 `get_tile_summary` | 그리드 기능은 동작하지만, "타일 요약 HUD 표시"는 기본 숨김입니다(V2-01). |
| 아이템 & 카드 | 1) 구현됨 | 기준 §1(20행) | foraging_system.gd `craft_deterministic`, `dismantle_deterministic_at` | 배낭 탭에 연결됐습니다. |
| 생존 스탯 & 상태이상 | 2) 일부 구현 | 기준 §1(21행) | game_state.gd:1027 `modify_pollution`, 1036 `modify_infection` | 감염은 오염수를 마시면 늘어납니다. 오염도를 올리는 호출은 없어, 새 게임에서 씻기가 사실상 효과가 없습니다. |
| 전투 & 소음 | 1) 구현됨 | 기준 §1(22행) | combat_session.gd `apply_combat_entry_cost`, `apply_to_game_state` | 돌입 AP 1 / HP -20과 중복 반영 차단을 확인했습니다. |
| 이벤트 & UI/UX | 2) 일부 구현 | 기준 §1(23행) | survival_hud.gd:22~23, 5781 `_render_log_lines` | 이벤트 3종과 요약 패널은 동작합니다. 최근 로그는 4줄이고 기본 숨김입니다(문서는 5~8줄). |
| 세이브 & 백업 | 1) 구현됨 | 기준 §1(24행) | game_state.gd `save_to_file`, `load_from_file` | 스모크 재실행 통과. |
| 다국어·카드 시트 | 1) 구현됨 | 기준 §1(25행) | data/items.json, locale/ | 임시 분할 스크립트 `scripts/tests/split_*.gd` 3개와 `assets/overlays/split_overlays.py`가 남아 있습니다. |
| P-01 지형 타일 8종 | 2) 일부 구현 | 기준 §3.1(53행) | assets/tiles/ | 파일은 7종입니다. city와 lake는 지형으로 쓰이지 않습니다. |
| P-02~P-08, P-11 에셋 | 1) 구현됨 | 기준 §3.1(54~61행) | assets/ 하위 폴더 | 폴더와 파일을 확인했습니다. 풍차 미니어처는 맵에 쓰이지 않습니다. |
| P-09 / P-10 / P-12·WildCamp 로고 | 2) 일부 구현 | 기준 §3.1(62행) | 커밋 f0fdc39, 14375e8 | 문서는 "미적용/대기"지만 P-09~P-12는 커밋에서 임포트·연결됐습니다. WildCamp 로고 파일은 없습니다. |
| 사운드 BGM 4종·SFX 14종 | 3) 미구현 | 기준 §3.2(64~69행) | (없음) | assets/audio 폴더와 오디오 재생 코드가 없습니다. 문서 표시와 같습니다. |

## 4. 구현됐는데 문서에 없는 항목

| ID/항목 | 판정 | 문서 위치 | 소스 파일:함수 | 비고 |
| --- | --- | --- | --- | --- |
| N-01 월드 시드 입력·코드·무작위 생성 | 4) 문서에 없음 | 없음 | survival_hud.gd `trigger_set_world_seed_text`, `trigger_randomize_world_seed`; game_state.gd:2354 `set_world_seed_from_text` | GDD §8에는 시드 기반 생성 원칙만 있습니다. |
| N-02 수동 세이브 슬롯 3개·삭제 | 4) 문서에 없음 | 없음 | survival_hud.gd:12432 `open_save_load_modal`, 12513 `trigger_delete_manual_slot` | 자동 저장 칸과 함께 한 창에 표시됩니다. |
| N-03 적 도감(Enemy Intel) | 4) 문서에 없음 | 없음 | survival_hud.gd:11828 `open_enemy_intel_modal`; game_state.gd:1267 `record_enemy_intel` | 조우·처치 기록과 검색·필터가 있습니다. |
| N-04 수동 전투 화면 | 4) 문서에 없음 | 없음 | survival_hud.gd `start_manual_combat`, `execute_manual_combat_action`; combat_session.gd | 대상 선택, 명중률·도주율 표시, 퀵 아이템 창이 있습니다. 소음 전투는 여전히 자동 진행입니다. |
| N-05 턴 종료 시 적 이동·겹침 전투·도주 후퇴 | 4) 문서에 없음 | 없음 | hex_grid.gd:450 `advance_enemies_turn`, 537 `find_safe_retreat_coord`; survival_hud.gd `_trigger_map_enemy_overlap_combat` | GDD §11에는 예상 경로 화살표만 있습니다. |
| N-06 일차별 동적 적 스폰 | 4) 문서에 없음 | 없음 | hex_grid.gd:569 `spawn_dynamic_enemies_for_day` | 상한 2~5체. V2-17의 소음 기반 즉시 스폰과는 다릅니다. |
| N-07 일차별 적 능력치 상승·출현 풀 | 4) 문서에 없음 | 없음 | dice_combat.gd `get_day_combat_scaling`, `pick_enemy_preset_for_day` | 2일차와 4일차에 단계가 오릅니다. |
| N-08 확률적 큰 소음 발생 | 4) 문서에 없음 | 없음 | foraging_system.gd:932 `roll_loud_noise_event` | 채집 등 행동 때 확률로 소음이 커집니다. |
| N-09 타일에 모닥불 설치·저장 | 4) 문서에 없음 | 없음 | hex_grid.gd:553 `set_tile_campfire` | 맵에 모닥불 말이 표시됩니다. |
| N-10 활성 효과 표시줄·펼침 트레이 | 4) 문서에 없음 | 없음 | survival_hud.gd:3048 `_build_active_effects_tab`; game_state.gd:1969 `add_active_effect` | 버프·패시브·디버프와 남은 턴을 표시합니다. |
| N-11 수면 결과 창·숙면/불안한 밤 | 4) 문서에 없음 | 없음 | survival_hud.gd:7255 `show_sleep_summary_modal`; game_state.gd:2250 `apply_sleep_rest_recovery` | **부분:** 숙면/불안한 밤 효과는 표시만 되고 다른 수치에 쓰이지 않습니다. |
| N-12 전투 후 보너스 카드 3택 | 4) 문서에 없음 | 없음 | survival_hud.gd:9909 `_build_default_loot_draft_cards` | **부분:** 응급 정비(HP +8, 스트레스 -6)만 실제로 작동합니다. 탐색의 행운과 야간 경계는 표시만 됩니다. 채집 전리품 창에도 나옵니다. |
| N-13 파생 전투 스탯 표시 | 4) 문서에 없음 | 없음 | game_state.gd:2627 `get_derived_combat_stats` | **부분:** 채집 행운과 Speed/Flee 수치는 표시용이며 실제 판정에 쓰이지 않습니다. |
| N-14 배낭 카드 버리기 | 4) 문서에 없음 | 없음 | survival_hud.gd:9541 `trigger_discard_selected_card` | 확인 창 없이 바로 버립니다. |
| N-15 조합 레시피 칩 바 | 4) 문서에 없음 | 없음 | survival_hud.gd `_refresh_backpack_recipe_chips` | 제작 가능 여부를 ✓로 표시합니다. |
| N-16 같은 카드 묶음 표시 | 4) 문서에 없음 | 없음 | survival_hud.gd:9647 `get_stacked_backpack_cards` | 배낭과 전리품 창에 xN으로 표시됩니다. |
| N-17 시간대 배지 | 4) 문서에 없음 | 없음 | game_state.gd:2608 `get_day_time_phase`; survival_hud.gd:4213 `_refresh_day_phase_badge` | 보드 화면에 표시됩니다. |
| N-18 언어 전환 버튼 | 4) 문서에 없음 | 없음 | survival_hud.gd:1185 `cycle_locale` | ko → en → ja 순환. 문서에는 번역 데이터와 키 분리만 있습니다. |
| N-19 메인 메뉴 최고 기록 메모 | 4) 문서에 없음 | 없음 | survival_hud.gd:6595 부근; game_state.gd:2619 `get_best_survival_days` | LATEST RECORD 카드입니다. 전투·이벤트 중 사망은 이력에 빠집니다. |

## 5. 문서끼리 충돌하는 내용

| 주제 | 문서 A | 문서 B | 현재 코드 |
| --- | --- | --- | --- |
| 하단 버튼·레이아웃 | GDD §7(85행) 액션 버튼을 하단에 집중, §8(102행) 하단 3칸, §9·§10 좌하단/우하단 분리 | V2-05: 메뉴/가방/턴종료/액션 | MENU / ACTION / BAG / END TURN |
| 이벤트 창 | GDD §6(67행) 선택을 강제하는 모달 | V2-07 X로 닫고 토글하는 우측 패널 | 강제 중앙 모달 |
| 액션 창 위치 | GDD §9(112행) 우하단 | V2-06 우측 고정 | 하단 중앙 토스트 |
| 숲 이동 AP | GDD §6 표(74행) 1 | GDD §11(137행) 2 | 2 |
| 언덕 | GDD §6 표(75행) AP 1, 시야 3 | (다른 문서 언급 없음) | AP 2, 시야 보너스 없음 |
| 산·강 | GDD §6 표(76·77행) 산 AP 4, 강 AP 2로 이동 가능 | 기준 §1(19행) 불가 지형 차단 | 둘 다 통행 불가 |
| 턴 종료 시 HP | GDD §8(99행) 매번 소폭 감소 | GDD §11(138행), 기준 B-02 임계치 이하에서만 | 임계치 이하에서만 |
| 로그 줄 수 | GDD §7·§8 6줄, 기준 §1 5~8줄 | GDD §9·§10 1줄 | 4줄, 기본 숨김 |
| 막대 색 임계치 | GDD §2 60/30%, 스트레스 30/70% | (다른 문서 언급 없음) | 50/25%, 스트레스 50/75% |
| 말 링 색 | 기준 §4-B 적 종류별 | 기준 §3.1 P-04 링 4종(종류 구분 없음) | 위협도별 |
| 메인 메뉴 | GDD §11(142행) 4항목, 저장 유무에 따라 자동 분기 | V2-11 5버튼 | 5버튼, 항상 메뉴부터 시작 |
| P-09/P-10/P-12 | 기준 §3.1 미적용/대기 | 커밋 f0fdc39·14375e8 연결 | 연결됨(WildCamp 로고 제외) |
| 에셋 경로 규칙 | ART_ASSETS `unit_*.png`, `item_*.png` 등 | 기준 §3.1 `enemies/`, `pieces/`, `miniatures/` | 기준 문서 쪽 구조 |
| 저장소 경로 | 기준 문서·AGENTS `E:\BeAlone_Project\BeAloneReborn` | (이번 작업 지시) `C:\Dev\BeAloneReborn` | C: 경로 |
| 게임 이름 | GDD BeAlone | 기준 문서 WildCamp | BeAloneReborn |

기준 문서 §4-C의 `[ ]` 중 동적 확장, 드롭 분리, 로드 확인, 초기 지급은 이미 구현돼 있어 표시가 현재 코드와 다릅니다.

## 6. 불확실·미확인

1. **V2-04(판정 자체가 불확실):** 목표 크기와 비교 기준이 없습니다. 원하는 px 값을 정하면 판정할 수 있습니다.
2. **B-05(해석):** "이동 2 AP·시야 -1 대신"이 패널티 제거를 뜻한다면 "일부 구현"으로 바뀝니다.
3. **화면 품질:** 헤드리스로만 실행해 강·도로 이음새(V2-16), 시안 B와의 시각적 일치, 겹침 여부는 보지 못했습니다. `docs/ui_refs/` 시안 이미지와도 대조하지 않았습니다.
4. **UI-02 실기기:** 모바일·소형 화면의 가독성과 터치는 실제 기기에서 확인하지 않았습니다.
5. **원문이 없는 문서:** 기준 문서가 언급한 `BACKLOG.md`, `Bealone 개선 방안 v2`, `UI 시안 B 가이드`, `사운드 목록`, `Bealone 개발 완료 문서`가 docs/에 없어, 기준 문서의 요약만으로 판정했습니다.

## 7. 씬·프로젝트 설정과 검증

| 확인 대상 | 결과 |
| --- | --- |
| `scenes/main.tscn` | Main 아래 HexMapView(`hex_map_view.gd`)와 SurvivalHUD(`survival_hud.gd`)만 있습니다. UI는 모두 코드로 만듭니다. |
| autoload | `GameState` 1개, 정상 등록. |
| 입력 설정 | `[input]` 액션이 없습니다. 마우스·터치를 `_unhandled_input`에서 직접 처리하며, 키보드 단축키는 없습니다. |
| 번역 등록 | items.ko/en/ja만 등록. cards는 런타임 로드. |
| 스모크 테스트 4종 | 복사본에서 재실행, 모두 통과. |
| 메인 씬 헤드리스 실행 | 정상 종료. 스크립트 UID 2개가 유효하지 않아 경로로 대체 로드한다는 경고가 있습니다(복사본에서 관찰). |
| 보드 말·링 이미지 | 표본 7개(링 4, 말 2, 집 1)의 우하단에 반투명 ✦ 워터마크가 남아 있습니다. |

스모크 통과는 함수 동작을 뜻할 뿐, 실제 플레이에서 연결됐다는 뜻은 아닙니다. 여러 기능이 테스트에서만 호출됩니다.
