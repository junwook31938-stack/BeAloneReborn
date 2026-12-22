# BeAloneReborn (WildCamp) 개발 필요건 목록 (상세 통합본)

> **기준일 / 커밋:** 2026-12-22 / `14375e8` (`main`) **문서 성격:** `IMPLEMENTATION_STATUS.md` 실제 소스 대조 결과에서 도출된 **결함(버그)·미연결**, **미구현(`3`)**, **일부 구현(`2`)**, **사운드 미작업**, **확인·결정 필요 사항**에 기존 기획 문서(`Bealone 개선 방안 v2`, `UI 시안 B 가이드`, `WildCamp 사운드 목록`, `GDD`)의 **상세 요구사항·수치표·수용 기준**을 모두 통합한 최종 개발 작업 기준서입니다.

---

## 1. 최우선 수정 필요 결함 (코드에 버그/미연결이 있는 건)

이미 구현된 기능이지만 연결이 빠져 있거나 값 불일치로 작동하지 않는 항목입니다.

1. **평지 수면 안전 판정 버그 (`B-01`)**
   * **원인:** `game_state.gd:2197` `evaluate_sleep_zone`이 위험도 `low`를 찾지만, 실제 맵 데이터 값은 `safe`여서 평지의 "평온한 지형" 스트레스 감소 분기가 실행되지 않음.
   * **조치:** 위험도 판정 기준을 `safe`와 일치시켜 안전(-16) / 보통 / 위험(-5) 3단계 차등이 정상 작동하도록 수정.
2. **전투·이벤트 중 사망 시 RECORDS 기록 누락 (`N-19`)**
   * **원인:** `_record_run_history_once`가 턴 종료 경로(`survival_hud.gd:862, 866`)에서만 호출됨.
   * **조치:** 전투·이벤트 도중 사망(`is_alive == false`) 전이 시에도 `append_run_history`가 호출되도록 연결.
3. **"무한 엔딩" 모드 승리 불가 (`V2-11` / 멀티 엔딩)**
   * **원인:** `game_state.gd:913` `trigger_ending_victory`가 테스트에서만 호출되어 실제 플레이에서 승리할 경로가 없음.
   * **조치:** `V2-11` 기본 엔딩(목표 일수 생존: 무사 귀환 / 캠프 정착) 및 이벤트/백그라운드 조건 엔딩과 실제 게임 루프를 연결.
4. **오염도 상승 경로 부재**
   * **원인:** `game_state.gd:1027` `modify_pollution`을 올리는 호출이 없어 새 게임에서 강물 `씻기`가 사실상 효과가 없음.
   * **조치:** 오염된 물 접촉, 특정 지형/이벤트, 시체/폐허 수색 등 실제 플레이 중 표면 오염도가 오르는 트리거 연결.
5. **스탯 변경 경로 부재 (`STAT-01` · `STAT-02` · `UI-06`)**
   * **원인:** `apply_stat_modifier`(838) · `set_base_stat`(762)을 테스트만 호출해 새 게임에서 근력·민첩이 기본값(`2`)으로 고정됨(카드 한도 40·소음 보정 0 고정).
   * **조치:** 장비/유물/상태이상/버프·디버프 아이템과 `apply_stat_modifier`를 연동하여 실제 플레이 중 스탯이 오르내리도록 연결.
6. **거점(`set_has_shelter`) & 유물(`add_relic`) 미연결**
   * **원인:** 두 함수 모두 테스트에서만 호출되며 실제 게임플레이 획득 경로가 없음.
   * **조치:** 주택/텐트/동굴 진입 또는 텐트 설치 시 거점 플래그 연동, 이벤트/보상 풀에 유물 획득 경로 추가.
7. **표시만 되고 실제 수치에 미반영되는 기능 3건**
   * `N-11` 수면 결과(숙면/불안한 밤) 효과가 다른 수치에 쓰이지 않음.
   * `N-12` 보너스 카드 3택 중 응급 정비(HP +8, 스트레스 -6) 외 `탐색의 행운` · `야간 경계`는 표시만 됨.
   * `N-13` 파생 전투 스탯(채집 행운, Speed/Flee)이 표시용이며 실제 판정에 쓰이지 않음.
8. **시안 B에서 숨겨진 UI 정리**
   * 좌측 정보창(`V2-01` · `UI-01` · `[내 위치]` 버튼), 좌하단 막대·스탯 독(`UI-04` · `UI-06` · 배낭 수치 미리보기 반투명 구간), 로그 바(`B-12`)가 기본 숨김 상태라 메뉴에서 켜야만 보임.

