# ART_SPEC.md (WildCamp 이미지 규격)

2026-12-23에 `godot/assets/`의 실제 이미지를 보고 정리한 기준이다. 옛 규격 `docs/old/ART_ASSETS.md`(플랫 스타일, 64~256px, `item_*.png`)는 현재 에셋과 다르므로 쓰지 않는다. 이미지는 사용자가 Gemini로 만든다.

## 0. 직접 그린 그림 (2026-12-24 결정, 아래 절보다 우선)

- 게임 그림은 Claude가 코드로 직접 그린다. `godot/art/`에 있고 게임은 이 폴더를 쓴다. 폴더 구성과 파일명은 `godot/assets/`와 같다.
- 지형 타일과 시설, 이벤트 미니어처는 사용자가 Gemini로 만든 그림으로 바꾸는 중이다(2026-12-25 결정). 받은 시트는 `tools/art/sheets_import.py`로 자른다. 타일 그림에는 강, 시냇물, 길을 넣지 않는다. 시설 8종과 이벤트 18종은 2026-12-26에 적용했고, 남은 이벤트 미니어처 12종(대피 지점 포함)도 같은 날 적용했다. 시설은 `poi_{시설}_v4_01.png`부터 여러 장이고 장수는 hex_map_view.gd의 `POI_ART_VARIANTS`에 적는다. 새 이벤트 토큰은 `token_{이벤트 id}.png`다.
- 말 8종(`art/enemies/piece_*.png`)은 사용자가 Gemini로 만든 그림이다(2026-12-24 적용). 화풍은 굵은 갈색 외곽선과 단순한 면의 카툰 말이고, 사람은 머리가 크다. 배경 제거와 크기 맞춤은 `tools/art/pieces_import.py`로 한다. 적과 동물은 왼쪽, 생존자는 오른쪽을 본다. 받침과 그림자는 게임이 그린다. 초상화와 적 카드는 이 말에서 잘라 만든다.
- 이벤트 삽화(`assets/events/`)와 수면 장면(`assets/ui/sleep_*`)만 이미지 생성(Gemini) 그림을 쓴다. 새 삽화가 필요할 때는 5절의 요청 형식을 따른다.
- `assets/`의 나머지 옛 그림은 참고와 되돌리기용이다. 게임이 읽지 않으며 APK에서도 뺀다(`export_presets.cfg`의 `exclude_filter`).
- 되돌리려면 `res://art/`로 바꾼 커밋을 되돌린다.
- 그리는 코드는 `tools/art/`에 있다(Python, `skia-python`, `numpy`, `scipy`, `Pillow`). 새 그림은 같은 도구로 그려 선 굵기, 종이 질감, 색을 맞춘다.
- 화풍(2026-12-24 변경): 양피지 바탕, 가는 갈색 펜 선과 빗금, 채도를 낮춘 번지는 수채. 유아용 그림처럼 보이지 않되 밝고 가볍게 유지한다. 기준은 Drive `wildcamp_v05_mockups_brief`의 시안 1이다.
- 창과 글상자는 밝은 양피지색, 글자는 짙은 갈색이다. 색은 `ui_theme_b.gd`에서 고친다.
- 지형 타일의 장수는 지형마다 다르다(2026-12-25): 평지·언덕·숲·호수·폐허·농지 10장, 도시 10장, 습지·산 8장, 황무지 7장, 황무지 쪽 언덕 3장. 농지는 작물마다 한 장이고, 이어진 농지는 같은 작물로 그린다. 어느 시트의 어느 칸인지는 `sheets_import.py`의 `TILES`에 있다. 강과 도로 조각은 모양마다 5장이다.
- 비슷한 유형의 지형은 비슷한 배색으로 묶는다(2026-12-24 결정). 대표색은 1절에 있다.
- 언덕과 산은 그림이 두 벌이다: `tile_hill_v4_*`·`tile_mountain_v4_*`(초원 쪽), `tile_hill_dry_v4_*`·`tile_mountain_dry_v4_*`(황무지 쪽). 게임이 옆 칸을 보고 고른다.
- 지나갈 수 없는 산은 봉우리로 가운데까지 채우고, 눈은 그리지 않는다. 절벽 지형은 없어졌고 황무지(`tile_wasteland_v4_*`)가 대신한다.

## 1. 화풍

