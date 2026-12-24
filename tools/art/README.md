# 게임 그림을 그리는 코드

`godot/art/`의 그림을 Python으로 그린다. 준비: `pip install skia-python numpy scipy pillow`

| 파일 | 그리는 것 | 실행 예 |
|---|---|---|
| `ink.py` | 바탕 도구(도형, 잉크 선, 종이 질감, 저장) | 직접 실행하지 않음 |
| `watercolor.py` | 화풍 도구(가는 펜 선, 번지는 수채, 빗금, 나무·바위·텐트·불). 새 그림은 이 도구로 그린다 | 직접 실행하지 않음 |
| `scenery.py` | 메인 메뉴 배경 | `python scenery.py` |
| `people.py`, `beasts.py` | 말 8종 | `python people.py player` |
| `tiles.py` | 지형 타일, 강과 도로 조각 | `python tiles.py 10 forest` |
| `ui.py` | 틀, 단추, 로고, 주사위, 카드, 전투와 지도 배경 | `python ui.py` |
| `icons.py` | 아이콘 | `python icons.py bag` |
| `items.py` | 아이템, 유물, 장비 칸 그림 | `python items.py axe` |
| `places.py` | 시설, 이벤트 토큰, 말 받침, 얼굴, 카드 | `python places.py` |
| `maintenance.py` | 전투 후 정비 그림 3장 | `python maintenance.py salvage` |

- `godot/art/`에 바로 덮어쓴다. 다른 곳에 저장하려면 환경 변수 `ART_OUT`에 폴더를 넣는다.
- `places.py`는 먼저 그려 둔 말과 아이콘을 읽는다.
- `tile_forest.png`, `tile_lake.png`, 번호 없는 강과 도로 조각은 `_v4_01` 그림의 복사본이고, `tile_river.png`는 평지 위에 강 조각을 얹은 그림이다.
- 로고 글꼴은 `fonts/`의 Berkshire Swash와 IM Fell English SC다(둘 다 SIL Open Font License 1.1).
