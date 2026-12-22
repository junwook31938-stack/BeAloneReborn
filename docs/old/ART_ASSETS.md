# BeAloneReborn 아트 에셋 규격 및 생성 목록 ([A-01])

본 문서는 `docs/GDD.md`(v0.3 V2)의 **[A-01]** 규칙에 따라 기획 정본(GDD)과 아트 리소스 사양을 분리해 관리한다.
Godot 4.8 **2D Compatibility 렌더러** 및 PC/모바일 반응형 HUD(`UI-02`) 기준으로 제작·교체 가능한 아이콘/이미지 규격과 생성 프롬프트를 정의한다.

---

## 1. 공통 비주얼 방향 및 파일 규격

- **비주얼 스타일**: 문명 6 전략적 보기(Strategic View) 계열의 2D 플랫·세미플랫 일러스트 + 짙은 외곽선 + 명도 대비가 높은 포스트 아포칼립스 시골 톤(저채도 올리브/슬레이트 기반, 경고·위험 요소만 고채도 강조).
- **포맷**: 32-bit RGBA `.png` (투명 배경 필수, 그림자/발광 외곽이 캔버스 경계에 잘리지 않도록 세이프존 준수).
- **경로 규약**: `godot/assets/` 하위 카테고리별 디렉터리(`tiles/`, `poi/`, `units/`, `items/`, `ui/`).
- **명명 규약**: 코드 식별자(`id`, `terrain`, `preset`)와 1:1 매칭되는 소문자 snake_case (`<category>_<id>.png`).

### 해상도·여백·세이프존 규격표

| 카테고리 | 기본 해상도 (px) | 여백 (Padding) | 세이프존 (px) | 용도 및 비고 |
| --- | --- | --- | --- | --- |
| 헥스 타일 아이콘 | `256 x 256` | 상하좌우 24px | `208 x 208` | pointy-top 헥스 중앙 오버레이, 축소 시 실루엣 가독성 유지 |
| 주택·시설(POI) 아이콘 | `256 x 256` | 상하좌우 20px | `216 x 216` | 타일 위 POI 마커 및 이벤트 팝업 헤더 겸용 |
| 유닛·적 아이콘 | `256 x 256` | 상하좌우 20px | `216 x 216` | 맵 토큰, 전투 팝업 초상, 위협도 배지 배경과 대비 확보 |
| 아이템·카드 아이콘 | `128 x 128` | 상하좌우 12px | `104 x 104` | 배낭 행렬 카드 타일(`UI-03`), 전리품 획득 다이얼로그 |
| HUD·버튼 아이콘 | `64 x 64` (2x: `128 x 128`) | 상하좌우 8px | `48 x 48` | 모바일 최소 터치 히트박스 `44px` 이상 버튼 내부 아이콘 |

---

## 2. 헥스 타일 아이콘 목록 (`godot/assets/tiles/`)

| 에셋 ID | 파일명 | 대응 키 | 시각 특징 | 생성 프롬프트 (영문 기준) |
| --- | --- | --- | --- | --- |
| 평지 | `tile_plain.png` | `plain` | 잔디·잡초·흙길, 안전한 녹황색 톤 | `2D strategic map icon of rural grassland plain, muted olive green grass tufts, clean dark outline, flat top-down game asset, centered, transparent background, 256x256` |
| 숲 | `tile_forest.png` | `forest` | 소나무·활엽수 군집, 짙은 초록 | `2D strategic map icon of dense pine and broadleaf forest cluster, deep forest green, clean dark ink outline, stylized survival strategy game icon, centered, transparent background` |
| 언덕 | `tile_hill.png` | `hill` | 완만한 바위 구릉, 황토색 | `2D strategic map icon of rocky rural hills with grass patches, muted ochre and slate grey, bold clean outline, Civilization strategic view style, centered, transparent background` |
| 산 | `tile_mountain.png` | `mountain` | 통행 불가·시야 차단 험준한 암봉 | `2D strategic map icon of impassable jagged mountain peaks, dark slate grey with pale ridge highlights, clear silhouette, flat strategy game icon, centered, transparent background` |
| 강 | `tile_river.png` | `river` | S자 흐르는 강물, 취수·씻기 가능 지형 | `2D strategic map icon of winding blue river stream with subtle white water ripples, clean dark outline, stylized 2D survival boardgame asset, centered, transparent background` |
| 물/호수 | `tile_water.png` | `water` | 잔잔한 호수·수면, 청회색 | `2D strategic map icon of calm rural lake water surface with soft wave lines, muted cerulean blue, clean vector-like outline, centered, transparent background` |
| 지나간 타일 표시 | `tile_passed_badge.png` | `already_passed` | 발자국/체크 오버레이(반투명) | `minimalist 2D map overlay badge of weathered boot footprints icon, pale sand color with dark outline, high legibility at small scale, transparent background` |

