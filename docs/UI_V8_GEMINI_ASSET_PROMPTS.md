# WildCamp v8 UI·버튼·아이콘 제미나이 에셋 생성 프롬프트 목록

현재 `godot/scripts/ui/ui_v8_kit.gd`에서 코드로 생성(프로시저럴)해 채워 둔 UI 프레임·버튼·엠블럼·아이콘 중, `ART_SPEC.md` 화풍(따뜻한 수채화 + 짙은 갈색 잉크 선의 빈티지 테이블탑 보드게임)으로 실제 에셋을 제작하면 화면 완성도가 크게 올라가는 항목들입니다.

각 항목의 **제미나이 프롬프트**를 그대로 복사해 첨부 레퍼런스와 함께 생성한 뒤, 지정 경로에 저장하시면 됩니다.

---

## 1. 공용 UI 프레임 & 버튼 (9-slice)

### 이미지 요청: 공용 우드+황동 코너 모달 프레임 (9-slice)
- 용도: 난이도 선택, 가방·캐릭터, 전투 외곽, 게임 오버, 메뉴·설정 모달의 공통 우드 액자 프레임 (`UiV8Kit.create_wood_modal_style` 교체용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: panel_wood_brass_v8.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\slices\panel_record.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_02_difficulty.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a blank symmetrical square vintage tabletop board game modal frame with a sturdy beveled warm medium-brown wooden border (#8C6239) outlined in dark brown ink (#3D2816), L-shaped antique brass corner brackets with round brass rivets on all four outer corners, a thin delicate double brass inner trim line with subtle botanical corner flourishes, and a completely clean bright cream parchment interior (#FAF5E8) with faint paper grain.
Composition: flat front-facing symmetrical UI panel frame for 9-slice scaling, centered, filling about 84% of the canvas, completely empty interior for overlaid UI text and cards, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm cozy camping palette.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, icons, logo, signature.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 황금 베벨 주 버튼 (9-slice)
- 용도: 이어하기, 이 난이도로 시작, 턴 종료, 계속하기, 공격(주사위), 선택 카드 사용 등 주 강조 버튼 (`UiV8Kit` gold 버튼 교체용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: button_gold_v8.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\slices\button_hover.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_01_main_menu.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a blank horizontal tabletop game UI button plaque with rich warm brushed antique brass-gold watercolor surface (#EED183 to #C4983E), beveled dark oak-brown outer border (#4A311B), subtle decorative pointed side notches on the left and right edges, and a thin recessed inner brass hairline trim; completely empty center surface ready for overlaid text.
Composition: flat front-facing symmetrical UI button plaque for 9-slice scaling, centered, filling about 82% of the canvas width, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm antique gold and wood tones.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, icons, logo, signature.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 크림 양피지 보조 버튼 (9-slice)
- 용도: 새 게임, 생존 기록, 설정, 취소, 도주, 전투 보조 버튼 등 일반 버튼 (`UiV8Kit` cream 버튼 교체용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: button_cream_v8.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\slices\button_normal.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_07_settings.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a blank horizontal vintage tabletop UI button plaque with warm bright cream parchment surface (#FAF5E8 to #EFE3C8), neat beveled medium-brown wooden outer border (#6E4E2E) outlined in dark ink, and a subtle thin inner brass trim line; completely empty clean center surface for overlaid text.
Composition: flat front-facing symmetrical UI button plaque for 9-slice scaling, centered, filling about 82% of the canvas width, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, icons, logo, signature.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 구리·코랄 강조 버튼 (9-slice)
- 용도: 게임 오버 `다시 시작`, 맵 HUD `무리하기`, 가방 `버리기` 등 경고/강조 버튼 (`UiV8Kit` copper/danger 버튼 교체용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: button_copper_v8.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\slices\button_normal.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_06_game_over.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a blank horizontal vintage tabletop UI button plaque with warm burnt-copper terracotta watercolor surface (#D88649 to #A85426), beveled dark brown ink border (#4F2510), four tiny brass corner dots, and a thin light-amber inner trim line; completely empty center surface for overlaid text.
Composition: flat front-facing symmetrical UI button plaque for 9-slice scaling, centered, filling about 82% of the canvas width, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, icons, logo, signature.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 상단 리본 타이틀 배너 (양피지/목재)
- 용도: 맵 상단 위협 배너, 설정 `메뉴 · 설정`, 난이도 `새 게임 · 난이도 선택` 상단 두루마리 리본 타이틀
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\
- 파일명: ribbon_title_cream_v8.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\slices\ribbon_badge.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_07_settings.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a blank vintage tabletop parchment scroll ribbon banner (#FAF5E8) with neatly folded swallowtail ends on left and right, outlined in dark brown ink with subtle antique brass inner trim and tiny decorative curls on each side; completely empty center area for overlaid title text.
Composition: flat front-facing horizontal ribbon banner, symmetrical left-to-right, centered, filling about 84% of the canvas width, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, icons, logo, signature.
Aspect ratio 16:9, high resolution.
```

---

## 2. 난이도 선택 엠블럼 3종

### 이미지 요청: 쉬움 난이도 엠블럼 (수통과 새싹 잎)
- 용도: 난이도 선택 화면 `쉬움` 카드 상단 일러스트 (`UiV8Kit.get_difficulty_emblem(&"easy")` 교체용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: emblem_diff_easy.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\icons\icon_bag.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_02_difficulty.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a cozy vintage camping canteen wrapped in a brown leather strap, nestled with two fresh green botanical leaves and a small sprout, painted in warm soft olive-green and earthy leather watercolor tones.
Composition: simple iconic emblem, bold clean silhouette readable when scaled down, single subject, centered, filling about 68% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 보통 난이도 엠블럼 (황동 나침반과 랜턴)
- 용도: 난이도 선택 화면 `보통` 카드 상단 일러스트 (`UiV8Kit.get_difficulty_emblem(&"normal")` 교체용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: emblem_diff_normal.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\icons\icon_bag.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_02_difficulty.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a vintage antique brass pocket compass placed beside a warm glowing camping oil lantern with a gentle amber flame inside the glass, cohesive warm gold and oak-brown watercolor palette.
Composition: simple iconic emblem, bold clean silhouette readable when scaled down, single subject group, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 하드코어 난이도 엠블럼 (교차 도끼·방패·경고 표식)
- 용도: 난이도 선택 화면 `하드코어` 카드 상단 일러스트 (`UiV8Kit.get_difficulty_emblem(&"hardcore")` 교체용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: emblem_diff_hardcore.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\icons\icon_attack.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_02_difficulty.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a weathered iron kite shield crossed behind by two wooden-handled battle axes, with a small bold crimson warning triangle emblem tucked cleanly at the lower-right side of the shield, rugged survival challenge mood without gore.
Composition: simple iconic emblem, bold clean silhouette readable when scaled down, single subject group, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

---

## 3. HUD·게임 오버·설정 아이콘

### 이미지 요청: 아침 시간대 태양 아이콘
- 용도: 맵 HUD 상단 좌측 일차/외기 카드 시간대 아이콘
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: icon_phase_morning.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\icons\icon_hp.png, C:\Dev\BeAloneReborn\godot\art\ui\icons\icon_bag.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a warm golden sun emblem with eight neat alternating rays in soft honey-gold and amber watercolor with dark brown ink outlines, crisp and readable at small HUD icon size.
Composition: simple iconic symbol, bold clean silhouette, single subject, centered, filling about 68% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: AP 황금 다이아몬드 젬 아이콘
- 용도: 맵 HUD 하단 우측 `4/4 AP` 배지 및 가방 AP 표시 아이콘
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: icon_ap_diamond.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\icons\icon_ap.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_03_map_hud.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a faceted antique brass-gold diamond gem token (#D4AF37 and #ECD184) with crisp dark brown ink outlines and warm top-left specular highlight.
Composition: simple iconic symbol, bold clean silhouette readable when scaled down, single subject, centered, filling about 64% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 강 건너기 나무다리 액션 아이콘
- 용도: 맵 HUD 하단 `강 건너기` 액션 카드 아이콘
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: icon_cross_river.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\icons\icon_forage.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_03_map_hud.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a rustic arched wooden plank footbridge with timber posts and handrails spanning over a small splash of soft blue stream water, warm weathered oak tones.
Composition: simple iconic symbol, bold clean silhouette readable when scaled down, single subject, centered, filling about 68% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 게임 오버 생존 일수(텐트·태양) 아이콘
- 용도: 게임 오버 화면 상단 `생존 일수` 요약 카드 아이콘 (`UiV8Kit` `stat_tent` 교체용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: icon_stat_days.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\icons\icon_bag.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_06_game_over.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a small cozy pitched canvas A-frame camping tent in warm khaki-tan watercolor with a gentle rising golden sun peeking behind its upper-left ridge.
Composition: simple iconic symbol, bold clean silhouette readable when scaled down, single subject, centered, filling about 68% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 설정 황동 원형 슬라이더 노브
- 용도: 메뉴·설정 화면 배경음/효과음/UI 크기 슬라이더 손잡이 (`UiV8Kit` `slider_knob_brass` 교체용)
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\ui\icons\
- 파일명: slider_knob_brass.png
- 첨부할 레퍼런스: C:\Dev\BeAloneReborn\godot\art\ui\icons\icon_ap.png, C:\Dev\BeAloneReborn\ui_v8_mockups\wildcamp_v8_07_settings.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a round domed antique brass rivet button knob (#ECD184 to #B8904D) with a crisp dark brown ink outline, recessed inner ring detail, and soft warm highlight on the upper left.
Composition: flat front-facing circular UI knob, single subject, centered, filling about 70% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm antique brass tones.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```
