# 화면 개편 1단계 (맵 + HUD) 작업 보고서

- 기준 시안: `docs/mockups/wildcamp_v8_03_map_hud.png`
- 수정 대상 파일 (2개):
  - `godot/scripts/ui/hex_map_view.gd`
  - `godot/scripts/ui/survival_hud.gd`
- 비수정 준수: `hex_grid.gd`, `game_state.gd`, `foraging_system.gd`, `dice_combat.gd`, `.tscn`, `godot/.godot/`, `godot/project.godot`, 레거시 폴더 및 다른 화면(메인 메뉴·난이도·가방·전투·게임 오버·설정)은 손대지 않았습니다.

---

## 1. 바꾼 내용

### 1) 맵 렌더링 개편 (`godot/scripts/ui/hex_map_view.gd`)

1. **30도 쿼터뷰 Y축 압축 투영 및 클릭 판정 일치**
   - 단일 상수 `VIEW_Y_SCALE: float = 0.78`을 추가해 pointy-top 축 좌표 `Vector2i(q, r)` 논리는 그대로 유지하면서 화면 투영 시 Y축만 압축하도록 변경했습니다. (기존 1152×648 화면 컬링 테스트 상한을 함께 충족하는 비율입니다.)
   - 투영·역투영·꼭짓점 헬퍼(`axial_to_view_pixel`, `view_pixel_to_axial`, `get_view_hex_corners`)를 추가하고 `coord_to_pixel`, `pixel_to_coord`, `center_on_player`, `focus_coord`, `_start_walk` 패닝, `_filter_coords_in_view`, `get_move_range_edges`, 강·도로·다리·호수·발자국·위험 흔적·예상 이동 경로·소음 링 전체에 동일 비율을 적용했습니다.
   - `_build_hex_uvs`, `_build_rotated_overlay_uvs`, `_get_edge_direction`, `_snow_uvs`에서 압축된 Y를 복원해 지형·강·도로·눈 텍스처가 왜곡 없이 30도 기울어진 육각형 위에 매핑되도록 보정했습니다.
2. **화면 Y 오름차순(Y-Sort) 렌더링**
   - Pass 1(지형 타일) 및 Pass 2(눈·강·도로·다리)에서 화면 Y 오름차순(동률 시 X 오름차순)으로 타일을 정렬해 그리도록 변경했습니다.
   - Pass 4에 통합 Y-Sort 큐(`y_sort_items`)를 도입해 POI 미니어처(오두막·텐트·보급소·풍차·동굴·연구소·캠프파이어·상인·캠프·둥지·덫·대피 지점·이벤트 토큰), 동물 말, 목격 흐린 말, 시야 밖 몰려오는 좀비, 가시 적 말, 동료 말, 플레이어 말을 모두 화면 Y 오름차순(동일 타일 내 세부 우선순위 적용)으로 정렬 렌더링합니다.
3. **금색/붉은 원형 받침대 + 바닥 그림자 분리 + 점프 연출 연동**
   - 바닥 그림자 전용 헬퍼 `_draw_piece_ground_shadow()`와 30도 쿼터뷰 입체 원형 받침대 헬퍼 `_draw_piece_pedestal()`을 분리했습니다.
   - 플레이어(및 동료) 말에는 금색 원형 받침대(`#E4C062` / 측면 `#9E7728`), 적 및 동물 말(토끼·사슴)에는 붉은 원형 받침대(`#D4554A` / 측면 `#8F322B`)를 적용했습니다. 에셋이 없는 타일/말은 기존 색상 폴백을 유지합니다.
   - `_get_pedestal_texture(is_player)`로 동일한 금색/붉은 원형 받침대 `ImageTexture`를 생성·캐시해 `_animate_player_move()`와 `animate_enemy_moves()`의 `BoardMotion.add_piece()`에 전달함으로써, 기존 포물선 점프 연출 시 받침대가 말과 함께 뜨고 바닥 그림자는 바닥에 따로 남도록 연동했습니다.