### 2.1 모듈형 강·도로 연결 오버레이 (`godot/assets/overlays/`, 60° 회전 조합)

64가지 비트마스크를 전부 개별 제작하지 않고, **`godot/assets/overlays/`** 아래 **5종 투명 PNG 조각**을 `HexMapView`에서 `60°` 단위로 회전·조합해 모든 pointy-top 헥스 연결 형태를 표현한다. (파일 미존재·로드 실패 시 기존 2차 베지어 곡선 폴백 유지, Fog of War 오버레이가 강/도로 오버레이 위를 덮도록 렌더링 순서 유지.)

- **회전 오프셋 기준 (`OVERLAY_BASE_ROTATION_OFFSET_DEG`)**:
  - 현재 시트(`river_*.png`, `road_*.png`) 원본은 **하단(`+90°`, 6시 방향)** 기준으로 제작되어 있으므로, pointy-top `AXIAL_DIRECTIONS[0]`(동쪽 `0°`)에 정렬하기 위해 **기본 오프셋 `-90°`**를 적용한다.
  - 최종 회전각: `deg_to_rad(60 * k - 90)` (`k = posmod(-dir_idx, 6)`: `0=E(0°)`, `5=NE(300°)`, `4=NW(240°)`, `3=W(180°)`, `2=SW(120°)`, `1=SE(60°)`).
  - 대칭 3방향 Y 합류(`{E, NW, SW}` 또는 `{NE, W, SE}`)는 `river_hub.png`를 직접 회전 적용하고, 그 외 3방향+ 합류는 `*_cap.png`를 연결 방향마다 회전 합성한다.

| 에셋 ID | 파일명 (`res://assets/overlays/`) | 원본 기준 방향 | 회전 오프셋 | 용도 |
| --- | --- | --- | --- | --- |
| 강 끝단/발원지 | `river_cap.png` | 중심 → 하단(`+90°`) | `-90° + 60°×k` | 1방향 연결 및 비대칭 3+방향 합성 |
| 강 직선 | `river_straight.png` | 상단(`-90°`) ↔ 하단(`+90°`) | `-90° + 60°×k` | 2방향 마주보는 직선 관통 |
| 강 완만한 굽이 | `river_curve_wide.png` | 하단(`+90°`) ↔ 우상(`-30°`, 120°) | `-90° + 60°×k` | 2방향 120° 완만 곡선 |
| 강 급한 굽이 | `river_curve_sharp.png` | 하단(`+90°`) ↔ 우상 급곡선 | `-90° + 60°×k` | 2방향 60° 급곡선 |
| 강 합류점 | `river_hub.png` | Y자 3방향(`+90°`, `-30°`, `-150°`) | `-90° + 60°×k` | 3방향+ 대칭 Y 합류점 |
| 도로 5종 (동일 훅) | `road_cap.png`, `road_straight.png`, `road_curve_wide.png`, `road_curve_sharp.png`, `road_hub.png` | 강 5종과 동일 | `-90° + 60°×k` | 평지 도로 연결 (미존재 시 2차 베지어 폴백) |

---

## 3. 주택·시설(POI) 아이콘 목록 (`godot/assets/poi/`)