**기준: 따뜻한 수채화 + 잉크 선의 보드게임 삽화.**
- 선: 짙은 갈색에 가까운 잉크 외곽선, 안쪽은 가는 펜 선과 빗금
- 채색: 번짐과 종이 질감이 있는 수채화, 부드러운 명암
- 색: 양피지 크림, 나무·가죽 갈색, 올리브 초록이 바탕. 빨강·주황·파랑·보라는 의미가 있는 곳에만 쓴다.
- 지형 타일의 색은 예외다: 채도는 낮추되(2026-12-24 결정) 지형마다 아래 대표색을 지키고, 색과 그림(나무, 봉우리, 웅덩이, 건물)으로 지형을 알아볼 수 있어야 한다.
  - 아래 대표색은 코드로 그리던 때(v2.38까지)의 값이다. 2026-12-25부터 타일 색은 받은 시트를 따른다.
  - 초원 계열: 평지 `#C0BD81`, 언덕 `#BEB97F`, 산 `#B6B385`(윗부분은 회색 바위), 농지 `#BEA668`, 숲 `#808960`, 습지 `#A4A97A`
  - 황무지 계열: 황무지·언덕·산 `#D1B98F`(산 윗부분은 갈색 바위)
  - 회색 계열: 폐허 `#BCB4A5`, 도시 `#9A948A`
  - 물: 호수 `#95B3B4`
- 분위기: 낡았지만 아늑한 캠핑. 과한 유혈과 공포는 피한다.
- 피할 것: 사진풍, 3D 렌더, 픽셀아트, 네온색, 검은 배경, 매끈한 벡터풍

**새 이미지의 기준으로 쓰지 않는 것:** 남색 글상자가 있는 504x710 카드(`card_*`, `action_*`, `event_*` 일부). 더 거칠고 어두운 이전 화풍이다.

## 2. 종류별 규격

"그림 크기"는 캔버스에서 그림이 차지하는 비율이다. 원본은 크게 받고 축소는 Godot 임포트의 `size_limit`으로 한다. 이벤트 삽화(`events/`)와 지형 타일(`tiles/`)은 손실 압축(WebP 0.92)으로 가져온다.

| 종류 | 경로 (`godot/assets/`) | 파일명 | 원본 크기 | 구도와 그림 크기 | size_limit | 첨부할 레퍼런스 |
|---|---|---|---|---|---|---|
| 아이템 | `items/` | `{id}.png` | 2048x2048 | 물건 하나, 비스듬한 3/4 시점. 긴 물건은 대각선. 50~70% | 512 | `items/knife.png`, `items/canned_food.png` |
| 지형 타일 | `tiles/` | `tile_{terrain}.png` | 2048x2048 | 꼭짓점이 위인 육각형, 얇은 외곽선. 폭 78%, 높이 88% | 512 | `tiles/tile_plain.png`, `tiles/tile_forest.png` |
| 시설 | `miniatures/` | `poi_{id}.png` | 2048x2048 | 풀·흙 받침 위 건물, 위에서 본 3/4 시점. 약 65% | 512 | `miniatures/poi_house.png`, `miniatures/poi_tent.png` |
| 말 | `enemies/` | `piece_{id}.png` | 2048x2048 | 굵은 외곽선의 카툰 전신, 발밑 옅은 그림자, 링 없음. 높이 약 76% | 512 | `enemies/piece_player.png`, `enemies/piece_zombie.png` |
| 초상화 | `enemies/` | `portrait_{id}.png` | 2048x2048 | 가슴 위, 크림색 둥근 사각 틀, 수채 배경. 약 90% | 1024 | `enemies/portrait_player.png`, `enemies/portrait_raider.png` |
| 맵 이벤트 토큰 | `tokens/` | `token_{이름}.png` | 1024x1024 | 사물 하나 또는 작은 묶음, 3/4 시점. 70~76% | 512 | `tokens/token_well_spring.png`, `tokens/token_supply_cache.png` |
| 이벤트 삽화 | `events/` | `vignette_{이름}.png` | 1344x756 (16:9) | 장면, 가장자리는 수채화로 번지며 사라짐. 주제는 중앙 | 0 | `events/vignette_old_stone_well.png`, `events/vignette_abandoned_campsite.png` |
| UI 아이콘 | `ui/icons/` | `icon_{이름}.png` | 2048x2048 | 단순한 상징 하나, 작게 줄여도 알아볼 굵은 형태. 50~80% | 256 | `ui/icons/icon_hp.png`, `ui/icons/icon_bag.png` |
| 강·도로 조각 | `overlays/` | `river_{모양}.png`, `road_{모양}.png` | 2048x2048 | 위에서 본 길. 아래쪽(6시)이 기본 연결 방향 | 512 | 같은 종류의 `*_straight.png`, `*_hub.png` |
| 카드 틀 | `cards/` | `frame_card_{종류}.png` | 1690x2368 | 양피지 카드, 위 그림칸과 아래 글칸은 비움 | 1024 | `cards/frame_card_standard.png` |
| 전체 화면 배경 | `ui/` | `{이름}_bg.png` | 2688x1512 (16:9) | 중앙은 UI가 올라가도록 밝고 단순하게 | 0 | `ui/main_menu_bg.png` |

