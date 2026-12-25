# 이미지 요청 8장 (황금 상자, 자전거, 초소, 에너지 음료, 펌프)

**2026-12-26: 모두 끝났다. 지도와 이벤트 창 그림 6장은 받아서 넣었고, 아이콘 2개(에너지 음료, 펌프)는 `tools/art/items.py`로 그렸다. 아래는 요청 기록이다.**

당시에는 임시 그림이 들어 있었다. 아래 경로에 넣거나 채팅에 올리면 Claude가 배경을 지우고 게임에 연결한다. 레퍼런스 경로는 E:/BeAlone_Project/wt-cold-ap/godot/assets 기준이다.

### 이미지 요청: 황금 상자 (지도)
- 용도: 지도 위의 황금 상자
- 저장 경로: E:/BeAlone_Project/wt-cold-ap/godot/assets/tokens/
- 파일명: token_golden_chest.png
- 첨부할 레퍼런스: tokens/token_supply_cache_chest.png, tokens/token_old_stone_well.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: an ornate closed treasure chest made of warm aged gold, engraved bands, a round lock, small gleaming highlights.
Composition: three-quarter view from slightly above, single subject, centered, filling about 72% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 황금 상자 (이벤트 창)
- 용도: 황금 상자 이벤트 삽화
- 저장 경로: E:/BeAlone_Project/wt-cold-ap/godot/assets/events/
- 파일명: vignette_golden_chest.png
- 첨부할 레퍼런스: events/vignette_supply_cache_chest.png, events/vignette_abandoned_campsite.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: an ornate golden treasure chest half buried in a small mound of earth in a quiet forest clearing, soft sunlight falling on it.
Composition: wide scene, main subject in the center, filling about 40% of the width. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: full scene whose edges fade out in soft watercolor washes onto flat solid gray (#808080).
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 버려진 자전거 (지도)
- 용도: 지도 위의 자전거
- 저장 경로: E:/BeAlone_Project/wt-cold-ap/godot/assets/tokens/
- 파일명: token_abandoned_bike.png
- 첨부할 레퍼런스: tokens/token_supply_cache_chest.png, tokens/token_old_stone_well.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: an old rusty red bicycle with a visibly bent front wheel.
Composition: three-quarter side view, single subject, centered, filling about 74% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 버려진 자전거 (이벤트 창)
- 용도: 자전거 이벤트 삽화
- 저장 경로: E:/BeAlone_Project/wt-cold-ap/godot/assets/events/
- 파일명: vignette_abandoned_bike.png
- 첨부할 레퍼런스: events/vignette_supply_cache_chest.png, events/vignette_abandoned_campsite.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: an old rusty red bicycle with a bent front wheel lying on the side of a dirt road through grassland.
Composition: wide scene, main subject in the center, filling about 40% of the width. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: full scene whose edges fade out in soft watercolor washes onto flat solid gray (#808080).
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 빈 초소 (지도)
- 용도: 지도 위의 초소
- 저장 경로: E:/BeAlone_Project/wt-cold-ap/godot/assets/tokens/
- 파일명: token_guard_post.png
- 첨부할 레퍼런스: tokens/token_supply_cache_chest.png, tokens/token_old_stone_well.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a tiny weathered wooden guard booth with one window and a half-open door.
Composition: three-quarter view from slightly above, single subject, centered, filling about 74% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 빈 초소 (이벤트 창)
- 용도: 초소 이벤트 삽화
- 저장 경로: E:/BeAlone_Project/wt-cold-ap/godot/assets/events/
- 파일명: vignette_guard_post.png
- 첨부할 레퍼런스: events/vignette_supply_cache_chest.png, events/vignette_abandoned_campsite.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a small empty wooden guard booth beside a forest road, door open, a folded blanket and old shelves visible inside.
Composition: wide scene, main subject in the center, filling about 40% of the width. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: full scene whose edges fade out in soft watercolor washes onto flat solid gray (#808080).
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 16:9, high resolution.
```

### 이미지 요청: 에너지 음료
- 용도: 가방 아이템
- 저장 경로: E:/BeAlone_Project/wt-cold-ap/godot/assets/items/
- 파일명: energy_drink.png
- 첨부할 레퍼런스: items/knife.png, items/canned_food.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a slim dented energy drink can with a faded green label and a simple yellow lightning bolt symbol.
Composition: three-quarter view, single subject, centered, filling about 60% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```

### 이미지 요청: 휴대용 펌프
- 용도: 가방 아이템
- 저장 경로: E:/BeAlone_Project/wt-cold-ap/godot/assets/items/
- 파일명: hand_pump.png
- 첨부할 레퍼런스: items/knife.png, items/canned_food.png
- 제미나이 프롬프트:
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: a small portable hand-operated water pump, blue-gray metal cylinder, wooden T-handle, short curved spout.
Composition: three-quarter view, placed diagonally, single subject, centered, filling about 65% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio 1:1, high resolution.
```