---

## 2. 미구현 항목 (`3) 미구현` — 신규 개발 상세 명세)

### \[V2-05\] 하단 버튼 순서 변경

* **대상:** `godot/scripts/ui/survival_hud.gd` (`BottomFourButtonBar`, line 3707\~3734)
* **현재:** `MENU / ACTION / BAG / END TURN`
* **변경:** `1) 메뉴(MENU)`, `2) 가방(BAG)`, `3) 턴종료(END TURN)`, `4) 액션(ACTION)` 순서로 재배치.
* **수용 기준:** 변경된 순서대로 정렬되며 기존 클릭 이벤트·단축키·비활성화 상태가 정상 동작함.

### \[V2-07\] 우측 이벤트·액션 패널 통일

* **대상:** `godot/scripts/ui/survival_hud.gd` (`present_map_event`, line 1529)
* **현재:** 중앙 전체화면 강제 모달 (`X` 및 토글 없음).
* **변경:** 이벤트 발생 시 별도 중앙 팝업 대신 액션 패널과 동일한 **우측 양피지 패널**로 통일. 우측 상단 작은 `X` 닫기 버튼과 하단 액션 버튼 쪽 손동선에 맞춘 선택지 버튼 구조를 적용해 연속 조작 편의성 확보.
* **수용 기준:** 이벤트 발생 및 액션 실행 시 동일한 우측 영역에서 전환·표시되며, 하단 액션 버튼 재클릭 또는 `X` 버튼으로 일관되게 닫힘 *(단, 강제 선택 이벤트는 기존 잠금 규칙 준수 여부 결정 필요 — §5 참고)*.

### \[V2-09\] 좌측 선택 타일 정보창 확대 (시인성 개선)

* **대상:** `godot/scripts/ui/survival_hud.gd` (`LEFT_PANEL_WIDTH`, line 12 / `_build_left_status_panel`, line 3347)
* **현재:** 폭 `250`, 폰트 `11~12`, 기본 숨김.
* **변경:** 좌측 `SELECTED TILE INFO` 패널의 너비·폰트 크기·아이콘 여백을 확대해 지형명·이동 AP·방문 여부·위험도·시설(잔여 파밍 횟수/엄폐)·유닛 정보를 한눈에 읽기 쉽게 개선.
* **수용 기준:** 기존 `V2-01` 좌측 배치와 중앙 헥스 맵 시야 확보를 유지하면서 텍스트 가독성과 정보 구획이 명확히 개선됨.

### \[V2-12\] 보드게임 말 이동 연출 (체스 말 들기 · 그림자 분리 · 착지 타격감)

* **대상:** `godot/scripts/ui/hex_map_view.gd` (`_draw_board_miniature_piece`)
* **현재:** 트윈·프레임 갱신 없음. 말 즉시 이동, 그림자 고정.
* **상세 요구사항:**
  * **그림자 분리:** `PieceSprite`와 `ShadowSprite`를 분리해 그림자는 바닥 타일을 따라 직선 이동시키고, 높이 올라갈수록 그림자를 넓고 연하게(`scale` 증가, `modulate.a` 감소) 처리.
  * **포물선 상승 · 확대/기울기:** 말 본체는 포물선 궤적(`sin(t * PI)`)으로 위로 들어 올리며 `scale`을 약 `1.12~1.18`배로 확대하고 진행 방향으로 `±4~6도` 미세 기울기 적용.
  * **착지 타격감 (스쿼시&스트레치):** 내려놓는 순간 미세 눌림(`Vector2(1.10, 0.90)` → `Vector2.ONE`)과 효과음(`sfx_card_use.ogg` 등 나무 말 놓는 소리) 연동.
  * *(선택 확장)* `CanvasItem` 셰이더를 활용한 착지 원형 파동(Ripple) 또는 부드러운 그림자 블러.
* **수용 기준:** `hex_grid.gd`의 논리 이동(AP 차감·Fog 갱신·40장 제한)을 건드리지 않고 시각 레이어에만 반영되며, 기존 스모크 4종 회귀 없음.

### \[V2-13\] 전투·판정 역동성 연출 (돌진 · 피격 · 주사위 펀치 · 소음 펄스 · 히트스톱)