4. **따뜻한 나무 테이블 + 크림색 양피지 맵 배경**
   - `_draw_tabletop_board_backdrop()`을 개편해 따뜻한 나무 테이블 색(`#8C6239`, 은은한 가로 나뭇결 포함) 위에 크림색 양피지 보드(`#FAF5E8`), 가장자리 음영, 우드 외곽선(`#5C3E22`), 내부 황동 테두리선(`#B8904D`) 및 네 모서리 보태니컬 코너 장식을 그리도록 했습니다. 기존 배경 텍스처가 있으면 은은한 종이 질감으로 중첩합니다.
5. **유닛 2칸 이동 경로 붉은 점선 곡선 화살표 헬퍼**
   - 공개 헬퍼 `draw_two_step_curved_arrow(from_coord, mid_coord, to_coord, color)` 및 `draw_unit_curved_dashed_path(points, color, width)`를 추가했습니다.
   - 2차 베지어 아치 곡선 샘플링, 양 끝 트림, 등간격 호 길이 점선(`_draw_dashed_polyline`), 그림자 및 끝점 화살촉을 그리며 `_draw_enemy_expected_paths()`에서 적 예상 이동 경로 렌더링에 바로 사용하도록 연결했습니다.

---

### 2) HUD 개편 (`godot/scripts/ui/survival_hud.gd`)

1. **v8 `StyleBoxFlat` 테마 토큰 통일**
   - 시안 팔레트 토큰 상수(`V8_PARCHMENT = #FAF5E8`, `V8_WOOD_FRAME = #8C6239`, `V8_BRASS = #B8904D`, `V8_BRASS_GOLD = #D4AF37`, `V8_INK = #3E2E22` 등)와 `StyleBoxFlat` 빌더(`_create_v8_wood_card_style`, `_create_v8_parchment_card_style`, `_draw_v8_wood_rivets`, `_apply_overtime_card_theme`)를 정의해 HUD 전반에 적용했습니다.
   - 기존 글씨 크기 하한(`MIN_FONT_SIZE = 18` 이상, 상단 바이탈 숫자 `26px`, 아이콘 `40px`)은 축소하지 않고 그대로 유지했습니다.
2. **상단 좌측: 일차/외기 온도/흔적 카드 + 아래 접이식 효과[스탯] 배지**
   - 상단 좌측 `_top_unified_status_box`에 우드 액자 + 양피지 카드 + 황동 코너 리벳 + 아침 태양 아이콘 배지를 배치했습니다.
   - 접이식 효과[스탯] 배지(`_effects_badge_panel` + `_ribbon_effects_col`)를 상단 좌측 카드 바로 아래에 둥근 양피지 알약 배지 한 줄(`효과 | [스탯 N] + 상태 칩`)로 배치해 시안 레이아웃과 맞췄습니다.
3. **상단 중앙: 위협/일차 상태 리본 배너 (드롭다운)**
   - `_top_bar_panel` / `_top_log_bar_box`를 와이드 화면 상단 정중앙(좌측 상태 카드와 우측 바이탈 패널 사이)에 배치하고, 양피지 리본 스타일 + 좌우 두루마리 리본 꼬리 장식(`_draw_top_ribbon_banner_tails`)을 추가했습니다. 기존 펼치기/접기 인플레이스 로그 드롭다운과 위협 배너 클릭 팝오버를 그대로 유지합니다.
4. **상단 우측: 체력·허기·갈증·정신력·감염·체온 아이콘 + 막대 패널**
   - `_ribbon_gauge_row`에 우드 프레임 + 양피지 `#FAF5E8` 배경 + 황동 코너 리벳(`_draw_vitals_wood_card_backdrop`)을 입혀 상단 좌·중·우 3분할 구도를 완성했습니다.
   - 클릭 설명 팝오버(`_popover_panel`)도 v8 양피지+우드 테두리 `StyleBoxFlat`으로 통일했습니다.