| 에셋 ID | 파일명 | 대응 키 | 시각 특징 | 생성 프롬프트 (영문 기준) |
| --- | --- | --- | --- | --- |
| 시골 주택 | `poi_house.png` | `house` | 낡은 지붕·창문, 거점 가능 | `2D survival strategy icon of abandoned rural wooden house, weathered roof, subtle boarded window, muted earthy tones, clean dark outline, centered, transparent background` |
| 야외 텐트 | `poi_tent.png` | `tent` | 간이 천막 거점 | `2D game icon of worn canvas survival camping tent, olive drab fabric, crisp dark outline, semi-flat illustration, centered, transparent background` |
| 모닥불 | `poi_campfire.png` | `campfire` | 나뭇가지 조합 화덕·따뜻한 불꽃 | `2D game icon of crackling wooden campfire with crossed branches and warm orange flame, clean dark outline, high contrast survival UI asset, centered, transparent background` |
| 동굴 | `poi_cave.png` | `cave` | 암벽 입구, 산지 POI | `2D strategic icon of dark rocky cave entrance in cliffside, slate grey stone, crisp dark ink outline, flat boardgame style, centered, transparent background` |
| 폐창고 | `poi_warehouse.png` | `warehouse` | 녹슨 양철 창고, 보급 캐시 | `2D game icon of rusted corrugated metal barn warehouse, post-apocalyptic rural aesthetic, clean dark outline, centered, transparent background` |
| 약국/보건소 | `poi_pharmacy.png` | `pharmacy` | 낡은 녹십자 표지판 건물 | `2D game icon of small abandoned rural pharmacy clinic with faded green cross sign, clean dark outline, semi-flat style, centered, transparent background` |

---

## 4. 유닛·적 아이콘 목록 (`godot/assets/units/`)

| 에셋 ID | 파일명 | 대응 키 | 시각 특징 | 생성 프롬프트 (영문 기준) |
| --- | --- | --- | --- | --- |
| 플레이어 생존자 | `unit_player.png` | `player` | 배낭 멘 생존자 실루엣·붉은 스카프 포인트 | `2D top-down token icon of lone apocalypse survivor with backpack and red scarf, clear silhouette, warm highlight, dark outline, centered, transparent background` |
| 생존자 NPC | `unit_survivor.png` | `survivor` | 중립 생존자, 파란/베이지 복장 | `2D portrait token icon of weary neutral survivor NPC wearing hooded jacket, muted blue-grey palette, clean dark outline, centered, transparent background` |
| 좀비 | `unit_zombie.png` | `zombie` | 창백한 녹회색, 위협도 낮음~보통 | `2D strategy game portrait icon of shambling rural zombie, desaturated pale green skin, torn clothes, bold dark outline, readable at small size, transparent background` |
| 들개 | `unit_feral_dog.png` | `feral_dog` | 날렵한 야생 개, 민첩 위협 | `2D strategy game icon of snarling feral dog, scruffy dark brown fur, tense posture, clean dark outline, semi-flat style, centered, transparent background` |
| 약탈자 | `unit_raider.png` | `raider` | 복면·임시 무기, 인간 적 | `2D strategy game portrait icon of hostile post-apocalyptic raider with bandana mask and makeshift club, muted rust red accents, bold outline, transparent background` |
| 장갑 스토커 | `unit_armored_stalker.png` | `armored_stalker` | 방탄복·고위협 개체 | `2D strategy game icon of heavy armored infected stalker with tactical vest fragments, menacing silhouette, crimson warning rim accent, bold dark outline, transparent background` |
| 무리 우두머리 | `unit_pack_alpha.png` | `pack_alpha` | 대형 야수/우두머리, 고위협 | `2D strategy game icon of large scarred alpha hound predator, dark grey coat, fierce amber eyes, sharp silhouette, bold outline, centered, transparent background` |

---

## 5. 아이템·카드 아이콘 목록 (`godot/assets/items/`)