* **대상:** `godot/scripts/ui/hex_map_view.gd`, `godot/scripts/ui/survival_hud.gd`
* **현재:** `create_tween`은 팝업 페이드 3곳뿐.
* **상세 요구사항:**
  * **공격 돌진 (`play_attack_lunge`):** 선딜(뒤로 당기며 압축, `0.08s`) → 대상 방향 돌진 타격(`18~28px`, `0.09s`) → 원위치 복귀(`0.14s`).
  * **피격 리액션 (`play_hit_reaction`):** 반대 방향 넉백(`12~18px`) + 좌우 미세 셰이크(3회) + `modulate` 플래시(일반 흰빛 / 치명타 붉은빛).
  * **주사위 판정 펀치:** 굴림 결과가 나온 순간 HUD 주사위/결과 배지를 `1.25 → 1.0`으로 튀기고, 피해량 숫자(`-18` 등)를 위로 `24px` 띄우며 페이드아웃.
  * **소음 경고 펄스:** 소음 임계치 근접 시 말 주변 링이 붉은/황동빛으로 2회 맥동(`sfx_noise_alert.ogg` 재생 타이밍과 일치).
  * **치명타/처치 히트스톱:** `Engine.time_scale`을 건드리지 않고 해당 전투 연출 코루틴만 `0.04~0.06s` 일시 정지 후 재개해 HUD 입력·타이머 꼬임 방지.
* **수용 기준:** `hex_grid.gd` / `dice_combat.gd`의 논리 판정을 건드리지 않고 시각 레이어에만 반영되며, 기존 스모크 4종 회귀 없음.

### \[V2-15\] 세이브 로드 시 현재 캐릭터 타일 카메라 포커스

* **대상:** `godot/scripts/ui/hex_map_view.gd`, `godot/scripts/ui/survival_hud.gd` (`_restore_saved_coord_to_map`, line 1988 / `trigger_load`, line 2048)
* **현재:** 좌표만 복원하고 `center_on_player()`를 호출하지 않음.
* **상세 요구사항:**
  * 세이브(`save_mvp.json`) 로드 완료 시 첫날 시작 타일이 아니라 현재 저장된 플레이어 좌표(`player_coord`)를 바라보도록 뷰/카메라 즉시 동기화.
  * **이동 연출 분리:** 로드 직후에는 `V2-12` 포물선 트윈 등을 돌리지 않고 즉시 포커스해 화면 흔들림 방지.
  * **예외·폴백:** `player_coord`가 맵 범위를 벗어나거나 유효하지 않으면 기존 기본 좌표로 폴백, 로드 이후에는 자유 드래그 패닝(`_pan_offset`) 유지.
* **수용 기준:** `smoke_save_load.gd`에서 로드 후 포커스 좌표가 저장된 `player_coord`와 일치하며, 기존 스모크 4종 회귀 없음.

### \[멀티 엔딩\] 엔딩 5종 조건·분기 구현

* **근거:** `GDD.md` §6
* **현재:** 범용 승리 함수(`trigger_ending_victory`)만 있고 테스트에서만 호출됨.
* **상세 항목:** 군인 구출 / 생존자 팀 합류 / 백신 개발(숨겨진 실험) / 헐크화 / 스트레스 2단계 하락(극단적 선택).

### \[아카이브 콘텐츠\] 악기 연주 · 배탈 확률 · 사냥/발자국

* **근거:** `GDD.md` §2 · `Bealone 개선 방안` 아카이브
* **현재:** 코드 및 `items.json` 등록 없음 (하모니카는 카드 이미지만 존재).
* **상세 항목:** 사치품(초콜릿) 및 악기 연주(내구도 소모 + AP 소모로 스트레스 감소), 날것 섭취 시 배탈/체력 감소 확률, 사냥/발자국 추적.

### \[사운드\] BGM 4종 · SFX 14종 추가 및 오디오 버스 연동

* **저장 경로(예정):** `godot/assets/audio/bgm/`, `godot/assets/audio/sfx/` (`.ogg` 권장, BGM `Loop On`, 오디오 버스 `BGM`/`SFX` 분리)
* **현재:** `godot/assets/audio/` 폴더 및 재생 코드 전무.
* **우선 적용 권장:** BGM 2종(`title`, `day_explore`) + 핵심 SFX 5종(`ui_click`, `move_grass`, `dice_roll`, `card_draw`, `noise_alert`).

