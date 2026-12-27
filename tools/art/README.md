# 게임 그림을 그리는 코드

`godot/art/`의 그림을 Python으로 그린다. 준비: `pip install skia-python numpy scipy pillow`

| 파일 | 그리는 것 | 실행 예 |
|---|---|---|
| `ink.py` | 바탕 도구(도형, 잉크 선, 종이 질감, 저장) | 직접 실행하지 않음 |
| `watercolor.py` | 화풍 도구(가는 펜 선, 번지는 수채, 빗금, 나무·바위·텐트·불). 새 그림은 이 도구로 그린다 | 직접 실행하지 않음 |
| `scenery.py` | 예전 메인 메뉴 배경 (`main_menu_bg_drawn.png`로 저장. 게임은 사용자가 만든 `main_menu_bg.png`를 쓴다) | `python scenery.py` |
| `pieces_import.py` | 받은 말 그림 8종의 회색 배경과 표시를 지우고 크기와 발 위치를 맞춤. 동료 말 4종은 `companion_pieces.png` 한 장에서 잘라 쓴다 | `python pieces_import.py 원본폴더` |
| `tab_icons_import.py` | 받은 단색 기호 한 장을 가방 탭 아이콘 4개로 나눔 | `python tab_icons_import.py bag_tab_icons.png` |
| `people.py`, `beasts.py` | 말 받침. 말 이름을 적으면 예전 임시 말을 그려 지금 말을 덮어쓴다 | `python people.py` |
| `merchant.py` | 떠돌이 상인의 임시 말 (`piece_merchant.png`). 사용자가 만든 그림을 받으면 쓰지 않는다 | `python merchant.py` |
| `tiles.py` | 지형 타일, 강과 도로 조각 (지형 타일은 v2.38까지. 지금 다시 실행하면 받은 그림을 덮어쓴다) | `python tiles.py 10 forest` |
| `ui.py` | 틀, 단추, 로고, 주사위, 카드, 전투와 지도 배경 | `python ui.py` |
| `icons.py` | 아이콘 | `python icons.py bag` |
| `items.py` | 아이템, 유물, 장비 칸 그림 | `python items.py axe` |
| `places.py` | 시설, 이벤트 토큰, 말 받침, 얼굴, 카드 | `python places.py` |
| `maintenance.py` | 전투 후 정비 그림 3장 | `python maintenance.py salvage` |
| `sheets_import.py` | 받은 시트를 특수 타일 10종, 지형 타일, 폐가 그림, 시설 8종(`sites`), 이벤트 미니어처 30종(`tokens`)으로 자름. 폐가는 색 힌트 지붕(붉은색, 초록색, 파란색)도 함께 만든다. 이벤트 시트 `event_tokens_1.png`, `event_tokens_2.png`, `mini_rest_sheet.png`와 도시 시트 `tile_city_sheet.png`도 원본 폴더에 있어야 한다(뒤의 두 장은 ✦ 표시를 지운 것). 호수는 시트의 물결로 물과 물가를 새로 맞추고, 산은 눈을 바위색으로 바꾼다 | `python sheets_import.py 원본폴더 tiles hill` |
| `snow_import.py` | 눈이 얹힌 타일 시트 8장에서 눈만 떼어 한파용 눈 그림 한 장(`art/weather/snow_tiles.png`)으로 모음. 타일 그림을 바꾸면 눈 시트도 다시 받아야 한다 | `python snow_import.py 받은시트폴더 보낸시트폴더` |
| `menu_kit.py` | 메인 메뉴 배경·로고·버튼 틀·기록판·단색 아이콘 (원본은 사용자의 Gemini 그림) | `python menu_kit.py 원본폴더 star_alpha_80.png ../../godot` |
| `app_icon.py` | 로고에서 글자를 빼고 텐트와 모닥불만 크게 쓴 앱 실행 아이콘 | `python app_icon.py logo.png ../../godot` |
| `title_font.py` | 메뉴 제목 글씨체(Noto Serif KR/JP, OFL)를 쓰는 글자만 남겨 저장 | `python title_font.py "NotoSerifKR[wght].ttf" "NotoSerifJP[wght].ttf" ../../godot/art/ui/fonts` |

- `godot/art/`에 바로 덮어쓴다. 다른 곳에 저장하려면 환경 변수 `ART_OUT`에 폴더를 넣는다.
- `places.py`는 말과 아이콘을 읽는다. 말을 바꾸면 다시 실행해 초상화와 적 카드를 맞춘다.
- `tile_forest.png`, `tile_lake.png`, 번호 없는 강과 도로 조각은 `_v4_01` 그림의 복사본이고, `tile_river.png`는 평지 위에 강 조각을 얹은 그림이다.
- 로고 글꼴은 `fonts/`의 Berkshire Swash와 IM Fell English SC다(둘 다 SIL Open Font License 1.1).