상태 버프는 초록 원형, 디버프는 빨강·보라 계열이다. 말 받침 링 색은 플레이어 황금, 낮은 위협 초록, 중간 주황, 높음 빨강이다.

## 3. 배경, 여백, 워터마크

- 배경 없는 종류(아이템, 타일, 시설, 말, 토큰, 아이콘, 조각)는 최종 파일이 **투명 PNG**여야 한다.
- 프롬프트에서는 **단색 회색 `#808080` 배경**을 요청한다. 체크무늬 투명 배경은 그림으로 그려질 수 있어 요청하지 않는다. 배경 제거는 받은 뒤 Claude가 하고, 이미 투명하면 그대로 쓴다.
- 오른쪽 아래 12% 구역에는 그림을 두지 않는다. Gemini의 `✦` 표시가 그 자리에 찍히며, 검수할 때 남아 있는지 확인한다.
- 글자, 숫자, 로고, 서명은 넣지 않는다. 게임이 한·영·일로 글자를 직접 표시한다.

## 4. 이름과 연결

- 영문 소문자 snake_case, `.png`. 이름은 `godot/data/*.json`의 `id`와 같게 한다.
- 아이템은 `item_`이나 `card_`를 붙이지 않는다. 가방·조합·분해 화면이 `{id}.png`에 카드 틀을 씌우므로 완성 카드를 따로 만들지 않는다. `items.json`의 `icon_path`도 맞춘다.
- 타일은 `tile_{terrain}.png` 이름만 맞으면 자동으로 읽힌다.
- 같은 지형을 여러 그림으로 섞을 때는 `tile_{terrain}_v4_01.png`부터 번호를 이어 붙인다. 있는 만큼 자동으로 섞이고, 맞닿은 칸끼리는 겹치지 않는다. Gemini에는 5열 2행 시트(회색 배경)로 요청하고 Claude가 자른다. 평지 외 도시·절벽·농지·숲·언덕·호수·넓은 물(lake_open)·늪·산·폐허도 10장씩 적용됨(384x384, 2026-12-23). `lake_open`은 칸끼리 물색이 이어지게 가장자리 밝기를 맞춘다.
- 강·도로 조각도 `river_{모양}_v4_01.png`부터 번호를 이어 붙이면 칸마다 섞인다. 5열 2행 시트에서 잘라 384x384로 저장한다. 물길·길의 폭은 기존 조각과 같아야 이어진다. 강 40장, 도로 46장 적용됨(2026-12-23).
- 나무다리는 `overlays/bridge_wood.png`(세로로 놓인 다리, 투명 배경)가 있으면 자동으로 쓰고, 없으면 코드로 그린 임시 다리가 나온다.
- 파일만 넣어서는 나오지 않는 것:
  - 적 말: `hex_map_view.gd`의 `_resolve_enemy_board_piece_path()`
  - 이벤트 토큰: `hex_map_view.gd`의 토큰 표(파일명과 그림 영역)
  - 이벤트 삽화: `survival_hud.gd`의 `EVENT_VIGNETTES`(파일명과 16:9 영역)
- 게임 오버 창 그림은 `events/vignette_gameover_{원인}.png`(1344x756)를 넣으면 자동으로 나온다. 원인: `combat`, `hunger`(굶주림·탈수), `infection`, `sanity`, `victory`. 창에서 폭 40%, 가로세로 약 4:3으로 보이므로 좌우 끝은 잘린다. 없으면 `END_ART_FALLBACKS`의 기존 그림을 쓴다.

## 5. 이미지 요청 출력 형식