| 구분 | 파일명 | 재생 상황 | 길이 / 루프 | 생성 키워드 (Suno / ElevenLabs 등) |
| --- | --- | --- | --- | --- |
| **BGM** | `bgm_title.ogg` | 메인화면 / 타이틀 | 1:30\~2:00 (루프) | cozy tabletop board game theme, acoustic guitar, soft cello, warm campfire ambience, gentle mystery, instrumental |
| **BGM** | `bgm_day_explore.ogg` | 낮 헥스 맵 이동·채집 | 2:00\~3:00 (루프) | calm wilderness exploration music, fingerstyle guitar, light woodwinds, subtle woodland breeze, hopeful survival, instrumental |
| **BGM** | `bgm_night_camp.ogg` | 밤 / 수면 / 모닥불 대기 | 1:30\~2:00 (루프) | quiet night forest ambience music, soft piano, distant crickets, warm hearth crackle, mild tension, instrumental |
| **BGM** | `bgm_combat_tension.ogg` | 감염자(좀비)·약탈자 전투 | 1:00\~1:30 (루프) | tense tabletop board game combat, low percussion, pizzicato strings, urgent heartbeat pulse, non-metal, instrumental |
| **SFX** | `sfx_ui_click.ogg` | 버튼 클릭, 탭 전환 | 단발 | soft wooden board game button click, parchment tap |
| **SFX** | `sfx_ui_popup_open.ogg` | 팝업/배낭/패널 열기 | 단발 | crisp paper scroll open, light parchment slide |
| **SFX** | `sfx_ui_popup_close.ogg` | X 닫기, 팝업 닫기 | 단발 | soft paper close, gentle thud |
| **SFX** | `sfx_move_grass.ogg` | 평지·숲 타일 이동 | 단발 | footsteps on dry grass and leaves, single step |
| **SFX** | `sfx_move_road.ogg` | 도로 타일 이동 (`V2-10`) | 단발 | footsteps on gravel dirt road, crisp step |
| **SFX** | `sfx_card_draw.ogg` | 아이템/이벤트 카드 획득 | 단발 | cardboard playing card flip and slide |
| **SFX** | `sfx_card_use.ogg` | 카드 사용 / 소비 / 말 착지 | 단발 | soft paper rustle, wooden token placement |
| **SFX** | `sfx_dice_roll.ogg` | 전투·독립 판정 주사위 굴림 | 단발 | wooden dice rolling on wood table, short rattle |
| **SFX** | `sfx_forage.ogg` | 타일 채집 / 수색 실행 | 단발 | rustling bushes, rummaging fabric bag |
| **SFX** | `sfx_craft_ok.ogg` | 조합/분해 성공 | 단발 | wooden click, light tool clink, crafting chime |
| **SFX** | `sfx_campfire_ignite.ogg` | 모닥불 점화 / 장작 추가 | 단발 | match strike, campfire whoosh ignite |
| **SFX** | `sfx_noise_alert.ogg` | 소음 임계치 도달 경고 | 단발 | low tense wooden knock, distant twig snap alert |
| **SFX** | `sfx_hit_light.ogg` | 전투 타격 / 피격 | 단발 | dull thud impact, melee hit, board game style |
| **SFX** | `sfx_ending_safe.ogg` | 목표 일수 달성(귀환/정착) | 단발 | warm acoustic chord fanfare, peaceful victory chime |

---

## 3. 일부 구현 항목 (`2) 일부 구현` — 상세 보완 명세)

### \[V2-01\] 타일 선택 정보창 좌측 표시

* **대상:** `survival_hud.gd:4784` `update_tile_info`, `2389` `_apply_style_b_board_visibility`
* **현재:** 패널과 내용은 구현됐으나 기본 숨김이며, 타일을 선택해도 자동으로 열리지 않음.
* **보완:** 타일 선택 시 해당 타일의 지형/속성, 유닛, 건물(POI) 정보창이 좌측에 즉시 표시·갱신되도록 연결(`V2-09` 확대 포함).

### \[V2-02\] 적 예상 이동 경로 턴 단위 제한 표시

