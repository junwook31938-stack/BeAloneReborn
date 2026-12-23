# BeAloneReborn (WildCamp) 개발 필요건 목록 v2 — Claude 연속 실행 기준서

- **기준일 / 브랜치 / 커밋:** `2026-12-23` / `feat/core-fixes-hud-batch1-3` / `8b2bc96` (배치 1~8 적용 이후 2차 개선 요구사항 통합본)
- **문서 목적:** Claude가 사용자에게 중간 확인을 묻지 않고 **Batch A → Batch B → Batch C → Batch D → Batch E → Batch F → Batch G(프롬프트 문서 생성)** 순서로 멈추지 않고 연속 개발할 수 있도록 정리한 최종 실행 명세서입니다.

---

## 0. Claude 연속 실행 지침 (필수 준수)

1. **중단 없는 연속 실행:** 각 Batch를 완료할 때마다 멈춰서 묻지 말고, 헤드리스 스모크 4종 통과를 확인한 뒤 즉시 다음 Batch로 넘어간다.
2. **불변 제약 (모든 Batch 공통):**
   - `.tscn` 파일 수정 금지 (모든 UI는 `survival_hud.gd` 등에서 코드로 동적 생성)
   - `godot/.godot/`, 레거시 폴더(`BeAlone2170318`, `생존게임 컨셉2017`) 수정 금지
   - `user://save_mvp.json` 구버전 세이브 하위 호환성 및 40장 카드 제한 유지
   - `git push` 및 `main` 병합은 자동 실행하지 않음 (로컬 커밋은 Batch 단위 `feat(...)` 또는 `fix(...)`로 정리 가능)
3. **배치별 필수 검증 (헤드리스 스모크 4종):**
   - `godot/scripts/tests/smoke_hex_grid.gd`
   - `godot/scripts/tests/smoke_foraging.gd`
   - `godot/scripts/tests/smoke_dice_combat.gd`
   - `godot/scripts/tests/smoke_save_load.gd`
   - 각 배치에서 추가된 핵심 규칙은 기존 스모크 테스트에 최소 회귀 단언(assert)을 함께 추가한다.
4. **선행 Git 참고:** 현재 배치 2~8 커밋 7개가 로컬 미 push 상태이며 `main`보다 19커밋 앞서 있다. 기존 작업 이력을 유지한 채 이어서 작업한다.

---

## 1. 확정 결정 사항 요약 (2026-12-23 확정)

| # | 항목 | 확정 내용 |
| :-: | :--- | :--- |
| 1 | `cloth`/`scrap_cloth`, `medkit`/`med_kit` | **통합 확정** (`cloth`, `medkit` 정본 통일 + 구버전 세이브 자동 치환 폴백) |
| 2 | 화면 갱신 최적화 (120~145ms) | 현재 테스트 결과 양호하여 **이번 우선 작업에서 보류** |
| 3 | 정식 앱 ID | 표시명 `WildCamp`, Android 패키지 ID `com.wildcamp.game01` 고정 |
| 4 | 적 출현량 & 숲 추적 AI | **출현량 상향** + 플레이어가 숲에 진입하는 것을 **목격한 적은 숲 타일까지 추적** 후 미발견 시 포기 |
| 5 | 이벤트 판정 방식 (`STAT-03`) | **발더스 게이트 스타일** — 6대 스탯 + 관련 아이템 보정 + 주사위 vs 목표 난이도(DC) |
| 6 | 멀티 엔딩 | **군인 구출 / 생존자 팀 합류 / 연구소 발견 후 백신 개발 / 헐크화 / 목표 생존 기간 달성** (+ 기존 극단적 선택) |
| 7 | 미사용 지형·오브젝트 | **`city`, `lake`, `windmill`, `cave` 모두 맵 및 게임플레이에 활용** |
| 8 | 퀵 아이콘 미구현 아이템 3종 | **`signal_flare`(조명탄), `syringe`(주사기), `grappling_hook`(갈고리 밧줄) 실제 아이템·효과·레시피 추가** |
| 9 | 5번 턴 종료 확인 팝업 조작성 | **시안 이미지를 먼저 생성·확인한 뒤 최종 조작성 방안 판단** (Batch G에서 시안 프롬프트 작성, 코드 변경은 이미지 확정 후 진행) |