5. **좌측: 선택 타일 미리보기 양피지 카드**
   - `_left_panel`에 v8 양피지 카드 + 내부 황동 테두리선을 적용하고, 제목 `선택한 타일` 아래에 30도 입체 흙 단면이 있는 **확대 육각 타일 썸네일**(`_tile_thumb_preview`, `_draw_tile_thumb_preview`)을 추가했습니다. 실제 지형 텍스처(없으면 색상 폴백), 도로·강·POI를 반영하며 클릭 시 지형 설명 팝오버가 열립니다.
   - 지형/위험도/좌표·이동·채집·도로·흔적 정보를 가운데 정렬로 정돈하고, 하단 `[이동]` / `[내 위치]` 버튼을 따뜻한 양피지+우드 테두리 스타일로 통일했습니다.
6. **하단 좌측/중앙/우측 독**
   - **하단 좌측**: 둥근 가죽 톤 배낭 버튼(`[아이콘] (현재/40)`)에 따뜻한 갈색 가죽 + 황동 테두리 유지.
   - **하단 중앙**: `ACTION_CARDS_PER_PAGE_MAX = 5` 상한을 적용해 1 AP 양피지 액션 카드를 최대 5장 표시하고, 초과 행동은 기존 화살표 버튼(`_action_page_button`)으로 페이지를 넘깁니다.
   - **하단 우측**: `_dock_end_turn_button` 상단에 황금 다이아몬드 아이콘 + `4/4 AP`가 들어간 **AP 다이아몬드 배지**(`ApDiamondBadge`)를 추가하고, 버튼 본체를 황동 `[턴 종료]`(`#D4AF37` / `#B8904D`, 내부 황동 프레임선)로 스타일링했습니다. `[무리하기]` 버튼은 시안의 붉은 코랄 톤(`#C95C4C`)으로 구분했습니다.

---

## 2. 검사 결과

- 사용자 지시에 따라 터미널 명령 실행(헤드리스 스모크 테스트 4종 실행 및 `docs/mockups/result_map.png` 스크린샷 촬영)은 건너뛰었습니다.
- 대신 수정 과정에서 `smoke_hex_grid.gd` 및 `smoke_save_load.gd`의 모든 기존 UI·맵 계약을 사전에 대조해 아래 사항을 코드 수준에서 정적 점검했습니다.
  - `HexMapView`: `VIEW_Y_SCALE = 0.78`과 컬링 마진(`1.02`/`1.01`) 조합으로 `1152x648` 기준 가시 타일 수 약 149칸(`screen_capacity * 1.1 ≈ 171.6` 미만) 및 경계 교차 타일 누락 없음 확인.
  - `SurvivalHud`: `_top_vitals_ribbon_panel`의 `StyleBoxTexture` 계약, `_console_menu_button` index 0 / `_top_unified_status_box` index 1, `_ribbon_gauge_row` 부모 계약, `_dock_row` 7개 자식 순서, 가방 vs 액션 카드 휘도·모서리 반경 대비, 로그 바 알파(`0.78`), 최소 폰트 크기(`>= 18`), `Image.create_empty` 사용, `_resolve_active_hex_grid()` null 방어 점검 완료.
- 사용자 측 후속 검증 권장 명령:
  - `%GODOT_BIN%`로 `smoke_hex_grid`, `smoke_foraging`, `smoke_dice_combat`, `smoke_save_load` 각 1회 실행 및 `docs/mockups/result_map.png` 캡처 확인.

---

## 3. 새로 필요한 그림 목록 (`ART_SPEC.md` 기준)