필요한 이미지마다 아래를 채워 출력하고, 사용자가 파일을 넣을 때까지 그 이미지에 의존하는 작업은 기다린다. 요청 전에 쓸 수 있는 기존 이미지가 있는지 먼저 찾는다. 레퍼런스는 같은 종류에서 2장을 고른다.

````
### 이미지 요청: {한글 이름}
- 용도: {어느 화면에서 쓰는지}
- 저장 경로: C:\Dev\BeAloneReborn\godot\assets\{폴더}\
- 파일명: {파일명}.png
- 첨부할 레퍼런스: {경로 1}, {경로 2}
- 제미나이 프롬프트:
```
{영문 프롬프트}
```
````

**프롬프트 틀 (배경 없는 종류):**
```
Use the attached images only as style references. Match their line work, watercolor texture, palette and lighting. Do not copy their subjects.
Subject: {대상과 재질, 상태}.
Composition: {2절의 구도}, single subject, centered, filling about {비율}% of the canvas, nothing touching the edges. Keep the bottom-right corner empty.
Style: hand-painted watercolor with dark brown ink outlines, vintage tabletop board game illustration, warm muted earthy colors.
Background: one flat solid gray (#808080), no gradient, no checkerboard, no scenery.
No text, letters, numbers, logo, signature, frame or border.
Aspect ratio {비율}, high resolution.
```

종류에 따라 바꿀 줄:
- 타일: `single pointy-top hexagon tile seen from above, thin dark ink outline`을 넣고 `frame or border`를 뺀다. 산처럼 높이가 있는 지형은 바로 위에서 본 항공 시점 대신 약 30도 기울여 내려다본 시점으로 요청한다. 말과 시설 미니어처와 시점이 맞는다. 하늘과 지평선은 넣지 않는다. 길과 강은 게임이 그리므로 넣지 않고, 색은 테두리까지 채운다. `desaturated`, `low saturation`, `muted`는 쓰지 않는다.
- 이벤트 삽화: 배경 줄을 `Background: full scene whose edges fade out in soft watercolor washes onto flat solid gray (#808080)`로 바꾸고 `single subject`를 뺀다.
- 초상화, 카드 틀, 전체 화면 배경: 2절의 구도에 맞춰 배경 줄과 `frame or border`를 고친다.

## 6. 받은 이미지 검수

1. 파일을 직접 열어 크기, 비율, 그림 크기, 여백을 2절과 비교한다.
2. 배경이 투명 또는 단색인지, 체크무늬나 흰 테두리가 남았는지 본다.
3. 글자와 `✦` 표시가 있는지 본다.
4. 레퍼런스와 나란히 놓고 화풍과 색을 비교한다.
5. 게임에서 쓰는 크기로 줄여 알아볼 수 있는지 본다.
6. 크기와 위치 차이는 엔진에서 보정한다. 화풍이 다르거나 그림이 잘렸을 때만 고친 프롬프트로 다시 요청한다.
7. 임포트에서 `mipmaps/generate=true`와 2절의 `size_limit`을 맞추고 경로 오류를 확인한다.

## 7. 기존 에셋 상태 (2026-12-23)

- 이미지 178장의 `✦` 표시를 지웠다. 새로 받은 이미지에 표시가 있으면 게임에 연결하기 전에 지운다.
- 시트 원본(`sheets/items_4x3_sheet.png`, 지금은 삭제됨)에서 잘못 잘렸던 `items/` 카드 12장을 다시 잘랐다: `card_campfire`, `card_flint`, `card_lockpick`, `card_purification_tablets`, `card_radio_clue`, `card_spear`, `card_stone`, `card_torch`, `card_wild_berries`, `card_wild_herbs`, `card_winter_coat`, `card_wood_log`.
- `tile_ruins`, `tile_farmland`, `tile_marsh`는 `_v2`로 교체하고 원본을 지웠다. `tile_cliff`, `tile_hill`은 `_v2`를 쓰고 원본도 남겨 두었다. 산은 바로 위에서 본 새 그림보다 예전 `tile_mountain`이 낫다는 결정(2026-12-23)에 따라 되돌렸다. 그 뒤 새로 받은 7장(`tile_{city, cliff, farmland, forest, hill, mountain, ruins}_v3`)을 쓴다. 농지는 과수원 그림이다. 이전 그림은 되돌릴 수 있게 모두 남겨 두었다. 타일 확대율은 모두 같다.