---

## 2. 연속 개발 배치 (Batch A ~ Batch F)

### [Batch A] 긴급 버그 수정 · 아이템 ID 통합 · 정식 앱 ID 확정

- **A-1. 다이얼로그 오픈 시 뒤쪽 맵 터치 관통 버그 수정 (최우선)**
  - **현상:** 가방을 연 상태로 아이템을 더블클릭하면 아이템이 사용되면서 뒤쪽 게임 맵 타일도 선택/이동됨.
  - **대상:** `godot/scripts/ui/survival_hud.gd`, `godot/scripts/ui/hex_map_view.gd`
  - **구현:**
    - `survival_hud.gd`: 모든 다이얼로그(가방·메뉴·저장/로드·설정·적 도감·전리품·수면·확인창) 오픈 시 배경 딤(`Control.MOUSE_FILTER_STOP`) 적용 및 `hex_map_view.set_interaction_locked(true)` 호출 일원화. 다이얼로그가 모두 닫힐 때만 `false` 해제.
    - `hex_map_view.gd`: `handle_tile_tap` 및 포인터/드래그 입력 진입부에서 모달 잠금 시 타일 선택·이동·드래그 완전 차단(`_unhandled_input` 기준 분리 확인).
- **A-2. 아이템 ID 통합 (`cloth`, `medkit`)**
  - **대상:** `godot/data/items.json`, `godot/data/recipes.json`, `godot/scripts/core/foraging_system.gd`, `godot/scripts/core/game_state.gd`, `godot/locale/items.csv`
  - **구현:**
    - `scrap_cloth` → `cloth`, `med_kit` → `medkit`으로 정본 ID 통일(이벤트·방한복 분해 천으로 텐트 제작 가능하게 수정).
    - `game_state.gd` 로드 시 구버전 세이브의 `scrap_cloth`, `med_kit` 자동 치환 폴백 추가.
- **A-3. 정식 앱 ID 고정**
  - **대상:** `godot/project.godot`, `godot/export_presets.cfg`
  - **구현:** 앱 표시명 `WildCamp`, Android 패키지 ID `com.wildcamp.game01` 고정.

---

### [Batch B] 개발자(디버그) 모드 · 밸런스 조정 · HUD/조작성 개선

- **B-1. 개발자(디버그) 모드 추가**
  - **대상:** `godot/scripts/core/game_state.gd`, `godot/scripts/ui/survival_hud.gd`, `godot/scripts/ui/hex_map_view.gd`
  - **구현:**
    - 타일 위 위험도 색 점 표시는 일반 플레이에서 숨기고, **개발자 모드 ON일 때만 표시**되도록 분리.
    - 메뉴/설정에 개발자 모드 토글 추가.
    - 개발자 모드 ON 시 **밸런스 조절 패널** 오픈 가능: 수면 후 허기/갈증 소모량, 일차별 적 스폰 상한 등 핵심 수치를 런타임에서 즉시 조절·테스트 가능하게 구현.
- **B-2. 수면 후 허기·갈증 소모량 상향**
  - **대상:** `godot/scripts/core/game_state.gd`
  - **구현:** 기존 수면 소모량(허기 `-2`, 갈증 `-3`)을 체감되도록 상향(기본값 예: 허기 `-8`, 갈증 `-10`, 개발자 모드에서 런타임 조정 가능).
- **B-3. 체온 스탯 우측 생존 스탯 바로 이동 & 기온 연동**
  - **대상:** `godot/scripts/ui/survival_hud.gd`, `godot/scripts/core/game_state.gd`
  - **구현:**
    - 좌상단 텍스트로 표시되던 체온을 우측 상단 생존 스탯 바(체력·허기·갈증·정신력·감염)와 동일한 **아이콘 + 수치 고정 칸**으로 이동.
    - 외기 온도(`outdoor_temp`)에 따라 체온 수치가 턴/수면 단위로 변동되도록 연동(방한복·모닥불·동굴 보정 반영).
