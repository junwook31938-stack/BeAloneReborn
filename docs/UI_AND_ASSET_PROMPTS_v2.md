# WildCamp UI 시안 · 에셋 생성 프롬프트 v2

2026-12-23, Batch A~F가 끝난 코드와 `godot/assets/`를 확인하고 썼다. 형식과 화풍은 `ART_SPEC.md`를 따른다.

## 사용 방법

1. "첨부할 레퍼런스"의 파일을 Gemini에 올리고 프롬프트 전체를 붙여 넣는다. 경로는 `C:\Dev\BeAloneReborn\` 기준이다.
2. 받은 그림을 적힌 경로와 파일명으로 저장한 뒤 Claude에게 알려 준다. 회색 배경 제거, `✦` 표시 확인, 크기 보정은 Claude가 한다.
3. **1~4번(UI 시안)은 배치를 고르기 위한 그림**이다. 게임에 그대로 넣지 않는다. 시안을 고르면 Claude가 코드로 화면을 만든다. 그래서 `docs\ui_mockups\`에 저장한다.
4. **5~7번은 게임에 들어가는 그림**이다. 지금은 없는 그림마다 대체 표시가 나오므로 순서대로 하나씩 넣어도 된다.
5. 타일 4장은 기존 파일을 바꾸게 된다. 확인받은 뒤에 교체하도록 `_v2` 이름으로 받는다.

## 추천 순서

| 순서 | 묶음 | 장수 | 이유 |
|---|---|---|---|
| 1 | 4번 턴 종료 확인 | 2 | 조작 방식 결정이 이 시안을 기다린다 |
| 2 | 6번 유물 아이콘 | 9 | 지금은 모두 별표(★)로 보인다 |
| 3 | 5번 타일 | 4 | 지도에서 가장 자주 보인다 |
| 4 | 1~3번 UI 시안 | 3 | 배치를 고른 뒤 코드 작업이 필요하다 |
| 5 | 7번 추가 그림 | 10 | 대체 그림으로 플레이할 수 있다 |

## 1. 메뉴 · 설정 팝업 UI 시안

현재 상태: 흰색 바탕에 버튼 16개와 음량 막대 2개가 같은 무게로 놓여 있다. 저장, 화면 설정, 소리, 도감, 나가기를 묶어서 구분한다.

### 이미지 요청: 메뉴 · 설정 팝업 시안
- 용도: 하단 MENU 버튼을 누르면 나오는 팝업의 배치 결정
- 저장 경로: `C:\Dev\BeAloneReborn\docs\ui_mockups\`
- 파일명: `mockup_menu_v2.png`
- 첨부할 레퍼런스: `docs\ui_current\menu.jpg`, `docs\ui_current\main_hud.jpg`
- 제미나이 프롬프트:
```
Redesign the user interface panel shown in the first attached screenshot. Use the second attached image as the reference for frame materials, colors and corner ornaments.
Screen: the in-game menu and settings popup, one tall panel centered on the screen, about 40% of the screen width and 90% of its height.
Layout:
- Header: a navy bar with brass trim, one centered title bar, and a small round brass close button at its right end.
- Group 1, saving: two equal parchment buttons side by side, then one wide gold button for save slot management.
- Group 2, game rules: two equal parchment buttons, then one wide language button.
- Group 3, view: four small quiet toggle buttons in a 2 by 2 grid.
- Group 4, sound: two horizontal volume sliders with a navy track, brass fill and a round brass knob; under them two toggle buttons, one shown switched on and one switched off so the difference is obvious.
- Group 5, records: two equal buttons, one with a small skull token icon for the enemy book and one with a small folded map icon for ending clues.
- Footer: two buttons, a quiet one for returning to the main screen and a parchment one for closing.
- Thin brass divider lines separate the groups. Every button is large enough for a thumb on a phone.
Style: hand-crafted vintage tabletop board game interface. Panels are warm parchment (#F5EBE0 to #F8F4EC) with watercolor paper grain; outer frames and header bars are deep navy (#23313F) with thin aged brass trim (#B8904D) and small riveted brass corner brackets; ink lines are dark brown (#3E2E22); gold (#D4AF37) marks only the one main action. Same materials as the top bar and bottom buttons in the attached game screen.
Surroundings: the area outside the panel is plain light parchment beige. Do not use a black or dark background, do not add a dark overlay.
Text: do not write any readable text. Show each label as a short plain ink-colored bar so real text can be placed by the game engine later. Icons are simple and need no words.
Not wanted: white flat web-style dialogs, glossy buttons, neon, 3D render, photo, pixel art, signature, logo.
Aspect ratio 16:9, high resolution. Keep the bottom-right corner free of important details.
```

## 2. 가방 · 스탯창 UI 시안

현재 상태: 6대 스탯이 `STR 2 · AGI 2 …` 한 줄의 작은 글씨다. 체력과 허기 같은 수치는 상단 바에도 있어 두 번 보이고, 카드 수도 오른쪽 위와 슬롯 줄에 두 번 나온다.

### 이미지 요청: 가방 · 스탯창 시안
- 용도: BAG 버튼을 누르면 나오는 화면의 배치 결정
- 저장 경로: `C:\Dev\BeAloneReborn\docs\ui_mockups\`
- 파일명: `mockup_backpack_v2.png`
- 첨부할 레퍼런스: `docs\ui_current\bag.jpg`, `docs\ui_current\main_hud.jpg`
- 제미나이 프롬프트:
```
Redesign the user interface panel shown in the first attached screenshot. Use the second attached image as the reference for frame materials, colors and corner ornaments.
Screen: the full-screen character status and backpack page. The slim navy vital bar at the very top of the screenshot stays as it is.
Layout:
- Header: a navy title bar with brass trim and one round close button. Do not repeat the card count here.
- Under it, four equal tabs. The first is selected in gold.
- Left column, 35% of the width: the small round portrait of the explorer at the top, and directly below it the main feature of this redesign, a large 2 columns by 3 rows grid of six stat badges. Each badge is a navy shield-like plaque with brass trim, a simple icon at the left and one big number-sized blank plate at the right. The six icons in order: flexed arm, running boot, magnifying glass, medical cross, open hand with a lockpick, calm head silhouette with a small flame. One badge shows a small green up arrow to indicate a bonus.
- Below the badges: four small secondary values in one compact row, then three equipment slots (weapon, armor, tool).
- Do not draw health, food, water, sanity or infection bars in this column, because the top bar already shows them.
- Right column, 65% of the width: one capacity bar with a single count plate, a row of six filter buttons, a grid of parchment item cards with 4 columns, and a narrow item detail panel at the far right with one gold main button and one small muted red discard button at its bottom.
- Bottom right: one parchment button for going back to the map.
Style: hand-crafted vintage tabletop board game interface. Panels are warm parchment (#F5EBE0 to #F8F4EC) with watercolor paper grain; outer frames and header bars are deep navy (#23313F) with thin aged brass trim (#B8904D) and small riveted brass corner brackets; ink lines are dark brown (#3E2E22); gold (#D4AF37) marks only the one main action. Same materials as the top bar and bottom buttons in the attached game screen.
Surroundings: the area outside the panel is plain light parchment beige. Do not use a black or dark background, do not add a dark overlay.
Text: do not write any readable text. Show each label as a short plain ink-colored bar so real text can be placed by the game engine later. Icons are simple and need no words.
Not wanted: white flat web-style dialogs, glossy buttons, neon, 3D render, photo, pixel art, signature, logo.
Aspect ratio 16:9, high resolution. Keep the bottom-right corner free of important details.
```

## 3. 수면 요약 창 UI 시안

현재 상태: 가장 큰 자리를 `LOCATION` 줄이 차지하고, 자동 저장 표시도 본문만큼 크다. 플레이어가 알아야 하는 것은 밤사이 바뀐 위험이다.

### 이미지 요청: 수면 요약 창 시안
- 용도: 하루가 끝난 뒤 나오는 요약 창의 배치 결정
- 저장 경로: `C:\Dev\BeAloneReborn\docs\ui_mockups\`
- 파일명: `mockup_sleep_summary_v2.png`
- 첨부할 레퍼런스: `docs\ui_current\sleep_summary.jpg`, `docs\ui_current\main_hud.jpg`
- 제미나이 프롬프트:
```
Redesign the user interface panel shown in the first attached screenshot. Use the second attached image as the reference for frame materials, colors and corner ornaments.
Screen: the morning summary panel after sleeping, centered, about 80% of the screen width.
Layout:
- Header: a navy bar with brass trim and one centered title plate. There is no location line and no location banner anywhere.
- First and most prominent row, night warnings: two or three wide alert cards side by side on parchment with a muted red (#B8322A) or amber (#B87314) left edge. Card 1: a falling thermometer with a snowflake and a downward arrow. Card 2: three small zombie board-game tokens with an upward arrow. Card 3: a sound wave horn. Each card has a large blank plate for a number and a thin line for a short sentence.
- Second row, two equal parchment boxes. Left box, body changes: five compact lines, each with one icon (heart, bread, water drop, head, thermometer), a small bar and a small up or down arrow. Right box, night events: one small watercolor picture of a tent and campfire at dusk, with three text lines beside it.
- Third row: one slim sand-colored strip for the goal of the new day.
- Bottom center: one large gold button for waking up.
- Bottom left corner of the panel: a very small, quiet save indicator, only a tiny brass check mark and one short thin line, at most one quarter of the main button's height.
Style: hand-crafted vintage tabletop board game interface. Panels are warm parchment (#F5EBE0 to #F8F4EC) with watercolor paper grain; outer frames and header bars are deep navy (#23313F) with thin aged brass trim (#B8904D) and small riveted brass corner brackets; ink lines are dark brown (#3E2E22); gold (#D4AF37) marks only the one main action. Same materials as the top bar and bottom buttons in the attached game screen.
Surroundings: the area outside the panel is plain light parchment beige. Do not use a black or dark background, do not add a dark overlay.
Text: do not write any readable text. Show each label as a short plain ink-colored bar so real text can be placed by the game engine later. Icons are simple and need no words.
Not wanted: white flat web-style dialogs, glossy buttons, neon, 3D render, photo, pixel art, signature, logo.
Aspect ratio 16:9, high resolution. Keep the bottom-right corner free of important details.
```

## 4. 턴 종료 확인 팝업 UI 시안

현재 상태: 화면 가운데 흰색 창이 지도를 가리고 `예`와 `아니오`의 모양이 같다. 두 방식을 받아 비교한 뒤 조작 방식을 정한다. **시안을 고르기 전까지 코드는 바꾸지 않는다.**

- 시안 A: 지금 위치를 유지하고 색과 버튼만 통일한다. 실수로 누를 위험이 가장 낮다.
- 시안 B: 오른쪽 아래 카드로 옮긴다. 지도가 보이고 엄지로 바로 닿는다. **추천안**이다.

### 이미지 요청: 턴 종료 확인 시안 A (가운데 창)
- 용도: 행동력이 남았을 때 턴을 끝내면 나오는 확인 창
- 저장 경로: `C:\Dev\BeAloneReborn\docs\ui_mockups\`
- 파일명: `mockup_turn_end_a.png`
- 첨부할 레퍼런스: `docs\ui_current\turn_end_confirm.jpg`, `docs\ui_current\main_hud.jpg`
- 제미나이 프롬프트:
```
Redesign the user interface panel shown in the first attached screenshot. Use the second attached image as the reference for frame materials, colors and corner ornaments.
Screen: a small confirmation popup in the center of the game map, about 32% of the screen width. The map, the top bar and the bottom buttons stay visible around it in their normal light colors.
Layout:
- Header: a navy bar with brass trim, one title plate and a small round close button.
- Middle: on parchment, a row of four round brass action-point tokens, all lit to show that points are left, and one short line below them.
- Bottom: two buttons with clearly different weight. Left, a parchment button with a small footprints icon, meaning keep playing. Right, a gold button with a small moon icon, meaning end the day.
Style: hand-crafted vintage tabletop board game interface. Panels are warm parchment (#F5EBE0 to #F8F4EC) with watercolor paper grain; outer frames and header bars are deep navy (#23313F) with thin aged brass trim (#B8904D) and small riveted brass corner brackets; ink lines are dark brown (#3E2E22); gold (#D4AF37) marks only the one main action. Same materials as the top bar and bottom buttons in the attached game screen.
Surroundings: the game map from the attached screen stays visible in its normal light colors. Do not darken it and do not add an overlay.
Text: do not write any readable text. Show each label as a short plain ink-colored bar so real text can be placed by the game engine later. Icons are simple and need no words.
Not wanted: white flat web-style dialogs, glossy buttons, neon, 3D render, photo, pixel art, signature, logo.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 턴 종료 확인 시안 B (오른쪽 아래 액션 카드)
- 용도: 행동력이 남았을 때 턴을 끝내면 나오는 확인 카드
- 저장 경로: `C:\Dev\BeAloneReborn\docs\ui_mockups\`
- 파일명: `mockup_turn_end_b.png`
- 첨부할 레퍼런스: `docs\ui_current\turn_end_confirm.jpg`, `docs\ui_current\main_hud.jpg`
- 제미나이 프롬프트:
```
Redesign the user interface panel shown in the first attached screenshot. Use the second attached image as the reference for frame materials, colors and corner ornaments.
Screen: a compact action card docked at the bottom right of the game screen, sitting directly above the bottom button bar, about 30% of the screen width. The hex map stays fully visible and bright, with no overlay.
Layout:
- The card looks like a physical board game card: parchment face, navy frame, brass corner brackets.
- Top of the card: a small moon icon, one title plate, and four small round brass action-point tokens showing the points that would be lost.
- Middle: one thin amber line of warning text.
- Bottom: two stacked full-width action buttons, easy to reach with the right thumb. Upper, a large gold button with a moon icon and an arrow for ending the day. Lower, a slimmer parchment button with a footprints icon for continuing.
- A small round close button at the card's top right corner.
Style: hand-crafted vintage tabletop board game interface. Panels are warm parchment (#F5EBE0 to #F8F4EC) with watercolor paper grain; outer frames and header bars are deep navy (#23313F) with thin aged brass trim (#B8904D) and small riveted brass corner brackets; ink lines are dark brown (#3E2E22); gold (#D4AF37) marks only the one main action. Same materials as the top bar and bottom buttons in the attached game screen.
Surroundings: the game map from the attached screen stays visible in its normal light colors. Do not darken it and do not add an overlay.
Text: do not write any readable text. Show each label as a short plain ink-colored bar so real text can be placed by the game engine later. Icons are simple and need no words.
Not wanted: white flat web-style dialogs, glossy buttons, neon, 3D render, photo, pixel art, signature, logo.
Aspect ratio 16:9, high resolution.
```

## 5. 신규 타일 화풍 통일 재생성

`godot/assets/tiles/`의 11장을 나란히 놓고 확인했다.

| 구분 | 타일 | 판단 |
|---|---|---|
| 기준 화풍 | plain, forest, hill, mountain, river, lake, city | 그대로 쓴다. 굵은 잉크 테두리 안쪽에 크림색 여백이 있고 채색이 가볍다 |
| 다시 그리기 | cliff, ruins, farmland, marsh | 육각형이 작고 테두리까지 빈틈없이 칠해졌으며 묘사가 빽빽하다. 코드도 이 4장만 따로 확대해서 쓴다(`TILE_UV_SCALE_OVERRIDES`) |

4장을 교체하면 이 확대 예외값도 함께 지울 수 있다.

### 이미지 요청: 절벽 타일
- 용도: 지도의 절벽 칸 (기존 `tile_cliff.png` 교체 후보)
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\tiles\`
- 파일명: `tile_cliff_v2.png`
- 첨부할 레퍼런스: `godot\assets\tiles\tile_plain.png`, `godot\assets\tiles\tile_mountain.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a rocky cliff edge: warm gray-brown stone ledges with a few simple crack lines, one deep but softly shaded gorge running across, small tufts of olive grass on the rim.
Composition: single pointy-top hexagon tile seen from above, with a flat board game look, thin but clear dark brown ink outline (#3E2E22) of the same thickness as in the attached tiles. The hexagon is centered and fills 78% of the canvas width and 88% of its height. Leave a narrow irregular strip of unpainted cream paper between the outline and the watercolor, exactly as in the attached tiles. Keep the center calm, because a game piece will stand there. Keep the bottom-right corner of the canvas empty.
Style: hand-painted light watercolor washes with dark brown ink outlines (#3E2E22), few and simple shapes, vintage tabletop board game illustration, warm muted earthy colors. Less detail and lighter shading than a realistic painting.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery outside the hexagon.
No text, letters, numbers, logo or signature.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 폐허 타일
- 용도: 지도의 폐허 칸 (기존 `tile_ruins.png` 교체 후보)
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\tiles\`
- 파일명: `tile_ruins_v2.png`
- 첨부할 레퍼런스: `godot\assets\tiles\tile_plain.png`, `godot\assets\tiles\tile_mountain.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: overgrown ruins: a few low broken stone walls near the edges, scattered pale paving stones, small patches of olive grass and sand-colored dirt in the middle.
Composition: single pointy-top hexagon tile seen from above, with a flat board game look, thin but clear dark brown ink outline (#3E2E22) of the same thickness as in the attached tiles. The hexagon is centered and fills 78% of the canvas width and 88% of its height. Leave a narrow irregular strip of unpainted cream paper between the outline and the watercolor, exactly as in the attached tiles. Keep the center calm, because a game piece will stand there. Keep the bottom-right corner of the canvas empty.
Style: hand-painted light watercolor washes with dark brown ink outlines (#3E2E22), few and simple shapes, vintage tabletop board game illustration, warm muted earthy colors. Less detail and lighter shading than a realistic painting.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery outside the hexagon.
No text, letters, numbers, logo or signature.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 농지 타일
- 용도: 지도의 농지 칸 (기존 `tile_farmland.png` 교체 후보)
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\tiles\`
- 파일명: `tile_farmland_v2.png`
- 첨부할 레퍼런스: `godot\assets\tiles\tile_plain.png`, `godot\assets\tiles\tile_forest.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: an abandoned farm field: four or five broad ochre and straw-colored crop rows in gentle curves, a narrow dirt path, two small bushes near the edge.
Composition: single pointy-top hexagon tile seen from above, with a flat board game look, thin but clear dark brown ink outline (#3E2E22) of the same thickness as in the attached tiles. The hexagon is centered and fills 78% of the canvas width and 88% of its height. Leave a narrow irregular strip of unpainted cream paper between the outline and the watercolor, exactly as in the attached tiles. Keep the center calm, because a game piece will stand there. Keep the bottom-right corner of the canvas empty.
Style: hand-painted light watercolor washes with dark brown ink outlines (#3E2E22), few and simple shapes, vintage tabletop board game illustration, warm muted earthy colors. Less detail and lighter shading than a realistic painting.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery outside the hexagon.
No text, letters, numbers, logo or signature.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 습지 타일
- 용도: 지도의 습지 칸 (기존 `tile_marsh.png` 교체 후보)
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\tiles\`
- 파일명: `tile_marsh_v2.png`
- 첨부할 레퍼런스: `godot\assets\tiles\tile_plain.png`, `godot\assets\tiles\tile_forest.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a shallow marsh: a few pale blue-green puddles with soft shorelines, olive moss, small clumps of reeds and cattails near the edges.
Composition: single pointy-top hexagon tile seen from above, with a flat board game look, thin but clear dark brown ink outline (#3E2E22) of the same thickness as in the attached tiles. The hexagon is centered and fills 78% of the canvas width and 88% of its height. Leave a narrow irregular strip of unpainted cream paper between the outline and the watercolor, exactly as in the attached tiles. Keep the center calm, because a game piece will stand there. Keep the bottom-right corner of the canvas empty.
Style: hand-painted light watercolor washes with dark brown ink outlines (#3E2E22), few and simple shapes, vintage tabletop board game illustration, warm muted earthy colors. Less detail and lighter shading than a realistic painting.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery outside the hexagon.
No text, letters, numbers, logo or signature.
Aspect ratio 1:1, high resolution.
```

## 6. 유물 아이콘 세트

Batch F에서 확정한 새 유물 9종이다. 파일이 놓이면 유물함(RELIQUARY)에 자동으로 나온다. `godot\assets\relics\` 폴더는 아직 없으므로 새로 만든다. 게임에서는 약 30픽셀로 보이므로 윤곽이 단순해야 한다.

### 이미지 요청: 낡은 등산 배낭
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 채집에 성공하면 15% 확률로 1장 더
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `hiking_backpack.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a worn canvas hiking backpack with leather straps, one patched pocket and a rolled blanket on top.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 구리 수통
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 밤사이 갈증 소모 3 감소
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `copper_canteen.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a round dented copper canteen with a leather shoulder strap and a cork stopper on a small chain.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 비상 성냥갑
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 모닥불 옆에서 잘 때 체감 온도 +4℃
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `emergency_matchbox.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a small half-open tin matchbox with five wooden matches showing, one of them burning with a small warm flame.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 황동 나침반
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 시야 +1칸
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `brass_compass.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: an open brass pocket compass with a hinged lid, a cream dial and a red needle, no letters on the dial.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 다용도 열쇠뭉치
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 손재주 +1, 조사 +1
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `skeleton_keys.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: an iron ring holding four old skeleton keys of different shapes, fanned out.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 군용 인식표
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 전투 방어 +1
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `dog_tag.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: two blank worn steel military dog tags on a ball chain, scratched, with nothing engraved.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 두꺼운 양모 목도리
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 체감 온도 +3℃
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `wool_scarf.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a thick folded knitted wool scarf in muted red and cream stripes with short fringes.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 낡은 회중시계
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 정신력 +1, 잠잘 때 정신력 회복 +4
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `pocket_watch.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: an old silver pocket watch with an open lid, a short chain, two hands and simple tick marks, no numerals.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 구급대원 배지
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 의술 +1, 의약품 체력 회복 +5
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `medic_badge.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a worn round enamel paramedic badge, cream colored with a muted green cross and a brass rim.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 선택: 기존 유물 5종

기존 유물도 아이콘이 없어 별표로 보인다. 14종을 모두 맞추고 싶을 때 만든다.

### 이미지 요청: 사냥꾼의 나침반
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 채집 행운 +15%, 도주율 +5%
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `hunters_compass.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a rugged wooden-cased hunter's compass wrapped with leather cord and one small feather, clearly different from a brass pocket compass, no letters.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 행운의 동전
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 채집 행운 +10%
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `lucky_coin.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: one large worn gold coin with a simple four-leaf clover relief, no letters or numbers.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 주자의 부적
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 도주율 +10%
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `runner_charm.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a small carved wooden charm in the shape of a winged boot on a braided cord.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 등반가의 하네스
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 근력 +1
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `climber_harness.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a compact climbing harness with olive webbing, two metal carabiners and a short coil of rope.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 낡은 무용화
- 용도: 유물함(RELIQUARY) 아이콘. 효과: 민첩 +1
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\relics\`
- 파일명: `worn_dancing_shoes.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a pair of worn, faded pink ballet shoes with loose ribbons, one leaning on the other.
Composition: one object, slightly tilted 3/4 view, bold simple silhouette that is still readable at 30 pixels, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

## 7. 추가로 필요한 그림

Batch B~F에서 새로 생겼지만 전용 그림이 없는 것이다. 지금은 비슷한 기존 그림을 빌려 쓰고 있다.

### 이미지 요청: 뗏목
- 용도: 가방과 조합 화면의 뗏목 카드. 지금은 통나무 그림을 쓴다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\items\`
- 파일명: `raft.png`
- 첨부할 레퍼런스: `godot\assets\items\wood_log.png`, `godot\assets\items\rope.png`
- 참고: 파일만 넣으면 안 나오고 Claude가 경로를 연결해야 한다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a small handmade raft of five short logs tied together with rope, with one simple wooden paddle lying on top.
Composition: one object, slanted 3/4 view, single subject, centered, filling about 68% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 갈고리 밧줄
- 용도: 가방과 조합 화면의 갈고리 카드. 지금은 전투 버튼 아이콘을 쓴다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\items\`
- 파일명: `grappling_hook.png`
- 첨부할 레퍼런스: `godot\assets\items\rope.png`, `godot\assets\items\knife.png`
- 참고: 파일만 넣으면 안 나오고 Claude가 경로를 연결해야 한다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a three-pronged iron grappling hook tied to a neat coil of rope.
Composition: one object, placed diagonally, 3/4 view, single subject, centered, filling about 68% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 조명탄
- 용도: 가방의 조명탄 카드. 지금은 전투 버튼 아이콘을 쓴다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\items\`
- 파일명: `signal_flare.png`
- 첨부할 레퍼런스: `godot\assets\items\knife.png`, `godot\assets\items\canned_food.png`
- 참고: 파일만 넣으면 안 나오고 Claude가 경로를 연결해야 한다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a red paper-wrapped hand flare with a wooden grip and a pull cord, unlit, slightly worn.
Composition: one long object, placed diagonally, 3/4 view, single subject, centered, filling about 65% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 체온 아이콘
- 용도: 상단 바의 체온 칸. 지금은 저체온 디버프의 눈꽃 아이콘을 쓴다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\ui\icons\`
- 파일명: `icon_body_temp.png`
- 첨부할 레퍼런스: `godot\assets\ui\icons\icon_hp.png`, `godot\assets\ui\icons\icon_water.png`
- 참고: 파일만 넣으면 안 나오고 Claude가 경로를 연결해야 한다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a short thick glass thermometer with a round red bulb and a half-filled red column, no scale numbers.
Composition: one bold symbol, upright, very simple shape that is still readable at 24 pixels, single subject, centered, filling about 75% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 연구소 시설
- 용도: 지도의 연구소 칸. 지금은 보급소 모형을 쓴다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\miniatures\`
- 파일명: `poi_lab.png`
- 첨부할 레퍼런스: `godot\assets\miniatures\poi_house.png`, `godot\assets\miniatures\poi_supply_post.png`
- 참고: 파일을 넣으면 자동으로 나온다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a small abandoned research laboratory: a low concrete building with cracked windows, a round rooftop vent, a small satellite dish and a faint green light in one window, standing on a little base of grass and dirt.
Composition: one building miniature seen from above in 3/4 view, single subject, centered, filling about 65% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 대피 지점 표시
- 용도: 구조 신호를 보낸 뒤 지도에 나오는 도착 지점. 지금은 금색 고리로 표시한다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\tokens\`
- 파일명: `token_evac_point.png`
- 첨부할 레퍼런스: `godot\assets\tokens\token_supply_cache_chest.png`, `godot\assets\tokens\token_old_stone_well.png`
- 참고: 파일만 넣으면 안 나오고 Claude가 경로를 연결해야 한다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: an evacuation landing point: a ring of small white stones on trampled grass, a burning red smoke flare in the middle with a short plume of orange smoke, and one small plain orange flag.
Composition: small group of objects, 3/4 view, single subject, centered, filling about 74% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 생존자 무리 이벤트 삽화
- 용도: 생존자 무리 이벤트 창의 상단 그림. 지금은 비슷한 기존 카드 그림을 쓴다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\events\`
- 파일명: `vignette_survivor_group.png`
- 첨부할 레퍼런스: `godot\assets\events\vignette_old_stone_well.png`, `godot\assets\events\vignette_abandoned_campsite.png`
- 참고: 파일을 넣으면 자동으로 나온다. 1344x756 기준으로 가운데 960x540 부분이 보인다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Scene: three weary but friendly survivors in patched coats around a small campfire in a forest clearing, one of them waving, backpacks and a kettle beside them, late afternoon light.
Composition: wide scene, the main subject in the middle, calm edges, nothing important within 10% of the borders. Keep the bottom-right corner simple.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors, cozy but worn, no gore.
Background: full scene whose edges fade out in soft watercolor washes onto flat solid gray (#808080).
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 버려진 연구소 이벤트 삽화
- 용도: 버려진 연구소 이벤트 창의 상단 그림. 지금은 비슷한 기존 카드 그림을 쓴다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\events\`
- 파일명: `vignette_lab_research.png`
- 첨부할 레퍼런스: `godot\assets\events\vignette_old_stone_well.png`, `godot\assets\events\vignette_abandoned_campsite.png`
- 참고: 파일을 넣으면 자동으로 나온다. 1344x756 기준으로 가운데 960x540 부분이 보인다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Scene: the inside of a small abandoned laboratory, a wooden workbench with glass vials, a microscope and a syringe under one warm working lamp, dusty shelves and a cracked window with ivy.
Composition: wide scene, the main subject in the middle, calm edges, nothing important within 10% of the borders. Keep the bottom-right corner simple.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors, cozy but worn, no gore.
Background: full scene whose edges fade out in soft watercolor washes onto flat solid gray (#808080).
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 변이의 징후 이벤트 삽화
- 용도: 변이의 징후 이벤트 창의 상단 그림. 지금은 비슷한 기존 카드 그림을 쓴다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\events\`
- 파일명: `vignette_mutation.png`
- 첨부할 레퍼런스: `godot\assets\events\vignette_old_stone_well.png`, `godot\assets\events\vignette_abandoned_campsite.png`
- 참고: 파일을 넣으면 자동으로 나온다. 1344x756 기준으로 가운데 960x540 부분이 보인다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Scene: a lone survivor kneeling beside a forest puddle at dusk, one arm swollen with dark greenish veins, the reflection in the water showing a larger hulking silhouette, tense but not bloody.
Composition: wide scene, the main subject in the middle, calm edges, nothing important within 10% of the borders. Keep the bottom-right corner simple.
Style: hand-painted watercolor with dark brown ink outlines (#3E2E22), vintage tabletop board game illustration, warm muted earthy colors, cozy but worn, no gore.
Background: full scene whose edges fade out in soft watercolor washes onto flat solid gray (#808080).
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 이어지는 호수 타일
- 용도: 호수가 여러 칸 이어질 때의 안쪽 칸. 지금은 칸마다 따로 떨어진 연못처럼 보인다
- 저장 경로: `C:\Dev\BeAloneReborn\godot\assets\tiles\`
- 파일명: `tile_lake_open.png`
- 첨부할 레퍼런스: `godot\assets\tiles\tile_lake.png`, `godot\assets\tiles\tile_river.png`
- 참고: 물가가 있는 칸은 지금 타일을 그대로 쓰고 안쪽 칸에만 쓴다. 파일만 넣으면 안 나오고 Claude가 경로를 연결해야 한다.
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: open lake water filling the whole hexagon with no shore at all, soft blue washes, a few thin curved ripple lines.
Composition: single pointy-top hexagon tile seen from above, with a flat board game look, thin but clear dark brown ink outline (#3E2E22) of the same thickness as in the attached tiles. The hexagon is centered and fills 78% of the canvas width and 88% of its height. The water reaches the outline on all six sides, so that neighboring tiles look like one lake. Keep the center calm, because a game piece will stand there. Keep the bottom-right corner of the canvas empty.
Style: hand-painted light watercolor washes with dark brown ink outlines (#3E2E22), few and simple shapes, vintage tabletop board game illustration, warm muted earthy colors. Less detail and lighter shading than a realistic painting.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery outside the hexagon.
No text, letters, numbers, logo or signature.
Aspect ratio 1:1, high resolution.
```

## 요약

- UI 시안 5장(메뉴 1, 가방 1, 수면 요약 1, 턴 종료 2)은 배치를 고르는 용도이고, 고른 뒤 코드로 만든다.
- 게임에 넣는 그림은 타일 4장, 새 유물 9장, 추가 10장이다. 기존 유물 5장은 선택이다.
- 그림이 없어도 게임은 대체 표시로 정상 동작한다.
