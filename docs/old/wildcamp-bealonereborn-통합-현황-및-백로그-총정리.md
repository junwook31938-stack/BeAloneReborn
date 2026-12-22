# WildCamp (BeAloneReborn) 통합 현황 및 백로그 총정리

> **작성 목적:** 여러 문서(`GDD.md`, `Bealone 개발 완료 문서`, `Bealone 개선 방안 v2`, `ART_ASSETS.md`, `UI 시안 B 가이드`, `사운드 목록`, 작업 로그)에 난잡하게 섞여 있는 \*\*구현 완료 건 / 혼합·검증 필요 건 / 옛날 기획 / 신규 개선 건(V2)\*\*을 하나로 통합해, 실제 구현된 항목을 확인하고 앞으로 필요한 작업만 추려내기 위한 기준 문서입니다.
>
> **프로젝트 기준 환경**
>
> * **저장소 / 엔진:** `E:\BeAlone_Project\BeAloneReborn` / Godot 4.8 (Compatibility 렌더러, GDScript)
> * **불변 원칙:** `.tscn` 직접 수정 지양, `godot/.godot/` 및 레거시 폴더(`BeAlone2170318/`, `생존게임 컨셉2017/`) 수정 금지, `save_mvp.json` 하위 호환 및 카드 40장 제한 유지

---

## 1. 실제 구현 완료 확정 항목 (코드·스모크 테스트 기준)

`Bealone 개발 완료 문서` 및 작업 로그에서 `main` 병합과 헤드리스 스모크 4종(`smoke_hex_grid.gd`, `smoke_foraging.gd`, `smoke_dice_combat.gd`, `smoke_save_load.gd`) 통과가 확인된 핵심 기능입니다.

| 영역 | 구현 완료 항목 | 관련 파일 / 브랜치 근거 | 비고 |
| --- | --- | --- | --- |
| **코어 턴 · AP 루프** | 일일 AP(4) 기반 이동·채집, 일차 진행(`advance_day`), N일 생존 승리/패배 판정, 종료 시 `Reset / Retry` 외 버튼 잠금 | `game_state.gd`, `survival_hud.gd` (`feat/mvp-polish`, `feat/content-v4`) | 스모크 통과 |
| **맵 & 2D 헥스 그리드** | 헥스 좌표/이동/불가 지형 차단, 지형·위험도·Fog 시각화, 타일 요약 HUD 표시 | `hex_grid.gd`, `hex_map_view.gd` (`feat/hex-map`, `feat/content-v4`) | `smoke_hex_grid.gd` 통과 |
| **아이템 & 카드 시스템** | 카드 40장 상한(이동 시 제한), 카드 메타(`kind`, `delta`), 인벤토리 카드 사용 UI, **확정 조합/분해 배낭 탭** | `foraging_system.gd`, `survival_hud.gd` (`feat/gdd-v03-backpack-tabs`) | `smoke_foraging.gd` 통과 |
| **생존 스탯 & 상태이상** | HP·스트레스·허기·갈증 델타 반영, 사망(`is_alive == false`) 전이, `pollution`(오염도) / `infection`(감염) 분리 규칙 | `game_state.gd` (`feat/gdd-v03-*`) | 세이브 하위 호환 유지 |
| **전투 & 소음 시스템** | 주사위 미니 턴제 전투, 적 프리셋 확장·보상 메타, 도주 성공/실패 반격, **전투 진입 시 AP 1 소모(부족 시 HP -20)**, 소음 임계치 및 감쇠, `apply_to_game_state()` 중복 반영 차단 | `dice_combat.gd`, `foraging_system.gd` (`fix/restore-content-v5-combat-backup`, `6d08352`) | `smoke_dice_combat.gd` 통과 |
| **이벤트 & UI/UX** | 맵 이벤트 3종 + 2지선다 분기, 최근 로그(5\~8줄), 런 종료/승리 요약 패널 | `foraging_system.gd`, `survival_hud.gd` (`feat/content-v4`, `214b928`) | \- |
| **세이브 & 백업** | `save_mvp.json` 저장/로드 왕복, 구버전 스키마 폴백, `saved_at` 메타 및 `save_mvp.bak.json` 복구 폴백 | `game_state.gd` (`fix/restore-content-v5-combat-backup`, `6d08352`) | `smoke_save_load.gd` 통과 |
| **다국어 · 카드 시트 매핑** | `cards.ko/en/ja.translation`, `items.json` & `items.csv` 연동, 504×710 카드 프레임 1·2차 10종 분할/임포트 | `godot/data/items.json`, `godot/locale/` (`feat/gdd-v036-polish` 등) | 임시 분할 스크립트 정리 필요 |