- **B-4. `END TURN` 조작 개선 — 방안 A + C 동시 구현**
  - **대상:** `godot/scripts/ui/survival_hud.gd`
  - **구현:**
    - **방안 A:** 하단 바를 `MENU / BAG / ACTION` 3버튼으로 단순화(터치 영역 확대)하고, 우측 상단 `AP` 배지를 눌러 조기 턴 종료 가능하게 연결.
    - **방안 C:** `AP == 0`이 되는 순간 우측 상단 `0/4 AP` 배지 강조와 함께 우측 하단(`ACTION` 버튼 위)에 원형 **`다음 날로`** 플로팅 버튼 표시.
    - *(참고: 잔여 AP 확인 팝업 자체의 UI/조작성 변경은 Batch G 시안 이미지 확인 후 별도 확정)*
- **B-5. 가방 우측 아이템 설명 단순화**
  - **대상:** `godot/scripts/ui/survival_hud.gd`
  - **구현:** 좌측 상태창에서 스탯 변동 미리보기를 확인하므로, 우측 아이템 상세란의 중복 수치 표기(`효과: ...`, `사용 후: ...`) 제거.
- **B-6. 좌측 타일 정보 적 아이콘화 + 적 아이콘 클릭 시 적 도감 연결**
  - **대상:** `godot/scripts/ui/survival_hud.gd`
  - **구현:**
    - 좌측 타일 정보창 하단의 단독 `적 도감` 버튼 제거.
    - 타일 위 적을 아이콘으로 **최대 4개까지 가로 나열** 표시하고, **5체 이상이면 4개 아이콘 + `+N` 배지**로 축약.
    - **적 아이콘(또는 `+N` 배지 영역) 클릭/탭 시 적 도감(`Enemy Intel`) 팝업이 열리도록 연결.**

---

### [Batch C] 적 출현량 확대 · 숲 목격 추적 AI · 강 타일 전략적 도하

- **C-1. 적 출현량 확대**
  - **대상:** `godot/scripts/core/hex_grid.gd`
  - **구현:** 일차별 적 상한(기존 2~5체)을 상향(기본 4~8체 + 난이도 배율 연동, 개발자 모드 조절 연동)하고 이동 중·배회 스폰 확률 보강.
- **C-2. 숲 진입 목격 추적 AI**
  - **대상:** `godot/scripts/core/hex_grid.gd`, `godot/scripts/ui/hex_map_view.gd`
  - **구현:**
    - 적이 플레이어를 이미 포착한 상태에서 플레이어가 숲 타일로 이동하면, 해당 적에게 `last_seen_coord`(진입한 숲 좌표)를 기록.
    - 적은 `last_seen_coord`인 숲 타일까지 추적 이동하고, 도착 시 플레이어가 이미 이탈했거나 시야 밖이면 추적 종료(숲 은엄폐의 전략성 유지).
    - 적 예상 이동 경로(`V2-02`) 화살표 표시도 동일 로직으로 동기화.
- **C-3. 강 타일 전략적 도하 기능**
  - **대상:** `godot/scripts/core/hex_grid.gd`, `godot/scripts/core/foraging_system.gd`, `godot/data/recipes.json`, `godot/scripts/ui/survival_hud.gd`
  - **구현:**
    - 기존 통행 불가(`impassable`)인 강 타일을 조합 아이템(임시 뗏목/나무다리 또는 `grappling_hook`) 보유·사용 시 AP를 소모해 건널 수 있는 전략적 도하 기능 추가.
    - 좌측 타일 정보창과 액션 패널에 도하 가능 조건 및 비용 표시.

---

### [Batch D] 발더스 게이트식 이벤트 스탯·주사위 판정 확대 (`STAT-03`)

