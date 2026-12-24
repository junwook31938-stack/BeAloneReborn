# 게임 그림을 그리는 코드

`godot/art/`의 그림을 Python으로 그린다. 준비: `pip install skia-python numpy scipy pillow`

| 파일 | 그리는 것 | 실행 예 |
|---|---|---|
| `ink.py` | 공통 도구(잉크 선, 수채 채색, 종이 질감) | 직접 실행하지 않음 |
| `people.py`, `beasts.py` | 말 8종 | `python people.py player` |
| `tiles.py` | 지형 타일, 강과 도로 조각 | `python tiles.py 10 forest` |
| `ui.py` | 틀, 단추, 주사위, 전투 배경 | `python ui.py` |
| `icons.py` | 아이콘, 로고, 메인 메뉴 배경 | `python icons.py menu` |
| `items.py` | 아이템, 유물, 장비 칸 그림 | `python items.py axe` |
| `places.py` | 시설, 이벤트 토큰, 말 받침, 얼굴, 카드 | `python places.py` |
| `maintenance.py` | 전투 후 정비 그림 3장 | `python maintenance.py salvage` |

- `godot/art/`에 바로 덮어쓴다. 다른 곳에 저장하려면 환경 변수 `ART_OUT`에 폴더를 넣는다.
- `icons.py menu`와 `places.py`는 먼저 그려 둔 말과 아이콘을 읽는다.
- `tile_forest.png`, `tile_lake.png`, 번호 없는 강과 도로 조각은 `_v4_01` 그림의 복사본이고, `tile_river.png`는 평지 위에 강 조각을 얹은 그림이다.
- `lilita.ttf`는 로고 글꼴 Lilita One이다(SIL Open Font License 1.1).