| 에셋 ID | 파일명 | 대응 키 | 분류 | 생성 프롬프트 (영문 기준) |
| --- | --- | --- | --- | --- |
| 통조림 | `item_canned_food.png` | `canned_food` | 식량 | `2D survival card icon of dented metal canned food tin with peeled label, semi-flat illustration, crisp dark outline, centered, transparent background, 128x128` |
| 산딸기 | `item_wild_berry.png` | `wild_berry` | 식량 | `2D survival card icon of cluster of wild red berries with green leaves, clean dark outline, stylized flat shading, centered, transparent background, 128x128` |
| 생수병 | `item_water_bottle.png` | `water_bottle` | 수분 | `2D survival card icon of half-full clear plastic water bottle, soft cyan water tint, crisp dark outline, centered, transparent background, 128x128` |
| 붕대 | `item_bandage.png` | `bandage` | 의약품 | `2D survival card icon of rolled white cloth medical bandage with light wear, bold dark outline, clean UI game icon, centered, transparent background, 128x128` |
| 구급키트 | `item_med_kit.png` | `med_kit` | 의약품 | `2D survival card icon of rugged first-aid medkit box with red cross emblem, crisp dark outline, semi-flat game art, centered, transparent background, 128x128` |
| 야생 약초 | `item_wild_herb.png` | `wild_herb` | 의약품 | `2D survival card icon of tied bundle of medicinal wild green herbs, clean dark outline, muted natural tones, centered, transparent background, 128x128` |
| 초콜릿 | `item_chocolate.png` | `chocolate` | 사치품 | `2D survival card icon of half-unwrapped dark chocolate bar in foil wrapper, warm brown tones, crisp dark outline, centered, transparent background, 128x128` |
| 나뭇가지 | `item_branch.png` | `branch` | 재료 | `2D survival card icon of sturdy dry wooden tree branch stick, warm brown shading, crisp dark outline, centered, transparent background, 128x128` |
| 밧줄 | `item_rope.png` | `rope` | 재료 | `2D survival card icon of coiled hemp survival rope, sandy tan color, bold dark outline, centered, transparent background, 128x128` |
| 칼 | `item_knife.png` | `knife` | 무기 | `2D survival card icon of weathered survival utility knife with wrapped handle, steel grey blade, crisp dark outline, centered, transparent background, 128x128` |
| 창 | `item_spear.png` | `spear` | 무기 | `2D survival card icon of makeshift survival spear with knife blade tied to wooden shaft with rope, diagonal layout, crisp dark outline, transparent background, 128x128` |
| 무전 단서 | `item_radio_clue.png` | `radio_clue` | 단서 | `2D survival card icon of handheld emergency walkie-talkie radio with antenna and signal wave, muted olive body, crisp dark outline, transparent background, 128x128` |

---

## 6. UI·버튼 아이콘 목록 (`godot/assets/ui/`)

| 버튼/기능 | 파일명 | 대응 HUD 요소 | 생성 프롬프트 (영문 기준) |
| --- | --- | --- | --- |
| 배낭 열기 | `btn_backpack.png` | 배낭 행렬 모달(`UI-03`) | `2D flat UI button icon of rugged canvas survival backpack, clean monochrome-warm cream silhouette with dark outline, centered, transparent background, 64x64` |
| 채집/수색 | `btn_forage.png` | `Forage` 버튼 | `2D flat UI button icon of hand reaching for wild herbs and magnifying glass, crisp survival UI style, clean dark outline, centered, transparent background, 64x64` |
| 강물 씻기 | `btn_wash.png` | 강물 근처 `씻기` 버튼 | `2D flat UI button icon of clean blue water droplets splashing over hands, high legibility, crisp dark outline, centered, transparent background, 64x64` |
| 모닥불 휴식 | `btn_campfire.png` | `모닥불 (AP1)` 버튼 | `2D flat UI button icon of small glowing campfire flame over logs, warm amber accent, crisp dark outline, centered, transparent background, 64x64` |
| 다음 날/수면 | `btn_next_day.png` | `Next Day` 버튼 | `2D flat UI button icon of crescent moon and rising sun split emblem, survival HUD style, crisp dark outline, centered, transparent background, 64x64` |
| 일반/철인 모드 | `btn_mode_ironman.png` | 저장 모드 전환 버튼 | `2D flat UI button icon of iron helmet skull crest shield for ironman mode, steel grey and subtle red accent, crisp dark outline, centered, transparent background, 64x64` |
| 치명 경고 | `icon_death_warning.png` | 치명 경고 팝업(`UI-05`) | `2D flat UI warning icon of red danger triangle with subtle skull heartbeat mark, high contrast crimson, dark outline, centered, transparent background, 64x64` |

---

## 7. 검수 체크리스트 (임포트 전 확인)

1. 모바일 세로 화면(`390 x 844`, `UI-02`)에서 축소 렌더링 시 실루엣과 주요 기호(위험도·십자·불꽃·물방울)가 뭉개지지 않는지 확인한다.
2. 투명 배경 외곽에 흰색 프린지(halo)가 남지 않도록 알파 프리멀티플라이 없이 깔끔하게 내보낸다.
3. Godot 임포트 설정은 2D 픽셀/일러스트 가독성에 맞춰 `Filter: Linear Mipmap`, `Compression: Lossless` (아이콘) 또는 `VRAM Compressed` (대형 일러스트)를 권장한다.