---

## 2. 구현/지시 이력은 있으나 실제 코드 확인·검증이 필요한 항목 (`[~]`)

프롬프트가 작성되었거나 작업 중 브랜치가 갈라졌던 항목들입니다. **추가 개발 전에 현재 `main` 코드에 실제로 살아 있는지 먼저 확인**해야 합니다.

* `[~]` **이벤트 모달 강제화 & 전리품 `[획득]/[취소]` 다이얼로그** (`feat/event-loot-modal`, `main 0a76c77` 기준 분기)
* `[~]` **스탯·판정 규칙 (`STAT-01`\~`STAT-03`)**: 근력(`STR`) 기반 `get_card_limit()` 보정, 민첩(`DEX`) 도망/소음 연동, 손재주(`FIN`) 독립 판정(`roll_check`) 분해 내역 표시
* `[~]` **저장 모드 분리 (`normal` / `ironman`) & 런 종료 상세 기록 로그 & i18n 키 헬퍼** (`feat/gdd-v03-stage4`)
* `[~]` **UI-01\~UI-06 반영 여부**:
  * `[UI-01]` 이미 지나간 타일 안내
  * `[UI-02]` 동적 해상도 스케일링 (모바일 세로/소형 화면)
  * `[UI-03]` 배낭 카드 행렬 모달
  * `[UI-04]` 생존 막대 HUD 오버레이 및 색상 전환(초록/노랑/빨강)
  * `[UI-05]` 치명 경고 팝업 ("죽음 앞에 있다")
  * `[UI-06]` 판정 스탯 표시 (`▲` 초록 / `▼` 빨강)
* `[~]` **v0.3.1\~v0.3.6 피드백 반영분**: 드래그 패닝(`_pan_offset`, `[내 위치]` 버튼), 2단계 탭 이동, 물통 잔량(`3/3`)/비우기/오염된 물 채수·정수, 강(RX) 5타일 펼침 생성 & 2차 베지어 곡선 오토타일링, 배낭 아이템 적용 전 수치 미리보기

---

## 3. 에셋 & 사운드 현황

### 3.1 이미지 에셋 (P-01 \~ P-12 완료 기준)

| 단계 | 내용 | 수량 | 경로 / 상태 |
| --- | --- | --- | --- |
| P-01 | 지형 타일 (평지·숲·언덕·산·강·호수·도시 등) | 8종 | **완료** |
| P-02 | 강·도로 오버레이 (`cap`, `straight`, `curve_wide`, `curve_sharp`, `hub`) | 1세트 | **완료** (`godot/assets/overlays/`) |
| P-03 | POI 미니어처 (집·동굴·텐트·보급소·모닥불·풍차) | 6종 | **완료** (`godot/assets/miniatures/`) |
| P-04 | 보드게임 말(6종) & 베이스 링(4종) | 10종 | **완료** (`enemies/`, `pieces/`) |
| P-05 | 플레이어·적 초상화 | 6종 | **완료** (`godot/assets/enemies/`) |
| P-06 | 아이템 (식량·수분·의약품) | 15종 | **완료** (`godot/assets/items/`) |
| P-07 | 아이템 (재료·도구·장비) | 20종 | **완료** (`godot/assets/items/`) |
| P-08 | 카드 프레임(4종) & POI·상태이상·보너스 카드(8종) | 12종 | **완료** (`frame_card_*` 4종 포함) |
| P-11 | 나무 주사위 d6 (초록 눈 `#4A9B62`) | 6종 | **완료** (`godot/assets/ui/dice/`) |
| P-09 / P-10 / P-12 | 추가 카드/UI 대기 에셋 및 `WildCamp_Title_Logo_Silhouette.png` | \- | **미적용/대기** |

### 3.2 사운드·음악 에셋 (전체 미작업 `[ ]`)

* **저장 예정 경로:** `godot/assets/audio/bgm/`, `godot/assets/audio/sfx/` (`.ogg` 권장, BGM/SFX 오디오 버스 분리)
* **BGM 4종 `[ ]`:** `bgm_title.ogg`, `bgm_day_explore.ogg`, `bgm_night_camp.ogg`, `bgm_combat_tension.ogg`
* **SFX 14종 `[ ]`:** `sfx_ui_click`, `sfx_ui_popup_open`, `sfx_ui_popup_close`, `sfx_move_grass`, `sfx_move_road`, `sfx_card_draw`, `sfx_card_use`, `sfx_dice_roll`, `sfx_forage`, `sfx_craft_ok`, `sfx_campfire_ignite`, `sfx_noise_alert`, `sfx_hit_light`, `sfx_ending_safe`
* *(우선 적용 권장: BGM 2종 `title`/`day_explore` + 핵심 SFX 5종 `ui_click`, `move_grass`, `dice_roll`, `card_draw`, `noise_alert`)*