* **대상:** `hex_grid.gd:440` `get_enemy_turn_steps`, `711` `get_all_enemy_expected_paths`, `hex_map_view.gd` `get_rendered_enemy_path_specs`
* **현재:** 실제 이동은 유닛별 1\~2칸이나, **화살표는 `steps=2` 고정**이라 1칸 유닛도 2칸으로 표시됨.
* **유닛별 턴당 이동 거리 기준:**
  * `1칸`: 감염된 거구, 장갑 주적자, 좀비, 약탈자
  * `1~2칸(조건부)`: 방랑 약탈꾼 (기본 1칸, 도로·평지 등 조건 충족 시 2칸)
  * `2칸`: 야생 들개, 무리 우두머리
* **표시 및 예외 규칙:** 1칸 유닛은 다음 1칸 마커만 하이라이트, 2칸+ 유닛은 1칸째 중간 마커와 2칸째 최종 도착 마커를 화살표/점선으로 구분. 호수·산 등 불가 타일/점유 칸이 있으면 도달 가능한 칸까지만 잘라 표시.

### \[V2-03\] 모든 다이얼로그 우측 상단 X 닫기 버튼 추가

* **대상:** `survival_hud.gd:3756, 11385`
* **현재:** `✕`는 액션 토스트와 전투 퀵 아이템 창 **2곳뿐**이며 나머지는 하단 버튼으로 닫음.
* **보완:** 모든 팝업/다이얼로그 우측 상단에 작은 `X` 버튼 추가 *(게임오버/강제 이벤트 모달 등 입력 잠금 규칙과 충돌 방지)*.

### \[V2-06\] 액션 팝업 우측 고정 및 토글 유지

* **대상:** `survival_hud.gd:6183` `toggle_action_toast`, `6212` `_on_forage_pressed`, `2682~`
* **현재:** 토글과 `✕`는 있으나 위치가 **하단 중앙**이고, 행동 4종 실행 후 모두 **자동으로 닫힘**.
* **보완:** 우측 고정 위치로 이동하고, 액션 실행 후에도 열린 상태를 유지(액션 버튼 재클릭 또는 `X` 버튼으로만 닫기).

### \[V2-08\] 상단 HUD 생존 게이지 강조 및 버프 배지 축소

* **대상:** `survival_hud.gd:3048` `_build_active_effects_tab`
* **현재:** 상단 리본에 큰 글자 수치와 작은 버프 칩은 있으나 **게이지(막대)가 없음**.
* **보완:** `ACTIVE EFFECTS`를 콤팩트한 배지로 축소하고, 확보된 공간에 \*\*HP · 허기(Food) · 갈증(Water) · 스트레스(Stress)\*\*를 가로형 진행 게이지 바 + 명확한 수치 오버레이 + 상태별 색상으로 확대 배치(좌측 `DAY · 날씨/온도 · 소음` 통합 유지).

### \[V2-10\] 도로 타일 기능 연결 (이동 보정 · 조우/소음 · 정보 표시)

* **대상:** `hex_grid.gd:216` `get_move_cost`, `set_tile_road`, `foraging_system.gd`, `hex_map_view.gd`, `survival_hud.gd`
* **현재:** 생성·저장·렌더링만 됨. 이동 AP, 소음·조우, 정보창 어디에도 쓰이지 않음.
* **보완 명세:**
  * **이동 보정:** 도로 연결 타일은 이동 AP 비용 할인(예: 1 AP 고정 또는 연속 구간 보너스), `V2-02` 방랑 약탈꾼 등 조건부 고속 유닛의 이동 판정 조건으로 활용.
  * **조우·소음 리스크:** 노출도 증가에 따른 소음 누적 또는 약탈자·추적자 인카운터 보정(`+`) 적용.
  * **정보 표시:** 좌측 `SELECTED TILE INFO` 패널에 도로 연결 여부와 적용 보정 요약 1줄 표시.
  * *(확장 후보)* 폐차량·검문소·이정표 등 도로 전용 이벤트/파밍 풀 및 인접 도로 1칸 정찰 보너스.

### \[V2-11\] 리브랜딩(WildCamp) 및 3단 난이도 · 기본 엔딩

* **대상:** `survival_hud.gd:6453~6640`, `game_state.gd:913`, 타이틀/로고 에셋(`WildCamp_Title_Logo_Silhouette.png`)
* **현재:** 메인화면 5개 버튼만 구현됨. `WildCamp` 명칭·로고·난이도 없음. 엔딩 함수는 테스트만 호출.
* **3단 난이도 프리셋 수치표 (`game_state.gd` 연동 기준):**

