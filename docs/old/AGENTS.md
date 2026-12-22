# BeAloneReborn Agent Rules

## 1. 기준 문서 및 레거시 원칙
- 기획 정본은 `docs/GDD.md`이다. 코드/데이터와 규칙이 다르면 `docs/GDD.md`를 기준으로 확인하고, 확정된 변경은 문서도 함께 갱신한다.
- 기존 `BeAlone2170318`, `생존게임 컨셉2017` 폴더는 읽기 전용 참고 자료이며 수정·이식 대상으로 삼지 않는다.
- 엔진은 `godot/` 하위의 **Godot 4 (Compatibility 렌더러, GDScript)**를 사용한다.

## 2. 작업 범위 및 파일 경계
- 캐시/생성물(`godot/.godot/`, `*.import`, 빌드 산출물, `.git/`)은 직접 수정하지 않는다.
- 한 턴에는 **한 모듈만** 구현하거나 수정한다. (예: 헥스 좌표/시야 → 2D 렌더링 → 카드 인벤토리 → 미니 턴제 전투)
- Godot 에디터가 켜져 있을 때는 `.tscn` 동시 편집 충돌을 피하기 위해 **`.gd` 스크립트와 JSON 데이터 위주**로 변경한다.
- 변경 완료 시 (1) 수정/추가한 파일 목록, (2) 핵심 변경 요지, (3) 실행/검증 명령어와 결과를 짧게 보고한다.

## 3. 설계·코드 컨벤션
- 로직(`godot/scripts/core/`)과 렌더링/UI(`godot/scripts/ui/`)를 분리한다.
- 정적 마스터 데이터(`items.json`, `recipes.json`, `tiles.json`)는 단일 스키마·ID/Enum 기반으로 유지한다.
- `[미정]`·`[추천]`으로 표시된 GDD 항목은 별도 지시 전까지 MVP 핵심 코드에 억지로 끼워 넣지 않는다.

## 4. Git 안전 규칙
- `main`에서 대규모 자동 수정을 바로 진행하지 않는다. 가능하면 작업 브랜치(`feat/...`, `docs/...`)를 사용하고 커밋 단위를 작게 유지한다.

## Godot 4.8 CLI 검증 규칙 (Windows PowerShell 기준)
- 셸 `PATH`에 `godot`이 등록되어 있지 않으므로, 검증 명령을 제시할 때는 반드시 아래 기본 변수 세팅과 `&` 호출 연산자를 포함해 안내한다.
- `cd /e/...`, `export ...`, `"$GODOT_BIN"` 같은 Bash 문법을 PowerShell 명령에 섞지 않는다.
- 기본 검증 블록:
```powershell
Set-Location "E:\BeAlone_Project\BeAloneReborn\godot"
$GODOT_BIN = "E:\BeAlone_Project\Install Files\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
& $GODOT_BIN --headless --path . --quit-after 1
& $GODOT_BIN --headless --path . --script res://scripts/tests/smoke_hex_grid.gd