- **D-1. 10종 맵 이벤트 판정 전면 확장**
  - **대상:** `godot/scripts/core/foraging_system.gd`
  - **구현:**
    - 기존 검문소·동물 흔적(민첩) 외 나머지 이벤트에도 `check_stat`(근력/민첩/조사/의술/손재주/정신력), 관련 아이템 보정(`crowbar`, `knife`, `rope`, `grappling_hook`, `medkit` 등), 목표 난이도(`DC`) 추가.
    - 판정 공식 통일: `주사위 + 스탯 보정 + 아이템 보정 >= DC` → 성공(풀 보상) / 실패(보상 축소·소음·피해·적 스폰) 분기 명확화.
- **D-2. 판정 분해 UI**
  - **대상:** `godot/scripts/ui/survival_hud.gd`
  - **구현:** 이벤트 선택지 버튼에 판정 구성(예: `주사위 + 근력(+2) + 지렛대(+3) / 목표 12`) 표시 및 결과 패널에 주사위+보정 합산 내역 출력.

---

### [Batch E] 미사용 지형·오브젝트 활용 & 퀵 아이콘 미구현 아이템 3종 추가

- **E-1. 미사용 지형·오브젝트 연결**
  - **대상:** `godot/scripts/core/hex_grid.gd`, `godot/scripts/ui/hex_map_view.gd`, `godot/scripts/core/foraging_system.gd`, `godot/locale/items.csv`
  - **구현:**
    - `city`(도시): 3~6칸 클러스터, 고위험(적 밀집)·고보상(의약품·도구·연구소 단서).
    - `lake`(호수): 3~6칸 통행 불가 군집, 강과 연결, 인접 타일 채수 가능(`is_near_river` 확장).
    - `windmill`(풍차 POI): 평지·농지 희귀 배치, 정찰(주변 3~4칸 Fog 공개) + 식량/재료 파밍.
    - `cave`(동굴 POI): 산·언덕 인접 배치, 체온 보호·은폐·야영 거점.
- **E-2. 퀵 아이콘 미구현 아이템 3종 추가**
  - **대상:** `godot/data/items.json`, `godot/data/recipes.json`, `godot/scripts/core/combat_session.gd`, `godot/scripts/core/foraging_system.gd`, `godot/scripts/ui/survival_hud.gd`, `godot/locale/items.csv`
  - **구현:**
    - `signal_flare`(조명탄): 전투 도주율 대폭 상승 / 필드 시야 일시 공개(소음 발생) / 군인 구출 엔딩 신호 아이템.
    - `syringe`(주사기): 전투·필드 즉시 HP·감염 긴급 처치 또는 임시 부스트 / 백신 개발 엔딩 핵심 재료.
    - `grappling_hook`(갈고리 밧줄): 절벽·산·강 우회/도하, 민첩·손재주 판정 보너스(`+2`), 전투 도주 보조.
    - 드롭 테이블, 조합/분해 레시피, 전투 퀵 아이템 칩 실사용(인벤토리 차감 및 효과 발동) 연동.

---

### [Batch F] 멀티 엔딩 5종 + 생존 기간 달성 엔딩 & 유물 특성 확장

- **F-1. 멀티 엔딩 구현**
  - **대상:** `godot/scripts/core/game_state.gd`, `godot/scripts/core/hex_grid.gd`, `godot/scripts/core/foraging_system.gd`, `godot/scripts/ui/survival_hud.gd`
  - **구현:**
    - `ending_progress` 상태 저장 및 `save_mvp.json` 구버전 폴백 유지.
    - 엔딩 5종 + 기본 생존:
      1. **목표 생존 기간 달성:** 난이도별 목표 일수(70/100/140일) 생존.
      2. **군인 구출:** `radio_clue` 단서 확보 → `signal_flare`(조명탄) 신호 발송 → 지정 대피 타일 도달.
      3. **생존자 팀 합류:** 생존자 조우 이벤트에서 협력 신뢰도 누적 달성.
      4. **연구소 발견 후 백신 개발:** 도시/폐허 단서로 `lab` POI 공개 → 방문 후 재료(항생제·주사기 등) + 의술/조사 판정 성공.
      5. **헐크화:** 고감염 상태 + 변이 이벤트 생존 조건 충족.
    - 엔딩별 결과 패널 및 `RECORDS` 화면 엔딩 기록 추가.