| 항목 | 쉬움 (캐주얼) | 보통 (표준 · 기준선) | 하드코어 |
| --- | --- | --- | --- |
| 일일 최대 AP | 5 | 4 | 4 |
| AP 1당 허기·갈증 감소 배율 | 0.6x | 1.0x | 1.4x |
| 외기 하강 속도 (체온 압박) | 0.7x | 1.0x | 1.5x |
| 소음 인카운터 임계치 | 120% (둔감) | 100% (기준) | 75% (민감) |
| 전투 진입 시 AP 0 패널티 | HP -10 | HP -20 | HP -30 |
| 적 위협도 / 조우 밀도 배율 | 0.7x | 1.0x | 1.3x |
| 목표 생존 일수 (기본 엔딩) | 70일 | 100일 | 140일 |
| 저장 방식 | 일반 (수면/수동) | 일반 (수면/수동) | 일반 *(추후 철인 토글)* |

* **메인화면 & 플로우:** `NEW GAME` → 난이도 선택 팝업(기본 보통, 오토세이브 존재 시 덮어쓰기 확인) → Day 1 진입 / `CONTINUE` (`save_mvp.json` 존재 시 활성) / `RECORDS` / `SETTINGS` / `QUIT`. 구버전 세이브에 `difficulty` 키 없을 시 `"normal"` 폴백. 기본 엔딩 문구: `무사 귀환 / 캠프 정착`.

### \[V2-14\] 타일 위 이벤트 마커 표시 및 선택형 인카운터 10종 확장

* **대상:** `hex_grid.gd`, `foraging_system.gd:1830` `roll_map_event_offer`, `hex_map_view.gd:1305` `_draw_tile_markers`, `survival_hud.gd`
* **현재:** `!` 마커는 있으나 실제 이벤트 발생은 마커와 무관한 확률임. 이벤트는 3종뿐.
* **확장 이벤트 풀 (10종, 각 안전/리스크 2지선다):**
  * 기존 3종: `cache`(보급품 캐시), `trap`(소음 함정), `radio_clue`(무전 단서)
  * 신규 7종: `abandoned_car`(방치 차량), `checkpoint`(검문소 잔해), `hunting_trail`(동물 흔적), `shrine_camp`(야영지 흔적), `well_spring`(오래된 우물/샘), `signal_flare`(조명탄 상자), `quarantine_crate`(구호품 낙하)
* **마커 표현 & 직렬화:** Fog 미발견은 숨김/`?`, 활성 이벤트는 강조 배지, 소진(`consumed = true`) 시 반투명/잔해 표시. `event_id`, `event_consumed`, `event_threat`를 `save_mvp.json`에 구버전 폴백과 함께 직렬화.

### \[V2-16\] 신규 타일 4종 확장 및 강·도로 끊김·삼각형 엉킴 개선

* **대상:** `hex_grid.gd:75~80` `TERRAIN_TABLE`, `hex_map_view.gd:1132` `_draw_edge_seam_connectors`
* **현재:** 강·도로 이음새 보강만 있고 신규 지형 4종은 없음.
* **신규 타일 4종:**
  * `marsh` (습지/늪): 이동 AP 2\~3, 시야 소폭 감소, 은폐·약초/식수 보너스·소음 감소
  * `ruins` (폐허/초소): 이동 AP 1\~2, 엄폐 보너스, 도시보다 가벼운 파밍 거점
  * `farmland` (농지/과수원): 이동 AP 1, 시야 넓음, 식량·씨앗 수급 특화(은신·야간 방어 불리)
  * `cliff` (절벽/협곡): 통행 불가, 인접 시야 보너스, 길목/초크포인트 형성
* **생성/렌더링 개선:** 강은 랜덤 워크/스플라인(5\~15칸+), 도로는 주요 POI 간 연결선(MST·A\* 간선)으로 생성. `road_hub`는 연결 방향이 3방향 이상일 때만 중앙 매듭으로 사용(1\~2방향은 끝단/직선/곡선).

### \[V2-17\] 소음 이벤트 이미지 패널 및 주변 타일 적 접근 스폰