---

## 4. 미구현 · 추가 개발 후보 전체 목록 (추려내기용)

### A. 최신 개선 방안 v2 (시안 B · WildCamp 기준, `[ ]` 미반영)

| ID | 영역 | 대상 파일 | 한 줄 요약 |
| --- | --- | --- | --- |
| **V2-01** | UI | `survival_hud.gd` | 타일 선택 시 타일·유닛·건물(POI) 정보창을 화면 좌측에 표시 |
| **V2-02** | 맵/AI | `hex_map_view.gd`, `hex_grid.gd` | 적 예상 이동 경로를 해당 턴 이동 가능 거리(유닛별 1\~2칸+)만큼만 표시 |
| **V2-03** | UI | `survival_hud.gd` | 모든 다이얼로그 우측 상단에 작은 `X` 닫기 버튼 추가 |
| **V2-04** | UI | `survival_hud.gd` | 버튼 내 아이콘 크기 확대 (가시성 개선) |
| **V2-05** | UI | `survival_hud.gd` | 하단 버튼 순서 변경: `1) 메뉴, 2) 가방, 3) 턴종료, 4) 액션` |
| **V2-06** | UI | `survival_hud.gd` | 액션 팝업 우측 고정/토글 유지 (액션 실행 후 자동 닫힘 제거) |
| **V2-07** | UI | `survival_hud.gd` | 이벤트 발생 패널을 액션과 동일한 우측 양피지 패널로 통일 (`X` 닫기·토글 지원) |
| **V2-08** | UI | `survival_hud.gd` | 상단 HUD 생존 게이지(HP/Food/Water/Stress) 확대 및 버프 배지 축소 |
| **V2-09** | UI | `survival_hud.gd` | 좌측 선택 타일 정보창(폭·폰트·여백) 확대 및 시인성 개선 |
| **V2-10** | 맵/밸런스 | `hex_grid.gd`, `foraging_system.gd`, `hex_map_view.gd`, `survival_hud.gd` | 도로 타일 기능 연결 (이동 AP 보정·소음/조우 리스크·좌측 정보창 1줄 요약) |
| **V2-11** | 리브랜딩/시스템 | `survival_hud.gd`, `game_state.gd`, 타이틀 에셋 | 제목·로고 `WildCamp` 전환, 3단 난이도 프리셋(쉬움/보통/하드코어), 기본 엔딩(무사 귀환/캠프 정착), 메인화면(`NEW GAME / CONTINUE / RECORDS / SETTINGS / QUIT`) |
| **V2-12** | 연출/UI | `hex_map_view.gd` | 보드게임 말 이동 연출 (그림자 분리·포물선 들기·확대/기울기·착지 스쿼시) |
| **V2-13** | 연출/전투 | `hex_map_view.gd`, `survival_hud.gd` | 전투·판정 역동성 연출 (공격 돌진·피격 넉백/플래시·주사위 펀치·소음 펄스·히트스톱) |
| **V2-14** | 맵/이벤트 | `hex_grid.gd`, `foraging_system.gd`, `hex_map_view.gd`, `survival_hud.gd` | 타일 위 이벤트 아이콘 마커 표시 및 선택형 인카운터 10종 확장 (모노폴리식) |
| **V2-15** | 카메라/저장 | `hex_map_view.gd`, `survival_hud.gd` | 세이브 로드 시 원점이 아닌 현재 저장 좌표(`player_coord`)로 카메라 즉시 포커스 |
| **V2-16** | 맵/렌더링 | `hex_grid.gd`, `hex_map_view.gd` | 신규 타일 4종(`marsh`/`ruins`/`farmland`/`cliff`) 확장 및 강·도로 끊김/삼각형 엉킴 개선 |
| **V2-17** | UI/이벤트 | `hex_grid.gd`, `foraging_system.gd`, `survival_hud.gd` | 소음 누적 기반 확률적 이미지 이벤트 패널(2지선다) 및 주변 타일 적 접근 스폰 |

### B. `UI 시안 B 가이드` 리스타일 항목 (아직 미적용 시)