- **F-2. 유물 특성 확장**
  - **대상:** `godot/scripts/core/game_state.gd`, `godot/scripts/core/foraging_system.gd`, `godot/scripts/ui/survival_hud.gd`
  - **구현:** 패시브 유물 풀(8~10종: 낡은 등산 배낭, 구리 수통, 비상 성냥갑, 황동 나침반, 다용도 열쇠뭉치, 군용 인식표, 두꺼운 양모 목도리, 낡은 회중시계, 구급대원 배지 등) 효과 구현 및 `RELIQUARY` 탭 연동.

---

## 3. [Batch G] UI 시안 · 에셋 생성 프롬프트 문서 작성 (Claude → Gemini 워크플로우)

Batch F 완료 후, Claude는 현재 코드/에셋 구조를 점검해 **Gemini 이미지 생성에 바로 복붙할 수 있는 프롬프트 문서(`docs/UI_AND_ASSET_PROMPTS_v2.md`)**를 자동 생성한다. (아래 6묶음 포함)

1. **1번 메뉴·설정 팝업 UI 시안:** 현재 흰색 팝업 → 게임의 네이비·황동·양피지 톤으로 리디자인.
2. **3번 가방·스탯창 UI 시안:** 6대 스탯(`STR~WIL`) 2×3 배지 그리드 확대 강조 + 우측 중복 수치 제거 레이아웃.
3. **4번 수면 요약 창 UI 시안:** 상단 `LOCATION` 제거 + `GAME AUTO-SAVED` 하단 축소 + 시간 경과 환경 변화 경고(기온 하강·적 증가 등) 강조 레이아웃.
4. **5번 턴 종료 확인 팝업 UI 시안 (이미지 확인 후 조작성 최종 판단용):** 네이비·황동·양피지 톤 통일 + 조작성 개선안(우측 하단 카드/액션형 버튼 등) 시안.
5. **2번 신규 타일(폐허·절벽 등) 화풍 통일 재생성:** 기존 `tile_*.png`와 이질감 있는 타일 목록을 코드/에셋에서 확인 후 기존 보드게임 수채화 톤(`#3E2E22` 잉크)으로 재생성 프롬프트 구성.
6. **유물 아이콘 에셋 세트:** Batch F에서 확정된 유물 8~10종 투명 PNG 아이콘 생성 프롬프트 구성.

---

## 4. 기존 잔여 항목 (우선순위 후속 — Batch A~G 이후 진행)

- **사운드 음원 18개 (현재 무음):** 재생 코드·음량 설정 완료. BGM 4곡(`bgm_title`, `bgm_day_explore`, `bgm_night_camp`, `bgm_combat_tension`) + SFX 14종(`godot/assets/audio/bgm/`, `sfx/`) 제작·수급 필요.
- **다국어(i18n) 잔여 정리:** 메뉴·전투·수면 요약·가방 제목 등에 남은 영어 고정 문구 한글/locale 키 치환.
- **`V2-04` 버튼 아이콘 크기:** 전투 버튼(`26px`) 등 세부 크기 기준 최종 통일.
- **아카이브 콘텐츠:** 악기 연주(하모니카), 날것 섭취 배탈 확률, 사냥/발자국 추적.
- **기타 폴리시·위생 정리:** 드래그 30칸 제한 검토, 동일 칸 다중 말 오프셋 정렬, 적 링 색·우드 프레임 색(`#9A6B45` vs `#C89E68~#A87C4C`), 표본 7개 ✦ 워터마크 제거, 임시 분할 스크립트 4개(`scripts/tests/split_*.gd`, `assets/overlays/split_overlays.py`) 정리.