* **대상:** `hex_grid.gd:569`, `foraging_system.gd:932` `roll_loud_noise_event`, `survival_hud.gd`
* **현재:** 소음 임계 도달 시 자동 전투가 열리고, 소음 6 이상이면 턴 종료 스폰 상한이 1 늘어날 뿐임.
* **보완 명세 (3단계 루프):**
  1. **소음 누적 & 확률 판정:** 임계치 도달 시 즉시 전투 직행 대신 낮은 확률(`15~30%`, 난이도·일차 보정)로 `NOISE_EVENT` 발동. 종료 후 부분 감쇠(`-35~-50%`).
  2. **우측 이미지 이벤트 패널:** 상단 16:9 비네트 일러스트(소음 파동·그림자) + 제목/설명(i18n 키) + 2지선다 버튼(예: 불 끄고 숨기 / 방어 태세·대기).
  3. **주변 타일 접근 스폰:** 소음 발생 좌표(`source_coord`) 반경 2\~3헥스 밖의 통행 가능·비시야 타일에 적 배치 및 방향 힌트/물결 링 마커 표시. 선택 결과에 따라 1헥스 접근 또는 동일 헥스 진입 시 `DiceCombat` 진입.

### 기타 일부 구현 항목 보완 요약

* **`STAT-03` 독립 판정:** `MAP_EVENTS`에 `check_type` 추가 및 `trigger_skill_check` 실제 플레이 연결.
* **`UI-01` / `UI-04` / `UI-06`:** 시안 B에서 숨겨진 좌측/좌하단 패널 표시 정리 및 막대 색 임계치(`50/25%` vs GDD `60/30%`) 통일.
* **패닝/로그:** `[내 위치]` 버튼 노출 정리, 드래그 패닝 30칸 제한 검토, 최근 로그 줄 수(4줄 기본 숨김) 정리.
* **동굴·모닥불:** `cave`(동굴) 맵 생성 및 체온/은폐 효과 연결(모닥불 `+1.5℃`는 동작).
* **장비·유물 슬롯:** 보조 슬롯 추가, 방한복 체온 보정 연결, 유물 획득 경로 추가.
* **시안 B 스타일 리뉴얼:**
  * 우드 프레임 색: 현재 `#8C613B`/`#9A6B45` → 지정 범위 `#C89E68 ~ #A87C4C`
  * 동일 타일 다중 말 배치 오프셋 정렬 (현재 타일당 엔티티 1개)
  * 말 베이스 링 색 기준: 플레이어 골드(`#D4AF37`), 좀비 보라(`#7E57C2`), 늑대인간 주황(`#D84315`), 괴물 청록(`#00897B`) — *현재 적 링은 위협도 기준(초록/주황/빨강)이며 늑대인간/괴물 종 없음*
  * **표본 7개(링 4, 말 2, 집 1) 우하단 반투명 `✦` 워터마크 제거**
* **에셋 정리:** `city`/`lake` 지형 및 `windmill` 미니어처 활용 여부 결정, 임시 스크립트(`scripts/tests/split_*.gd` 3개, `assets/overlays/split_overlays.py`) 정리.

---

## 4. 확인·결정 필요 사항 (개발 착수 전 선택)

| 주제 | 충돌 / 불확실 내용 | 결정할 방향 |
| --- | --- | --- |
| **V2-04 (아이콘 크기)** | 하단 22px, 전투 26px — 목표 px 기준 없음 | 원하는 목표 크기(px) 확정 |
| **하단 버튼·레이아웃** | GDD §7\~§10(하단 3칸 등) vs `V2-05`(`MENU/BAG/END TURN/ACTION`) vs 코드(`MENU/ACTION/BAG/END TURN`) | 시안 B(`V2-05`)로 통일 여부 |
| **이벤트 창 UX** | 강제 중앙 모달(GDD §6) vs X 닫기·토글 우측 패널(`V2-07`) | 어느 쪽을 정본으로 할지 |
| **숲 은엄폐 (`B-05`)** | 이동 2 AP·시야 -1 패널티를 유지할지 제거할지 | 패널티 유지/제거 결정 |
| **지형 이동력** | 언덕(AP 1 vs 2, 시야 3 vs 없음), 산·강(이동 가능 vs 불가) | 현재 코드 기준 유지 여부 |
| **실기기·육안 확인** | `UI-02` 모바일 가독성/터치, 강·도로 이음새 품질(`V2-16`), `docs/ui_refs/` 시안 대조 | F5/모바일 실기 확인 필요 |
| **저장소/게임명 표기** | `BeAlone` vs `WildCamp` / `E:\` vs `C:\` | 문서 내 표기 통일 |
| **경고/번역 정리** | 스크립트 UID 2개 유효하지 않음 경고, HUD 하드코딩 문자열 i18n 치환 | 리팩토링 시 일괄 정리 |