* 밝은 미색 종이 지도(`#F8F4EC`) + 오크 우드 프레임(`#C89E68 ~ #A87C4C`) + 브라스 코너(`#D4AF37`)
* 타일 레이어링(배경 POI + 전경 말) 및 동일 타일 다중 말 배치 오프셋 정렬
* 말 베이스 링 컬러 고정: 플레이어(골드 `#D4AF37`), 좀비(보라 `#7E57C2`), 늑대인간(주황 `#D84315`), 괴물(청록 `#00897B`)

### C. 과거 GDD(`v0.1~v0.3.6`) · `BACKLOG.md`에서 넘어온 미구현/보류 항목

> **주의:** 이 중 일부는 `V2` 항목(예: 좌측 정보창, 우측 이벤트 패널, 리브랜딩 등)과 **충돌하거나 이미 대체**되었으므로, 추려낼 때 중복 적용을 피해야 합니다.

* **밸런스 / 생존**
  * `[B-01]` 턴 종료(수면) 시 스트레스 감소(안전지대 차등): 주택/텐트 보너스, 위험 타일/고소음 축소
  * `[B-02]` 외기 온도 완만 하강(20℃ 시작) 및 체온·허기·갈증 임계치 이하 시에만 HP 감소
  * `[ ]` 동굴(`cave`)·모닥불(`campfire`) 체온/은폐 효과 수치표 확정
* **맵 / 탐험 / 규칙**
  * `[B-05]` 숲 은엄폐 밸런스: 이동 2 AP·시야 -1 대신 적 시야 상실·탐지 차단 부여
  * `[ ]` 시야 경계 도달 시 동적 타일 확장 및 재방문 타일 채집 확률 감소·POI 고갈
  * `[ ]` 지형·POI·이벤트·적별 드롭 테이블 개연성 분리
* **UI / 편의성**
  * `[B-09]` 배낭 카드 3단 확대(`[이미지 / 이름 / 설명]`) 및 `clip_contents = true`
  * `[B-10]` AP가 남아 있을 때 턴 종료 시 `[예 / 아니오]` 확인 팝업
  * `[B-12]` 알림 로그 인플레이스 확장(`펼치기` 시 세로 확장, 스크롤바 기본 노출)
  * `[ ]` 로드 확인 다이얼로그 ("최근 저장한 기록으로 로드하시겠습니까?")
  * `[ ]` 초기 지급 아이템(음식·나뭇가지·생수) 및 빈 물병(`empty_bottle`) 보유 시에만 채수 허용
* **장기 확장 / 아카이브 아이디어**
  * `[ ]` 멀티 엔딩 확장 (군인 구출, 생존자 팀 합류, 백신 개발, 헐크화, 스트레스 2단계 하락 극단 선택)
  * `[ ]` 착용 장비 슬롯(무기/방한복/도구/보조) 및 패시브 유물 슬롯(배낭/반지/편지 등)
  * `[ ]` 악기 연주(내구도 소모로 스트레스 감소), 날것 섭취 배탈 확률, 사냥/발자국 추적

---

## 5. 다음 정리 권장 순서

1. **코드 실제 상태 검증:** 2번 섹션(`[~]`) 항목들이 현재 `main` 브랜치 코드에 실제로 들어가 있는지 Antigravity로 한 번만 점검합니다.
2. **추려내기(선별):** 4번 섹션의 \*\*A(V2-01\~V2-17)\*\*와 **C(과거 백로그)** 중 **정말 반영할 항목만 남기고 나머지는 보류/폐기**로 지웁니다.
   * 특히 \*옛날 UI 레이아웃(`v0.3.3~v0.3.5`의 하단 3칸 배치 등)\*과 \*최신 `V2` 시안 B 레이아웃(`1)메뉴 2)가방 3)턴종료 4)액션`, 우측 고정 패널)\*이 서로 충돌하므로 **시안 B(`V2`) 기준으로 통일**하는 것을 권장합니다.
3. **1 배치 = 1 목적 구현:** 추려낸 항목만 작은 단위(예: `V2-01+V2-09` 좌측 정보창, `V2-03~V2-07` 우측 패널·버튼 정리)로 묶어 구현 후 스모크 4종을 통과시킵니다.

---

## 6. 문서에 없던 구현 항목

> 2026-12-22, 커밋 `14375e8`의 `godot/` 소스를 확인해 추가했습니다. 전체 비교표는 `docs/IMPLEMENTATION_STATUS.md`에 있습니다. "부분"은 화면에는 나오지만 일부 효과가 실제 수치에 쓰이지 않는다는 뜻입니다.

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