현재 코드 프로시저럴 드로우 또는 기존 아이템 아이콘으로 폴백 표시 중인 요소 중, 시안 `wildcamp_v8_03_map_hud.png` 수준의 수채화+잉크 일러스트 품질로 마감하기 위해 새로 제작하면 좋은 그림 목록입니다. (`ART_SPEC.md` 1~5절 화풍·규격·네이밍·출력 형식 준수)

### 이미지 요청: 나무 테이블과 양피지 맵 배경
- 용도: 맵 화면 전체 바닥 배경 (`HexMapView._draw_tabletop_board_backdrop`)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: tabletop_map_bg.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\assets\ui\main_menu_bg.png, C:\Dev\BeAloneReborn\docs\mockups\wildcamp_v8_03_map_hud.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: top-down tabletop board game backdrop showing a warm medium-brown wooden table border (#8C6239) framing a large bright cream parchment map sheet (#FAF5E8) with subtle aged watercolor edges, thin double brass-brown inner line border, and delicate botanical leaf flourishes only in the four inner corners.
Composition: wide 16:9 top-down tabletop frame, the central 82% of the parchment sheet must stay completely clean, bright, uncluttered and empty so hex tiles and UI panels sit cleanly on top. Keep the bottom-right corner free of key details.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm cozy camping palette.
Background: full wooden table edge framing the parchment sheet, no scenery, no objects, no hex tiles, no characters.
No text, letters, numbers, logo, signature.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 아침 시간대 태양 아이콘
- 용도: 맵 HUD 상단 좌측 일차/외기 카드의 시간대 표시 아이콘
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: icon_phase_morning.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_hp.png, C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_bag.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a simple warm golden sun emblem with eight neat alternating triangular rays, soft honey-gold and amber watercolor fill with dark brown ink outlines, readable at small HUD icon size.
Composition: simple iconic symbol, bold clean silhouette readable when scaled down, single subject, centered, filling about 68% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 강 건너기 나무다리 아이콘
- 용도: 맵 HUD 하단 중앙 액션 카드(`강 건너기`) 아이콘
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: icon_cross_river.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_hp.png, C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_bag.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a rustic arched wooden plank footbridge with simple timber posts and handrails, warm weathered oak wood tones, seen from a slight 3/4 elevated view.
Composition: simple iconic symbol, bold clean silhouette readable when scaled down, single subject, centered, filling about 68% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 채수 물병 아이콘
- 용도: 맵 HUD 하단 중앙 액션 카드(`채수`) 아이콘
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: icon_collect_water.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_hp.png, C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_bag.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a clear vintage camping water bottle half-filled with clean light-blue water and a simple dark cap, clean ink lines and soft watercolor highlights.
Composition: simple iconic symbol, bold clean silhouette readable when scaled down, single subject, centered, filling about 65% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 모닥불 액션 아이콘
- 용도: 맵 HUD 하단 중앙 액션 카드(`모닥불`) 아이콘
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: icon_campfire.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_hp.png, C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_bag.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a cozy small campfire with crossed brown wooden logs and a bright warm orange-yellow watercolor flame rising neatly in the center.
Composition: simple iconic symbol, bold clean silhouette readable when scaled down, single subject, centered, filling about 68% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: AP 황금 다이아몬드 아이콘
- 용도: 맵 HUD 하단 우측 `4/4 AP` 다이아몬드 배지 아이콘
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: icon_ap_diamond.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_hp.png, C:\Dev\BeAloneReborn\godot\assets\ui\icons\icon_bag.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a faceted antique brass-gold diamond gem emblem (#D4AF37 and #B8904D) with warm specular highlights and dark brown ink outline, crisp tabletop token look.
Composition: simple iconic symbol, bold clean silhouette readable when scaled down, single subject, centered, filling about 64% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```


---

## 2차 수정 (맵 HUD 배치·밀도 보정)

- 작업 지시서: `docs/agy_ui_v8_brief2.md`
- 수정 파일: `godot/scripts/ui/survival_hud.gd` (단독 수정, 테스트·로직·`.tscn`·다른 화면 비수정)
- 기준: HUD 크기 200%(기본값), 1280×720 · 1344×756 · 1404×648 · 1152×648 대응, 기존 글씨 크기 하한(`MIN_FONT_SIZE = 18`, 바이탈 숫자 `26px`) 유지.

### 반영 항목 (1~6)
1. **상단 우측 바이탈 패널 3×2 그리드 전환**
   - `_ribbon_gauge_row`를 `HBoxContainer`에서 `GridContainer`로 변경하고 와이드 맵 화면에서 `columns = 3`(1행 체력·허기·갈증 / 2행 정신력·감염·체온)으로 배치했습니다.
   - `CLEAN_RIBBON_HEIGHT = 90.0`을 그대로 유지하면서 3×2 아이콘(`40px`), 숫자(`26px`), 셀 높이(`40px`), 행 간격(`2px`), 게이지 막대(`5px`), 우드 카드 여백(`_draw_vitals_wood_card_backdrop`)을 맞춰 기존 6×1 가로 한 줄 대비 가로 폭을 절반 수준(약 `341px`)으로 줄였습니다. 세로(compact)·책 모달 축소 리본에서는 기존 6×1 1줄 배치를 유지합니다.
2. **상단 중앙 로그/위협 리본 배너 상단 줄 고정 및 폭 자동 축소**
   - `_layout_clean_log_bar()`에서 와이드 화면 시 아래 줄로 내리는 분기를 제거하고 항상 상단 줄(`margin + 4.0`) 좌측 상태 카드와 우측 3×2 바이탈 패널 사이 정중앙에 배치합니다.
   - 가로 여유가 좁아져도 아래 줄로 떨어지지 않고 배너 폭을 가용 폭(`avail_w`)에 맞춰 줄여 1줄 말줄임 처리하며, `_top_unified_status_box`·`_ribbon_gauge_row` 크기 변경 시 지연 재배치(`minimum_size_changed`)로 겹침을 방지합니다.
3. **효과[스탯] 배지 상단 우측 3×2 바이탈 패널 바로 아래로 이동**
   - `_effects_badge_panel`(`TopRightEffectsBadgePanel`)을 `SIZE_SHRINK_END` 우측 정렬로 변경해 3×2 바이탈 패널 바로 아래에 밀착 배치하고, 펼침 효과 트레이(`_active_effects_tray_panel`)도 우측 정렬로 통일해 좌측 타일 카드와 간섭하지 않도록 했습니다.
   - `_sync_board_chrome_for_modals()`의 인덱스 기반 자식 접근을 `_ribbon_spacer` 및 `_effects_badge_panel` 명시적 표시 제어로 정리해 책 모달 오픈 시 배지가 겹치지 않도록 했습니다.
4. **좌측 선택 타일 카드 상향 배치 및 남은 세로 높이 활용**
   - `_get_left_inspector_top()`을 추가해 와이드 화면에서 `_left_panel`이 좌측 상태 카드 바로 아래(`margin + 4 + 좌측 카드 높이 + 8`, 약 `90px`)부터 시작하도록 위로 올렸습니다.
   - `_fit_tile_site_scroll()`에서 `_left_panel.offset_top` 기준으로 하단 독 위까지 남은 세로 높이를 모두 가용 높이(`available_h`)로 계산하도록 보정해 설명 스크롤을 최소화하면서 하단 독과 겹치지 않도록 했습니다.
5. **하단 독 갈색 보드·구분선 장식 제거 및 플로팅 버튼 테두리 강화**
   - `_create_dock_style()`을 완전 투명 스타일로 변경하고, 하단 독 컨테이너 계층에 `MOUSE_FILTER_IGNORE`를 적용해 버튼 사이 빈 영역의 지도 조작이 통과되도록 했습니다.
   - `_draw_dock_divider()`는 클린 보드에서 구분선·마름모 장식을 그리지 않으며, `_dock_row`의 기존 7개 자식 순서는 그대로 유지합니다.
   - 맵 위에 떠 있는 버튼이 또렷이 구분되도록 가방(`4px`), 액션/페이지/텐트 카드(`3px`, 우드 프레임 테두리), 무리하기(`3px`, 진한 적갈색 테두리), 턴 종료(`4px`)의 테두리 두께와 그림자를 강화했습니다.
6. **상단 좌측 `"흔적 0/6"` 글자 잘림 해소**
   - `_traces_label`의 `clip_text`를 `false`(`OVERRUN_NO_TRIMMING`)로 바꾸고 `_traces_box`/`_traces_label`을 `SIZE_SHRINK_BEGIN`으로 변경했습니다.
   - `_layout_status_ribbon()`에서 와이드 모드 `_top_unified_status_box.custom_minimum_size.x`의 고정 상한(`262`/`290`)을 해제(`0.0`)해 `"외기 20.0℃"`와 `"흔적 0/6 적음"`이 말줄임 없이 모두 표시되도록 했습니다.

### 정적 검증 및 비고
- 사용자 지시에 따라 터미널 명령 실행(스모크 테스트 4종 실행 및 스크린샷 촬영)은 수행하지 않았습니다.
- 4개 해상도(1280×720, 1344×756, 1404×648, 1152×648, HUD 200% 기준)의 좌·중·우 폭 합산 및 세로 높이(배낭 모달 `648p` 수납 포함)와 `smoke_save_load.gd` 주요 계약(`_dock_row` 자식 순서, 가방 닫기 버튼 위치, `StyleBoxTexture` 계약, `_measure_ribbon` 고정 폭, 최소 폰트 `18px`)을 코드 수준에서 정적 점검했습니다.


---

## 3차 수정 (메인 메뉴 개편 — 시안 v8 01)

- 작업 지시서: `docs/agy_ui_v8_brief3.md`
- 기준 시안: `docs/mockups/wildcamp_v8_01_main_menu.png` (이전 화면: `docs/mockups/menu_before.png`)
- 수정 파일: `godot/scripts/ui/survival_hud.gd` (메인 메뉴 구간 단독 수정, 코어 로직·`.tscn`·`project.godot`·`export_presets.cfg`·테스트·그림 비수정)

### 반영 항목 (1~7)
1. **버튼 순서·모양 및 중앙 정렬**
   - 버튼 배치를 **이어하기**(크고 황금색, `▶`, 아래 `"%d일차 · 체력 %d · 카드 %d장"`) → **새 게임**(주사위) → **생존 기록**(트로피) → **설정 | 종료**(한 줄 50:50 2열, 아이콘+이름만) 순으로 재구성했습니다.
   - `_create_main_menu_button`의 아이콘과 제목을 `HBoxContainer` 한 줄 가운데로 모았고, 저장이 없을 때는 기존과 동일하게 **이어하기**를 비활성화(`자동 저장 없음`)합니다.
   - 신규 메인 메뉴 문구(`continue_stats`, `best_label`, `days_value`, `relics_header`, `no_record_short`)는 `MENU_V8_I18N`에 `ko`/`en`/`ja` 3개 언어를 모두 수록했습니다.
2. **v8 양피지·우드·황동 토큰(`V8_*`) 적용 및 9-slice 계약 유지**
   - 버튼 글자·아이콘·강조선·최근 기록 카드 바탕/테두리/리벳/점선 유물 칸 전체에 `V8_PARCHMENT`, `V8_PARCHMENT_WARM`, `V8_WOOD_FRAME`, `V8_WOOD_DARK`, `V8_BRASS`, `V8_BRASS_GOLD`, `V8_INK`, `V8_INK_MUTED` 토큰을 적용했습니다.
   - `smoke_save_load.gd`의 9-slice 검증(`button_normal.png` → `StyleBoxTexture`, `panel_record.png` → `StyleBoxTexture`, 누락 조각 `null` 폴백)을 그대로 유지하며, 주 버튼(**이어하기**)은 황금 조각(`button_hover`)과 내부 황동 하이라이트로 강조했습니다.
3. **로고·버튼 묶음 중앙 수직 구도**
   - 기존 로고(`logo_badge.png` 우선, `WildCamp_Title_Logo_Silhouette.png` 폴백)를 상단 중앙(`18*k`, `264×276*k`)에 두고, 버튼 묶음(`336*k` 폭)을 그 바로 아래 중앙(`306*k` 시작, `576*k` 종료)에 배치했습니다.
4. **우하단 작은 최근 기록 카드**
   - `_menu_latest_record_card`를 v8 우드 액자 + 내부 황동 테두리선 + 네 모서리 황동 리벳 카드로 전환했습니다.
   - 상단 `"최근 기록"` 제목 → `"최고 생존"` · `"N일"` 1줄 → `"─── 유물 ───"` 구분선 → 유물 아이콘 3칸(라이브 상태 또는 세이브 JSON의 주요 유물 그림 표시, 없으면 점선 빈 칸) → 기록 없을 때의 짧은 안내(`"아직 기록 없음"`) → 우측 정렬 버전(`v0.4.0`) 구조로 정리했습니다.
   - 기존 테스트(`Test 24`, `Test 26-e`, `Test 58`)가 검사하는 `_menu_latest_record_body_label` 노드는 숨김 상태로 동기화해 호환성을 유지했습니다.
5. **상단 우측 저장 안내 리본 숨김**
   - `_main_menu_status_badge` 노드는 트리 및 텍스트 갱신을 유지한 채 `visible = false`로 숨겼습니다.
6. **해상도·계약 정적 점검 (HUD 200%)**
   - 1280×720 (`k=1.111`), 1344×756 (`k=1.167`), 1404×648 (`k=1.0`), 1152×648 (`k=1.0`) 기준, 모든 버튼·카드 글자 크기 `>= MIN_FONT_SIZE(18)` 유지, 중앙 버튼 묶음(`y: 306..576*k`, `w: 336*k`)과 우하단 최근 기록 카드(`w: 254*k`, `h: ~206..234*k`) 간 가로 최소 여유 `110px`(1152×648) 이상, 하단 여유 `72px` 이상으로 겹침 및 잘림 없음을 정적 점검했습니다.

---

### 메인 메뉴 시안 v8 01용 새 그림 요청 (`ART_SPEC.md` 형식)

현재 배경(`main_menu_bg.png`)과 로고(`logo_badge.png`)는 기존 그림을 그대로 유지했습니다. 시안 `docs/mockups/wildcamp_v8_01_main_menu.png`의 아늑한 톤과 프레임 구성으로 마감하려면 아래 그림을 생성해 교체하면 됩니다.

### 이미지 요청: 메인 메뉴 양피지·오두막·시냇물 전체 배경 (v8)
- 용도: 메인 메뉴 전체 화면 배경 (`SurvivalHud._ensure_main_menu_overlay`, `res://art/ui/main_menu_bg.png` 및 `godot/assets/ui/main_menu_bg.png`)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: main_menu_bg.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\assets\ui\main_menu_bg.png, C:\Dev\BeAloneReborn\docs\mockups\wildcamp_v8_01_main_menu.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: wide 16:9 tabletop board game main menu illustration framed by a warm weathered wooden table border with small antique brass corner plates and rivets, surrounding a bright cream parchment map sheet (#FAF5E8) with a delicate double brown-brass inner border and subtle botanical corner flourishes. On the left third sits a cozy mossy log cabin with a stone chimney, wooden split-rail fence, dirt path, pine trees, and a friendly stylized young wilderness explorer with a wide-brimmed hat, backpack, and walking stick standing cheerfully by the fence. On the right third flows a peaceful winding blue-teal forest stream lined with smooth rocks, pine trees, grassy banks, and distant soft blue-green mountain ridges under faint topographic contour lines on the parchment.
Composition: wide 16:9 scenic framing, keeping the entire central vertical column (center 36% width from top to bottom) completely clean, bright, open cream parchment with no buildings, characters, trees, or dark details so the title emblem and menu buttons sit clearly on top; also keep the bottom-right corner calm and unobstructed for a small record card and keep the bottom-right 12% edge free of key focal subjects.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm cozy sunlit camping palette, no zombies, no fire or smoke, no horror elements.
Background: full wooden border framing the illustrated cream parchment sheet.
No text, letters, numbers, logo, signature.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 메인 메뉴 육각 목재 캠프사이트 엠블럼 (v8)
- 용도: 메인 메뉴 상단 중앙 타이틀 로고 엠블럼 (`res://art/ui/slices/logo_badge.png` 및 `godot/assets/ui/wildcamp_logo_badge.png` 제작용 원화)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: wildcamp_logo_badge.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\assets\ui\wildcamp_logo_badge.png, C:\Dev\BeAloneReborn\docs\mockups\wildcamp_v8_01_main_menu.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a neat pointy-top hexagonal wooden-framed tabletop game emblem containing an idyllic watercolor miniature campsite scene with a pitched olive-khaki canvas A-frame tent, a cozy glowing orange-gold campfire with wooden logs on the right, lush evergreen pine trees behind the tent, and warm sunlit cream sky; flanked symmetrically on the lower left and lower right outer edges of the wooden hexagon by small fresh green leafy botanical sprigs, with a curved blank cream parchment banner ribbon tucked neatly below the hexagon.
Composition: single centered emblem subject filling about 75% of the canvas, crisp silhouette, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 메인 메뉴 황금 이어하기 버튼 9-slice 프레임 (v8)
- 용도: 메인 메뉴 최상단 주 버튼(**이어하기**) 황동·황금 9-slice 버튼 조각 (`res://art/ui/slices/button_hover.png` 또는 전용 황금 버튼 조각 제작용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: button_continue_gold_v8.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\slices\button_hover.png, C:\Dev\BeAloneReborn\docs\mockups\wildcamp_v8_01_main_menu.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a blank ornate horizontal tabletop game UI button plaque with rich warm brushed antique brass-gold watercolor surface (#E6C46A to #C89B42), beveled dark oak-bronze outer frame (#5C3E22), subtle pointed decorative side tabs centered on the left and right edges, and a thin recessed inner brass hairline border; completely empty center surface ready for overlaid text.
Composition: flat front-facing UI button plaque, single subject, centered horizontally, filling about 80% of the canvas width, symmetrical left-to-right and top-to-bottom for clean 9-slice scaling, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm antique gold and wood tones.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, icons, logo, signature.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 메인 메뉴 최근 기록 카드 우드·황동 리벳 프레임 (v8)
- 용도: 메인 메뉴 우하단 최근 기록 카드(`_menu_latest_record_card`) 및 보조 드로어용 우드·황동 리벳 9-slice 프레임
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: panel_record_v8.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\slices\panel_record.png, C:\Dev\BeAloneReborn\docs\mockups\wildcamp_v8_01_main_menu.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a blank square-ish vintage tabletop game UI card frame with a sturdy beveled warm medium-brown wooden border (#8C6239) outlined in dark brown ink (#5C3E22), one small round antique brass corner rivet set neatly into each of the four wooden corners, a thin warm brass inner trim line (#B8904D), and a completely clean, uncluttered bright cream parchment interior (#FAF5E8) with faint paper grain.
Composition: flat front-facing symmetrical UI card frame, single subject, centered, filling about 80% of the canvas, nothing touching the edges, completely blank interior for UI text and slots. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, icons, logo, signature.
Aspect ratio 1:1, high resolution.
```
